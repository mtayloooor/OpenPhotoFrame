import 'dart:math';

import 'package:logging/logging.dart';

import '../../domain/interfaces/metadata_provider.dart';
import '../../domain/interfaces/playlist_strategy.dart';
import '../../domain/models/photo_entry.dart';
import '../../domain/photo_order.dart';
import 'weighted_freshness_strategy.dart';

/// The current photo order setting, read before every photo.
class PhotoOrderSettings {
  final String order; // one of PhotoOrder.all
  final bool reverse;
  final GpsCoordinates? origin; // the frame's location, for PhotoOrder.location

  const PhotoOrderSettings({
    this.order = PhotoOrder.defaultOrder,
    this.reverse = false,
    this.origin,
  });
}

/// Picks the next photo in the order chosen in Settings (fork).
///
/// - [PhotoOrder.smartShuffle]: [WeightedFreshnessStrategy], as before.
/// - [PhotoOrder.shuffle]: a shuffled round of every photo; the next round is
///   shuffled again once all have been shown. Photos added during a round are
///   slotted into what's left of it; the first photo of a round is never the
///   last one of the round before.
/// - The others ([PhotoOrder.isSequential]): the photo after the last one shown
///   in the sorted list, starting again at the top after the last. The list is
///   sorted afresh each time, so new photos, deleted photos and dates or places
///   read later all fall into place.
///
/// Changing the order (or its direction) starts the new order from the top.
/// The place in the order is kept across restarts through [store].
class PhotoOrderStrategy implements PlaylistStrategy, PersistentPlaylistStrategy {
  final PhotoOrderSettings Function() _settings;
  final PlaylistStrategy _smart;
  final Random _random;
  final PlaylistStateStore? _store;
  final void Function()? _onNeedsMetadata;
  final DateTime Function() _now;
  final _log = Logger('PhotoOrderStrategy');

  /// How often the state is written at most (it's written on every change of
  /// order straight away).
  static const saveInterval = Duration(minutes: 2);

  String? _key; // the order (and direction) the state below belongs to
  String? _lastPath;
  List<String> _lastSequence = const []; // the sorted paths when _lastPath was picked
  List<String> _round = []; // shuffle: paths still to come this round
  Set<String> _shown = {}; // shuffle: paths shown this round
  DateTime? _lastSave;
  bool _restored = false;

  PhotoOrderStrategy({
    required PhotoOrderSettings Function() settings,
    PlaylistStrategy? smartShuffle,
    Random? random,
    PlaylistStateStore? store,
    void Function()? onNeedsMetadata,
    DateTime Function()? now,
  })  : _settings = settings,
        _smart = smartShuffle ?? WeightedFreshnessStrategy(),
        _random = random ?? Random(),
        _store = store,
        _onNeedsMetadata = onNeedsMetadata,
        _now = now ?? DateTime.now;

  @override
  String get id => 'photo_order';

  @override
  String get name => 'Photo order';

  static String _keyFor(PhotoOrderSettings s) =>
      PhotoOrder.hasDirection(s.order) ? '${s.order}:${s.reverse ? 'reverse' : 'forward'}' : s.order;

  @override
  Future<void> restoreState() async {
    if (_restored) return;
    _restored = true;
    try {
      final state = await _store?.load();
      if (state == null || _key != null) return; // nothing saved, or already in use
      _key = state['key'] as String?;
      _lastPath = state['last'] as String?;
      _round = List<String>.from(state['round'] as List? ?? const []);
      _shown = Set<String>.from(state['shown'] as List? ?? const []);
      _log.info('Restored photo order state ($_key, ${_round.length} left this round)');
    } catch (e) {
      _log.warning('Could not restore photo order state: $e');
    }
  }

  @override
  PhotoEntry? nextPhoto(List<PhotoEntry> availablePhotos) {
    if (availablePhotos.isEmpty) return null;
    final s = _settings();
    final order = PhotoOrder.normalize(s.order);
    final key = _keyFor(s);
    var force = false;
    if (key != _key) {
      _log.info('Photo order is now $key');
      _key = key;
      _lastPath = null;
      _lastSequence = const [];
      _round = [];
      _shown = {};
      force = true;
    }
    if (PhotoOrder.needsMetadata(order)) _onNeedsMetadata?.call();

    final PhotoEntry? photo;
    switch (order) {
      case PhotoOrder.smartShuffle:
        photo = _smart.nextPhoto(availablePhotos);
      case PhotoOrder.shuffle:
        photo = _nextShuffled(availablePhotos);
      default:
        photo = _nextInSequence(
          availablePhotos,
          sortPhotos(availablePhotos, order, reverse: s.reverse, origin: s.origin),
        );
    }
    if (photo != null) {
      _lastPath = photo.file.path;
      _save(force: force);
    }
    return photo;
  }

  PhotoEntry _nextInSequence(List<PhotoEntry> available, List<PhotoEntry> sorted) {
    final paths = [for (final p in sorted) p.file.path];
    var next = 0;
    if (_lastPath != null) {
      final index = paths.indexOf(_lastPath!);
      if (index >= 0) {
        next = index + 1;
      } else {
        // The last photo is gone: carry on with the first one after it (in the
        // order as it was) that's still here.
        final before = _lastSequence.indexOf(_lastPath!);
        if (before >= 0) {
          final here = paths.toSet();
          for (var i = before + 1; i < _lastSequence.length; i++) {
            final p = _lastSequence[i];
            if (here.contains(p)) {
              next = paths.indexOf(p);
              break;
            }
          }
        }
      }
    }
    if (next >= sorted.length) next = 0;
    _lastSequence = paths;
    return sorted[next];
  }

  PhotoEntry _nextShuffled(List<PhotoEntry> available) {
    final byPath = {for (final p in available) p.file.path: p};
    _round.removeWhere((p) => !byPath.containsKey(p));
    _shown.removeWhere((p) => !byPath.containsKey(p));

    // Photos that are new this round go somewhere in what's left of it.
    final inRound = _round.toSet();
    for (final path in byPath.keys) {
      if (!inRound.contains(path) && !_shown.contains(path)) {
        _round.insert(_random.nextInt(_round.length + 1), path);
      }
    }

    if (_round.isEmpty) {
      _shown = {};
      _round = byPath.keys.toList()..shuffle(_random);
      if (_round.length > 1 && _round.first == _lastPath) {
        final swap = 1 + _random.nextInt(_round.length - 1);
        _round[0] = _round[swap];
        _round[swap] = _lastPath!;
      }
    }

    final path = _round.removeAt(0);
    _shown.add(path);
    return byPath[path]!;
  }

  void _save({bool force = false}) {
    final store = _store;
    if (store == null) return;
    final now = _now();
    if (!force && _lastSave != null && now.difference(_lastSave!) < saveInterval) return;
    _lastSave = now;
    store.save({
      'key': _key,
      'last': _lastPath,
      if (_key == PhotoOrder.shuffle) 'round': List.of(_round),
      if (_key == PhotoOrder.shuffle) 'shown': _shown.toList(),
    }).catchError((Object e) {
      _log.warning('Could not save photo order state: $e');
    });
  }
}
