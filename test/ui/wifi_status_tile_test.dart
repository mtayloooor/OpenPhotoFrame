import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_photo_frame/infrastructure/services/wifi_status_service.dart';
import 'package:open_photo_frame/l10n/app_localizations.dart';
import 'package:open_photo_frame/ui/widgets/wifi_status_tile.dart';

void main() {
  WifiStatus? status;
  var opened = 0;

  Future<void> show(WidgetTester tester) async {
    opened = 0;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: WifiStatusTile(
          readStatus: () async => status,
          onOpenWifiSettings: () => opened++,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('connected: shows the network, no button', (tester) async {
    status = const WifiStatus(enabled: true, connected: true, ssid: 'Home Network');
    await show(tester);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Home Network'), findsOneWidget);
    expect(find.text('Open Wi-Fi settings'), findsNothing);
  });

  testWidgets('connected, but Android hides the name', (tester) async {
    status = const WifiStatus(enabled: true, connected: true);
    await show(tester);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Open Wi-Fi settings'), findsNothing);
  });

  testWidgets('not connected: says so, and the button opens the settings', (tester) async {
    status = const WifiStatus(enabled: true);
    await show(tester);
    expect(find.text('Not connected'), findsOneWidget);
    await tester.tap(find.text('Open Wi-Fi settings'));
    expect(opened, 1);
  });

  testWidgets('Wi-Fi switched off', (tester) async {
    status = const WifiStatus();
    await show(tester);
    expect(find.text('Not connected'), findsOneWidget);
    expect(find.text('Wi-Fi is switched off.'), findsOneWidget);
    expect(find.text('Open Wi-Fi settings'), findsOneWidget);
  });

  testWidgets('status unreadable: still offers the settings', (tester) async {
    status = null;
    await show(tester);
    expect(find.text('Open Wi-Fi settings'), findsOneWidget);
  });

  testWidgets('follows changes while on screen', (tester) async {
    status = const WifiStatus(enabled: true);
    await show(tester);
    expect(find.text('Not connected'), findsOneWidget);
    status = const WifiStatus(enabled: true, connected: true, ssid: 'Home Network');
    await tester.pump(WifiStatusTile.refreshInterval);
    await tester.pump();
    expect(find.text('Home Network'), findsOneWidget);
    expect(find.text('Open Wi-Fi settings'), findsNothing);
  });

  test('a name is only kept while connected', () {
    expect(WifiStatus.fromMap({'enabled': true, 'connected': true, 'ssid': 'A'}).ssid, 'A');
    expect(WifiStatus.fromMap({'enabled': true, 'connected': false, 'ssid': 'A'}).ssid, isNull);
    expect(WifiStatus.fromMap({}).connected, isFalse);
  });
}
