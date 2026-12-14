import 'dart:io';

import 'package:flutter/services.dart';

/// The drawing chime (fork feature): played natively (ChimeHandler.kt).
class ChimeService {
  static const _channel = MethodChannel('io.github.micw.openphotoframe/chime');

  static Future<void> play(double volume) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('play', {'volume': volume});
    } catch (_) {
      // No sound is better than a crash.
    }
  }
}
