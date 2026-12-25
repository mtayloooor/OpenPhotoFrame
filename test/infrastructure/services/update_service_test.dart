import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_photo_frame/infrastructure/services/update_service.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../repositories/hybrid_photo_repository_test.dart' show FakeConfigProvider;

class UpdateConfig extends FakeConfigProvider {
  @override
  bool autoUpdateEnabled = true;
  @override
  bool autoUpdateSilent = false;
  @override
  String? autoUpdateSkippedVersion;
  @override
  DateTime? autoUpdateLastCheck;
}

class FakeGitHub implements HttpClientAdapter {
  FutureOr<ResponseBody> Function() answer = () => release('1.24.1');

  static ResponseBody json(Object body, [int status = 200]) => ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );

  static ResponseBody release(String version, {bool apk = true}) => json({
        'tag_name': 'v$version',
        'assets': [
          if (apk) {'name': 'app-$version.apk', 'browser_download_url': 'https://example.test/a.apk'},
        ],
      });

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async =>
      await answer();

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeGitHub gitHub;
  late UpdateConfig config;
  late UpdateService service;
  late List<String> offered;

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'a',
      packageName: 'a',
      version: '1.24.1',
      buildNumber: '33',
      buildSignature: '',
    );
    gitHub = FakeGitHub();
    config = UpdateConfig();
    offered = [];
    service = UpdateService(
      configProvider: config,
      dio: Dio()..httpClientAdapter = gitHub,
      supported: true,
      isDeviceOwner: () async => true,
    )..onUpdateAvailable = (info) => offered.add(info.version);
  });

  Future<UpdateCheckStatus> check() => service.checkForUpdate(manual: true);

  test('says up to date only when GitHub has nothing newer', () async {
    expect(await check(), UpdateCheckStatus.upToDate);
    expect(config.autoUpdateLastCheck, isNotNull);
  });

  test('offers a newer release', () async {
    gitHub.answer = () => FakeGitHub.release('1.25.0');
    expect(await check(), UpdateCheckStatus.available);
    expect(offered, ['1.25.0']);
  });

  test('a refused or failed request is a failure, not up to date', () async {
    gitHub.answer = () => FakeGitHub.json({'message': 'API rate limit exceeded'}, 403);
    expect(await check(), UpdateCheckStatus.failed);
    gitHub.answer = () => throw Exception('no network');
    expect(await check(), UpdateCheckStatus.failed);
    expect(config.autoUpdateLastCheck, isNull);

    gitHub.answer = () => FakeGitHub.release('1.25.0');
    expect(await check(), UpdateCheckStatus.available, reason: 'a failure does not block the next check');
  });

  test('a release still being uploaded is not ready, and is looked for again', () async {
    gitHub.answer = () => FakeGitHub.release('1.25.0', apk: false);
    expect(await check(), UpdateCheckStatus.notReady);
    expect(config.autoUpdateLastCheck, isNull);
  });

  test('a check during another says busy', () async {
    final hold = Completer<ResponseBody>();
    gitHub.answer = () => hold.future;
    final first = check();
    expect(await check(), UpdateCheckStatus.busy);
    hold.complete(FakeGitHub.release('1.24.1'));
    expect(await first, UpdateCheckStatus.upToDate);
  });

  test('a silent install that fails says so', () async {
    config.autoUpdateSilent = true;
    gitHub.answer = () => FakeGitHub.release('1.25.0');
    expect(await check(), UpdateCheckStatus.installFailed); // nowhere to download to in a test
    expect(offered, isEmpty);
  });

  test('requests have time limits', () {
    expect(UpdateService.networkOptions.connectTimeout, isNotNull);
    expect(UpdateService.networkOptions.receiveTimeout, isNotNull);
  });
}
