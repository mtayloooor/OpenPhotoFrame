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
/// - [PhotoOrder.smartShuffle]: rounds of every photo once, in random order. Each
///   is picked from those still to come by [WeightedFreshnessStrategy], so newer
///   photos tend to come early in a round, and one added during a round usually
///   shows soon. A new round doesn't open with photos that ended the last one.
/// - [PhotoOrder.shuffle]: any photo at random, only never the same one twice
///   in a row.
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
  Set<String> _shown = {}; // smart shuffle: paths shown this round
  List<String> _recent = []; // smart shuffle: the last paths shown, newest last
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
      _shown = Set<String>.from(state['shown'] as List? ?? const []);
      _recent = List<String>.from(state['recent'] as List? ?? const []);
      _log.info('Restored photo order state ($_key, ${_shown.length} shown this round)');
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
      _shown = {};
      _recent = [];
      force = true;
    }
    if (PhotoOrder.needsMetadata(order)) _onNeedsMetadata?.call();

    final PhotoEntry? photo;
    switch (order) {
      case PhotoOrder.smartShuffle:
        photo = _nextSmart(availablePhotos);
      case PhotoOrder.shuffle:
        photo = _nextRandom(availablePhotos);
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

  PhotoEntry? _nextSmart(List<PhotoEntry> available) {
    final here = {for (final p in available) p.file.path};
    _shown.removeWhere((path) => !here.contains(path));
    _recent.removeWhere((path) => !here.contains(path));

    if (_shown.length >= here.length) _shown = {}; // all shown: a new round
    var candidates = [
      for (final p in available)
        if (!_shown.contains(p.file.path)) p,
    ];
    // Early in a round, hold back the photos that ended the one before.
    final rested = [
      for (final p in candidates)
        if (!_recent.contains(p.file.path)) p,
    ];
    if (rested.isNotEmpty) candidates = rested;

    final photo = _smart.nextPhoto(candidates);
    if (photo == null) return null;
    final path = photo.file.path;
    _shown.add(path);
    _recent
      ..remove(path)
      ..add(path);
    final keep = max(1, min(20, here.length ~/ 3));
    if (_recent.length > keep) _recent.removeRange(0, _recent.length - keep);
    return photo;
  }

  PhotoEntry _nextRandom(List<PhotoEntry> available) {
    final others = [
      for (final p in available)
        if (p.file.path != _lastPath) p,
    ];
    final from = others.isEmpty ? available : others;
    return from[_random.nextInt(from.length)];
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
      if (_key == PhotoOrder.smartShuffle) 'shown': _shown.toList(),
      if (_key == PhotoOrder.smartShuffle) 'recent': List.of(_recent),
    }).catchError((Object e) {
      _log.warning('Could not save photo order state: $e');
    });
  }
}
