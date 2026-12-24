import 'dart:io';
import 'package:flutter/services.dart';

/// Opens other apps on the device from Settings (Android only).
class AppLauncherService {
  static const _channel =
      MethodChannel('io.github.micw.openphotoframe/app_launcher');

  static const androidSettings = 'settings';
  static const wifiSettings = 'wifi_settings';
  static const tailscale = 'com.tailscale.ipn';
  static const syncthingFork = 'com.github.catfriend1.syncthingfork';
  static const syncthing = 'com.nutomic.syncthingandroid';

  static Future<bool> isAvailable(String target) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('isAvailable', {'target': target}) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> open(String target) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('open', {'target': target}) ?? false;
    } catch (_) {
      return false;
    }
  }
}
