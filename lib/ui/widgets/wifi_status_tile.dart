import 'dart:async';

import 'package:flutter/material.dart';

import '../../infrastructure/services/wifi_status_service.dart';
import '../../l10n/app_localizations.dart';

/// Shows whether the frame is on Wi-Fi and which network, kept up to date while
/// it's on screen. When it isn't connected, a button opens Android's Wi-Fi
/// settings (fork).
///
/// Its own widget, not part of SettingsScreen's state, because every setState
/// there saves the settings.
class WifiStatusTile extends StatefulWidget {
  final VoidCallback onOpenWifiSettings;
  final Future<WifiStatus?> Function() readStatus;

  const WifiStatusTile({
    super.key,
    required this.onOpenWifiSettings,
    this.readStatus = WifiStatusService.read,
  });

  static const refreshInterval = Duration(seconds: 5);

  @override
  State<WifiStatusTile> createState() => _WifiStatusTileState();
}

class _WifiStatusTileState extends State<WifiStatusTile> with WidgetsBindingObserver {
  WifiStatus? _status;
  bool _loaded = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from Android's Wi-Fi settings: check straight away.
    if (state == AppLifecycleState.resumed) {
      _start();
    } else if (state == AppLifecycleState.paused) {
      _timer?.cancel();
    }
  }

  void _start() {
    _timer?.cancel();
    _refresh();
    _timer = Timer.periodic(WifiStatusTile.refreshInterval, (_) => _refresh());
  }

  Future<void> _refresh() async {
    final status = await widget.readStatus();
    if (!mounted) return;
    setState(() {
      _status = status;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final status = _status;
    final connected = status?.connected ?? false;

    final String title;
    final String? subtitle;
    if (!_loaded) {
      title = l10n.wifiChecking;
      subtitle = null;
    } else if (status == null) {
      title = l10n.wifiUnknown;
      subtitle = null;
    } else if (connected) {
      title = l10n.wifiConnected;
      subtitle = status.ssid ?? l10n.wifiNameHidden;
    } else {
      title = l10n.wifiNotConnected;
      subtitle = status.enabled ? null : l10n.wifiOff;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          leading: Icon(
            connected || !_loaded ? Icons.wifi : Icons.wifi_off,
            color: _loaded && status != null && !connected
                ? Theme.of(context).colorScheme.error
                : null,
          ),
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
        ),
        if (_loaded && !connected)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: FilledButton.icon(
              onPressed: widget.onOpenWifiSettings,
              icon: const Icon(Icons.settings),
              label: Text(l10n.openWifiSettings),
            ),
          ),
      ],
    );
  }
}
