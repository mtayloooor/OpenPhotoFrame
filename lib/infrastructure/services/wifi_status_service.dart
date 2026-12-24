import 'dart:io';

import 'package:flutter/services.dart';
import 'package:logging/logging.dart';

/// The frame's Wi-Fi connection, for Settings > Android (fork).
class WifiStatus {
  /// Wi-Fi is switched on.
  final bool enabled;
  final bool connected;

  /// The network's name. Null when not connected, or when Android won't say
  /// (newer versions hide it from apps without location permission).
  final String? ssid;

  const WifiStatus({this.enabled = false, this.connected = false, this.ssid});

  factory WifiStatus.fromMap(Map<String, dynamic> map) {
    final connected = map['connected'] == true;
    final ssid = map['ssid'];
    return WifiStatus(
      enabled: map['enabled'] == true,
      connected: connected,
      ssid: connected && ssid is String && ssid.isNotEmpty ? ssid : null,
    );
  }
}

/// Reads [WifiStatus] (Android only).
class WifiStatusService {
  static const _channel = MethodChannel('io.github.micw.openphotoframe/wifi_status');
  static final _log = Logger('WifiStatusService');

  /// Null if it can't be read.
  static Future<WifiStatus?> read() async {
    if (!Platform.isAndroid) return null;
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('status');
      return map == null ? null : WifiStatus.fromMap(map);
    } catch (e) {
      _log.warning('Could not read the Wi-Fi status: $e');
      return null;
    }
  }
}
