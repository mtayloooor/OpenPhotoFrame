import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/models/drawing.dart';

/// Talks to the home server's drawing service (fork feature).
///
/// Off unless `drawings.json` exists in the app's documents folder (set up over adb;
/// there's no settings page for it):
/// `{"server": "http://100.91.129.34:3040", "token": "…", "photo_root": "/storage/emulated/0/syncthing"}`.
///
/// It follows the server with a long poll (`/v1/state?rev=N&wait=25`), which answers as
/// soon as something changes. Drawings made while the server can't be reached wait in an
/// outbox file and go when it's back.
class DrawingService extends ChangeNotifier {
  DrawingService({Future<Directory> Function()? documentsDirectory, http.Client? client})
      : _docs = documentsDirectory ?? getApplicationDocumentsDirectory,
        _client = client ?? http.Client();

  static final _log = Logger('DrawingService');
  final Future<Directory> Function() _docs;
  final http.Client _client;

  String? _server;
  String? _token;
  String photoRoot = '/storage/emulated/0/syncthing';
  File? _outboxFile;

  bool _enabled = false;
  bool _running = false;
  int _rev = -1;
  bool _online = false;

  List<Drawing> _inbox = const [];
  Map<String, String> names = const {'home': 'Michael', 'mum': 'Mum'};
  List<String> reactions = const ['❤️', '😂', '😮', '😢', '👍', '😍'];
  Map<String, int>? _sentReactionCounts;
  final _notices = StreamController<String>.broadcast();

  /// Whether this frame has a drawings.json (server and token).
  bool get configured => _enabled;

  /// Whether drawings are on: set up, and not switched off in Settings.
  bool get enabled => _enabled && prefs.on;

  /// Whether the last call to the server worked.
  bool get online => _online;

  /// Drawings that have arrived and haven't been seen yet, oldest first.
  List<Drawing> get inbox => _inbox;

  /// The settings Mum can change (Settings > Drawings), kept in drawings-prefs.json
  /// beside drawings.json, which holds the server and token and isn't editable here.
  DrawingPrefs prefs = const DrawingPrefs();
  File? _prefsFile;

  Future<void> setPrefs(DrawingPrefs p) async {
    prefs = p;
    notifyListeners();
    try {
      await _prefsFile?.writeAsString(jsonEncode(p.toJson()));
    } catch (e) {
      _log.warning('drawings-prefs.json not saved: $e');
    }
  }

  final _arrivals = StreamController<Drawing>.broadcast();

  /// Drawings that have just arrived (not the ones already waiting when the app started).
  Stream<Drawing> get arrivals => _arrivals.stream;
  Set<String>? _inboxIds;

  /// Every drawing to or from this frame, newest first (without strokes; [fetch] has them).
  Future<List<Drawing>> history({int limit = 100}) async {
    final r = await _client.get(_uri('/history', {'limit': '$limit'}), headers: _headers).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw HttpException('history ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    return [for (final d in (j['drawings'] as List? ?? const [])) Drawing.fromJson(d as Map<String, dynamic>)];
  }

  final Map<String, Drawing> _cache = {};

  /// Short messages to show for a while, e.g. "Michael ❤️ your drawing".
  Stream<String> get notices => _notices.stream;

  String nameOf(String who) => names[who] ?? who;

  Map<String, String> get _headers => {'X-Draw-Token': _token ?? '', 'Content-Type': 'application/json'};
  Uri _uri(String path, [Map<String, String>? q]) => Uri.parse('$_server/v1$path').replace(queryParameters: q);

  /// Reads the settings file and starts following the server. Does nothing without it.
  Future<void> start() async {
    if (_running) return;
    try {
      final dir = await _docs();
      final f = File('${dir.path}/drawings.json');
      if (!await f.exists()) return;
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      _server = (j['server'] as String?)?.replaceAll(RegExp(r'/+$'), '');
      _token = j['token'] as String?;
      if (j['photo_root'] is String) photoRoot = (j['photo_root'] as String).replaceAll(RegExp(r'/+$'), '');
      if (_server == null || _token == null || _server!.isEmpty || _token!.isEmpty) return;
      _outboxFile = File('${dir.path}/drawings-outbox.json');
      _prefsFile = File('${dir.path}/drawings-prefs.json');
      try {
        if (await _prefsFile!.exists()) {
          prefs = DrawingPrefs.fromJson(jsonDecode(await _prefsFile!.readAsString()) as Map<String, dynamic>);
        }
      } catch (e) {
        _log.warning('drawings-prefs.json unreadable: $e');
      }
    } catch (e) {
      _log.warning('drawings.json unreadable: $e');
      return;
    }
    _enabled = true;
    _running = true;
    notifyListeners();
    unawaited(_loop());
  }

  Future<void> _loop() async {
    var backoff = 5;
    while (_running) {
      try {
        final r = await _client
            .get(_uri('/state', {'rev': '$_rev', 'wait': '25'}), headers: _headers)
            .timeout(const Duration(seconds: 40));
        if (!_running) return;
        if (r.statusCode != 200) throw HttpException('state ${r.statusCode}');
        _apply(jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>);
        if (!_online) {
          _online = true;
          _displaySent = null;
          unawaited(_sendDisplay());
          notifyListeners();
        }
        backoff = 5;
        await _flushOutbox();
      } catch (e) {
        if (!_running) return;
        if (_online) {
          _online = false;
          notifyListeners();
        }
        _log.fine('drawing service unreachable: $e');
        await Future.delayed(Duration(seconds: backoff));
        if (!_running) return;
        backoff = (backoff * 2).clamp(5, 60);
      }
    }
  }

  /// This frame's photo layout ('fit' | 'fill' | 'smart', blurred borders), so drawings sent here from the
  /// dashboard show their photo the same way. Sent when it changes, and again after each (re)connection.
  Map<String, dynamic>? _display;
  String? _displaySent;

  void reportDisplay(String fit, bool blur) {
    _display = {'fit': fit, 'blur': blur};
    if (_online) unawaited(_sendDisplay());
  }

  Future<void> _sendDisplay() async {
    final d = _display;
    if (d == null) return;
    final key = jsonEncode(d);
    if (key == _displaySent) return;
    _displaySent = key;
    try {
      await _post('/display', d);
    } catch (e) {
      _displaySent = null;
      _log.fine('display not sent: $e');
    }
  }

  void _apply(Map<String, dynamic> s) {
    _rev = (s['rev'] as num).toInt();
    if (s['names'] is Map) names = Map<String, String>.from(s['names'] as Map);
    if (s['reactions'] is List) reactions = List<String>.from(s['reactions'] as List);
    _inbox = [for (final d in (s['inbox'] as List? ?? const [])) Drawing.fromJson(d as Map<String, dynamic>)];
    final ids = {for (final d in _inbox) d.id};
    final had = _inboxIds;
    _inboxIds = ids;
    if (had != null) {
      for (final d in _inbox) {
        if (!had.contains(d.id)) _arrivals.add(d);
      }
    }

    // Reactions to drawings sent from here: tell the person here.
    final sent = [for (final d in (s['sent'] as List? ?? const [])) Drawing.fromJson(d as Map<String, dynamic>)];
    final counts = {for (final d in sent) d.id: d.reactions.length};
    final before = _sentReactionCounts;
    _sentReactionCounts = counts;
    if (before != null) {
      for (final d in sent) {
        if (d.reactions.length > (before[d.id] ?? 0)) {
          _notices.add('${nameOf(d.to)} ${d.reactions.last.emoji} your drawing');
        }
      }
    }
    notifyListeners();
  }

  /// A drawing with its strokes (kept for the history; reactions may be out of date).
  Future<Drawing> fetch(String id, {bool cached = false}) async {
    if (cached && _cache[id] != null) return _cache[id]!;
    final r = await _client.get(_uri('/drawings/$id'), headers: _headers).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw HttpException('drawing ${r.statusCode}');
    final d = Drawing.fromJson(jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>);
    _cache[id] = d;
    return d;
  }

  Future<void> _post(String path, [Map<String, dynamic>? body]) async {
    final r = await _client
        .post(_uri(path), headers: _headers, body: jsonEncode(body ?? {}))
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw HttpException('$path ${r.statusCode}: ${r.body}');
  }

  Future<void> markShown(String id) => _post('/drawings/$id/shown').catchError((_) {});

  Future<void> markSeen(String id) async {
    await _post('/drawings/$id/seen');
    _inbox = _inbox.where((d) => d.id != id).toList();
    notifyListeners();
  }

  Future<void> react(String id, String emoji) async {
    await _post('/drawings/$id/react', {'emoji': emoji});
    _inbox = _inbox.where((d) => d.id != id).toList();
    notifyListeners();
  }

  /// Where a photo background is on this frame (null if it isn't here).
  File? localPhoto(String relPath) {
    if (relPath.contains('..')) return null;
    final f = File('$photoRoot/$relPath');
    return f.existsSync() ? f : null;
  }

  /// The server's copy of a photo, for one that isn't on this frame.
  ({String url, Map<String, String> headers}) remotePhoto(String relPath) => (
        url: _uri('/photo', {'path': relPath}).toString(),
        headers: {'X-Draw-Token': _token ?? ''},
      );

  /// A photo on this frame as the server knows it: its path inside the shared folder.
  String? sharedPathOf(File photo) {
    final root = '$photoRoot/';
    return photo.path.startsWith(root) ? photo.path.substring(root.length) : null;
  }

  /// Sends a drawing. If the server can't be reached it waits in the outbox; returns
  /// true if it went now.
  Future<bool> send({required List<DrawingStroke> strokes, required DrawingBackground background}) async {
    final body = {
      'aspect': drawingAspect,
      'background': background.toJson(),
      'strokes': [for (final k in strokes) k.toJson()],
    };
    final outbox = await _readOutbox();
    outbox.add(body);
    await _writeOutbox(outbox);
    return _flushOutbox();
  }

  // One flush at a time; a second caller waits for the first, then flushes what's left.
  Future<bool>? _flushing;
  Future<bool> _flushOutbox() async {
    while (_flushing != null) {
      await _flushing;
    }
    final f = _flush();
    _flushing = f;
    try {
      return await f;
    } finally {
      _flushing = null;
    }
  }

  Future<bool> _flush() async {
    try {
      final outbox = await _readOutbox();
      while (outbox.isNotEmpty) {
        try {
          await _post('/drawings', outbox.first);
        } on HttpException catch (e) {
          // A drawing the server refuses (e.g. a photo it doesn't have) would block the rest.
          if (e.message.contains(' 400')) {
            _log.warning('drawing refused, dropped: ${e.message}');
          } else {
            rethrow;
          }
        }
        outbox.removeAt(0);
        await _writeOutbox(outbox);
      }
      return true;
    } catch (e) {
      _log.info('drawing kept in the outbox: $e');
      return false;
    }
  }

  /// How many drawings are waiting to be sent.
  Future<int> pendingCount() async => (await _readOutbox()).length;

  Future<List<Map<String, dynamic>>> _readOutbox() async {
    final f = _outboxFile;
    if (f == null || !await f.exists()) return [];
    try {
      return [for (final x in jsonDecode(await f.readAsString()) as List) Map<String, dynamic>.from(x as Map)];
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeOutbox(List<Map<String, dynamic>> items) async {
    final f = _outboxFile;
    if (f == null) return;
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(items));
    await tmp.rename(f.path);
  }

  @override
  void dispose() {
    _running = false;
    _notices.close();
    _arrivals.close();
    _client.close();
    super.dispose();
  }
}

/// Drawing settings that can be changed on the frame (Settings > Drawings).
class DrawingPrefs {
  /// Drawings on at all: tap to draw, and arriving drawings shown.
  final bool on;

  /// A chime when a drawing or a reaction arrives (never while the screen is off).
  final bool sound;

  /// The chime's volume, 0..1.
  final double volume;

  /// An unseen drawing comes back as a slide after this many photos.
  final int everyPhotos;

  /// The pause on the finished drawing before it plays again, in ms.
  final int holdMs;

  const DrawingPrefs({this.on = true, this.sound = true, this.volume = 0.6, this.everyPhotos = 5, this.holdMs = 2000});

  DrawingPrefs copyWith({bool? on, bool? sound, double? volume, int? everyPhotos, int? holdMs}) => DrawingPrefs(
        on: on ?? this.on,
        sound: sound ?? this.sound,
        volume: volume ?? this.volume,
        everyPhotos: everyPhotos ?? this.everyPhotos,
        holdMs: holdMs ?? this.holdMs,
      );

  factory DrawingPrefs.fromJson(Map<String, dynamic> j) => DrawingPrefs(
        on: j['on'] as bool? ?? true,
        sound: j['sound'] as bool? ?? true,
        volume: ((j['volume'] as num?)?.toDouble() ?? 0.6).clamp(0.0, 1.0),
        everyPhotos: ((j['every_photos'] as num?)?.toInt() ?? 5).clamp(1, 50),
        holdMs: ((j['hold_ms'] as num?)?.toInt() ?? 2000).clamp(0, 10000),
      );

  Map<String, dynamic> toJson() =>
      {'on': on, 'sound': sound, 'volume': volume, 'every_photos': everyPhotos, 'hold_ms': holdMs};
}
