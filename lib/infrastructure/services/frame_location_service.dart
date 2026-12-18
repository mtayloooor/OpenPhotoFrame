import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/interfaces/metadata_provider.dart';

/// Where the frame is, roughly, worked out from its internet connection (fork).
/// Used by the "place" photo order to show places nearest the frame first.
///
/// Only looked up while that order is chosen: one request to ipwho.is (or
/// ipapi.co if that fails), kept for a day. Frames have no GPS, and Android's
/// network location needs Google services, which photo frames often lack.
class FrameLocationService extends ChangeNotifier {
  final http.Client _client;
  final _log = Logger('FrameLocationService');

  static const _maxAge = Duration(hours: 24);
  static const _retryAfter = Duration(minutes: 30);
  static const _prefsKey = 'frame_location';

  GpsCoordinates? _location;
  String? _place;
  DateTime? _fetchedAt;
  DateTime? _lastAttempt;
  bool _loaded = false;
  bool _busy = false;

  FrameLocationService({http.Client? client}) : _client = client ?? http.Client();

  /// The frame's location, or null if it isn't known (yet).
  GpsCoordinates? get location => _location;

  /// The town or city, region and country, if known.
  String? get place => _place;

  /// True once a lookup has been tried (so "unknown" is an answer, not "not yet").
  bool get attempted => _lastAttempt != null || _fetchedAt != null;

  bool get busy => _busy;

  /// Loads the location found earlier (no network).
  Future<void> restore() async {
    if (_loaded) return;
    await _loadSaved();
    notifyListeners();
  }

  /// Looks the location up if it's unknown or older than a day. Returns
  /// straight away; listeners are told when it changes.
  void ensureFresh() {
    if (_busy) return;
    unawaited(refresh());
  }

  Future<void> refresh({bool force = false}) async {
    if (_busy) return;
    _busy = true;
    try {
      if (!_loaded) await _loadSaved();
      final now = DateTime.now();
      final fresh = _fetchedAt != null && now.difference(_fetchedAt!) < _maxAge;
      final triedRecently = _lastAttempt != null && now.difference(_lastAttempt!) < _retryAfter;
      if (!force && (fresh || triedRecently)) return;

      _lastAttempt = now;
      final found = await _lookUp();
      if (found != null) {
        _location = found.$1;
        _place = found.$2;
        _fetchedAt = now;
        await _save();
        _log.info('Frame location: $_place (${_location!.latitude}, ${_location!.longitude})');
      } else {
        _log.info('Frame location could not be found');
      }
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<(GpsCoordinates, String?)?> _lookUp() async {
    final services = <(Uri, (GpsCoordinates, String?)? Function(Map<String, dynamic>))>[
      (Uri.parse('https://ipwho.is/'), (j) {
        if (j['success'] == false) return null;
        return _parse(j['latitude'], j['longitude'], [j['city'], j['region'], j['country']]);
      }),
      (Uri.parse('https://ipapi.co/json/'), (j) {
        if (j['error'] == true) return null;
        return _parse(j['latitude'], j['longitude'], [j['city'], j['region'], j['country_name']]);
      }),
    ];
    for (final (uri, parse) in services) {
      try {
        final response = await _client
            .get(uri, headers: {'User-Agent': 'OpenPhotoFrame', 'Accept': 'application/json'})
            .timeout(const Duration(seconds: 10));
        if (response.statusCode != 200) continue;
        final json = jsonDecode(response.body);
        if (json is! Map<String, dynamic>) continue;
        final result = parse(json);
        if (result != null) return result;
      } catch (e) {
        _log.fine('Location lookup at ${uri.host} failed: $e');
      }
    }
    return null;
  }

  static (GpsCoordinates, String?)? _parse(Object? lat, Object? lon, List<Object?> parts) {
    if (lat is! num || lon is! num) return null;
    if (lat == 0 && lon == 0) return null;
    final names = <String>[];
    for (final p in parts) {
      if (p is String && p.trim().isNotEmpty && !names.contains(p.trim())) names.add(p.trim());
    }
    return (GpsCoordinates(lat.toDouble(), lon.toDouble()), names.isEmpty ? null : names.join(', '));
  }

  Future<void> _loadSaved() async {
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _location = GpsCoordinates((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble());
      _place = j['place'] as String?;
      _fetchedAt = DateTime.fromMillisecondsSinceEpoch(j['at'] as int);
    } catch (e) {
      _log.fine('No saved frame location: $e');
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode({
        'lat': _location!.latitude,
        'lon': _location!.longitude,
        'place': _place,
        'at': _fetchedAt!.millisecondsSinceEpoch,
      }),
    );
  }
}
