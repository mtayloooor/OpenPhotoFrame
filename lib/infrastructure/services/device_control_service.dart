import 'dart:io';

import 'package:flutter/services.dart';
import 'package:logging/logging.dart';

/// What Android itself does for the app, so Settings can show it (fork).
class SystemLaunchInfo {
  /// The app is the default Home app: Android opens it at start-up and reopens
  /// it straight away if it closes.
  final bool isHomeApp;
  final bool isDeviceOwner;
  final bool keepAliveRunning;
  final bool canReboot;

  const SystemLaunchInfo({
    this.isHomeApp = false,
    this.isDeviceOwner = false,
    this.keepAliveRunning = false,
    this.canReboot = false,
  });

  /// Android starts the app at boot by itself.
  bool get systemStartsOnBoot => isHomeApp;

  /// Android brings the app back by itself when it's closed or killed.
  bool get systemKeepsRunning => isHomeApp;
}

/// Reboot the device, restart the app, and read [SystemLaunchInfo] (Android only).
class DeviceControlService {
  static const _channel = MethodChannel('io.github.micw.openphotoframe/device_control');
  static final _log = Logger('DeviceControlService');

  static Future<SystemLaunchInfo?> launchInfo() async {
    if (!Platform.isAndroid) return null;
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('launchInfo');
      if (map == null) return null;
      return SystemLaunchInfo(
        isHomeApp: map['isHomeApp'] == true,
        isDeviceOwner: map['isDeviceOwner'] == true,
        keepAliveRunning: map['keepAliveRunning'] == true,
        canReboot: map['canReboot'] == true,
      );
    } catch (e) {
      _log.warning('Could not read launch info: $e');
      return null;
    }
  }

  /// Reboots the device. Returns false if it can't (not device owner, no root).
  static Future<bool> reboot() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('reboot') ?? false;
    } catch (e) {
      _log.warning('Reboot failed: $e');
      return false;
    }
  }

  /// Ends the app and starts it again a moment later.
  static Future<bool> restartApp() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('restartApp') ?? false;
    } catch (e) {
      _log.warning('Restart failed: $e');
      return false;
    }
  }
}
