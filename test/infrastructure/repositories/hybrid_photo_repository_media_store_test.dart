import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_photo_frame/domain/photo_order.dart';
import 'package:open_photo_frame/infrastructure/repositories/hybrid_photo_repository.dart';
import 'package:open_photo_frame/infrastructure/services/noop_sync_service.dart';
import 'package:open_photo_frame/infrastructure/services/photo_service.dart';
import 'package:open_photo_frame/infrastructure/strategies/photo_order_strategy.dart';
import 'package:photo_manager/photo_manager.dart';

import 'hybrid_photo_repository_test.dart'
    show FakeConfigProvider, FakeMetadataProvider, FakeStorageProvider;

class DevicePhotosConfig extends FakeConfigProvider {
  String source = 'device_photos';
  Map<String, dynamic> album = {'albumId': 'mum'};

  @override
  String get activeSourceType => source;

  @override
  Map<String, dynamic> getSourceConfig(String type) => album;

  @override
  void setSourceConfig(String type, Map<String, dynamic> config) => album = config;
}

class FakeAsset extends AssetEntity {
  FakeAsset(this._store, {required super.id, required int modified})
      : super(
          typeInt: 1,
          width: 40,
          height: 30,
          createDateSecond: 1000,
          modifiedDateSecond: modified,
        );

  final FakeMediaStore _store;

  @override
  Future<File?> get file async {
    if (_store.unreadable.contains(id)) throw PlatformException(code: 'gone');
    return File('/photos/$id');
  }
}

/// Stands in for photo_manager's Android side. Like the real one, it reports
/// changes only between notify(true) and notify(false).
///
/// Most of it answers on the plugin's method channel. The list of photos is
/// overridden instead: photo_manager refuses to build one, or to give a photo's
/// file, on Linux, where GitHub runs these tests.
class FakeMediaStore extends PhotoManagerPlugin {
  static const _main = MethodChannel('com.fluttercandies/photo_manager');
  static const _notify = 'com.fluttercandies/photo_manager/notify';
  static const _granted = 3, _denied = 2; // PermissionState.authorized, .denied

  final Map<String, Map<String, int>> albums = {'mum': {}, 'other': {}}; // name -> modified
  final Set<String> unreadable = {};
  bool granted = true;
  bool notifying = false;
  final List<bool> notifyCalls = [];
  int scans = 0;
  int prompts = 0;
  Completer<void>? holdScan;

  TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void install() {
    _messenger.setMockMethodCallHandler(_main, _handle);
    PhotoManager.withPlugin(this);
  }

  void uninstall() {
    PhotoManager.withPlugin(PhotoManagerPlugin());
    _messenger.setMockMethodCallHandler(_main, null);
  }

  Future<Object?> _handle(MethodCall call) async {
    final args = call.arguments is Map ? call.arguments as Map : const {};
    switch (call.method) {
      case 'requestPermissionExtend':
        prompts++;
        return granted ? _granted : _denied;
      case 'getPermissionState':
        return granted ? _granted : _denied;
      case 'notify':
        notifying = args['notify'] as bool;
        notifyCalls.add(notifying);
        return null;
      case 'getAssetPathList':
        scans++;
        return {
          'data': [
            for (final id in albums.keys)
              {'id': id, 'name': id, 'assetCount': albums[id]!.length, 'isAll': false},
          ],
        };
      case 'getAssetCountFromPath':
        return albums[args['id']]!.length;
    }
    throw UnimplementedError(call.method);
  }

  @override
  Future<List<AssetEntity>> getAssetListRange(
    String id, {
    required RequestType type,
    required int start,
    required int end,
    required PMFilter? optionGroup,
  }) async {
    final list = [
      for (final e in albums[id]!.entries) FakeAsset(this, id: e.key, modified: e.value),
    ];
    await holdScan?.future;
    return list;
  }

  void change() {
    if (!notifying) return;
    _messenger.handlePlatformMessage(
      _notify,
      const StandardMethodCodec().encodeMethodCall(const MethodCall('change', {'type': 'insert'})),
      (_) {},
    );
  }

  void add(String name, {int modified = 1, String album = 'mum'}) {
    albums[album]![name] = modified;
    change();
  }

  void remove(String name) {
    albums['mum']!.remove(name);
    change();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMediaStore store;
  late DevicePhotosConfig config;
  late FakeStorageProvider storage;
  late HybridPhotoRepository repository;
  late Directory folder;
  var disposed = false;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('hybrid_media_store_test_');
    store = FakeMediaStore()..install();
    store.albums['mum'] = {'a.jpg': 1, 'b.jpg': 1};
    store.albums['other'] = {'z.jpg': 1};
    config = DevicePhotosConfig();
    storage = FakeStorageProvider(folder);
    disposed = false;
    repository = HybridPhotoRepository(
      storageProvider: storage,
      metadataProvider: FakeMetadataProvider(),
      configProvider: config,
      mediaChangeDelay: const Duration(milliseconds: 40),
      mediaChangeMaxDelay: const Duration(milliseconds: 200),
    );
  });

  tearDown(() async {
    if (!disposed) repository.dispose();
    await pumpEventQueue();
    store.uninstall();
    storage.dispose();
    await folder.delete(recursive: true);
  });

  List<String> names() =>
      [for (final p in repository.photos) p.file.path.split('/').last]..sort();
  Future<void> settle() => Future.delayed(const Duration(milliseconds: 150));

  test('a photo added while running joins the list', () async {
    await repository.initialize();
    expect(names(), ['a.jpg', 'b.jpg']);

    store.add('c.jpg');
    await settle();

    expect(names(), ['a.jpg', 'b.jpg', 'c.jpg']);
    expect(store.notifyCalls, [true]);
  });

  test('a removed photo leaves the list', () async {
    await repository.initialize();
    store.remove('a.jpg');
    await settle();
    expect(names(), ['b.jpg']);
  });

  test('a changed photo has its EXIF read again; the others keep theirs', () async {
    await repository.initialize();
    for (final p in repository.photos) {
      p.setExifMetadata(captureDate: DateTime(2020));
    }

    store.add('a.jpg', modified: 2);
    await settle();

    final byName = {for (final p in repository.photos) p.file.path: p};
    expect(byName['/photos/a.jpg']!.exifLoaded, isFalse);
    expect(byName['/photos/b.jpg']!.captureDate, DateTime(2020));
  });

  test('a burst of changes causes one scan', () async {
    await repository.initialize();
    final before = store.scans;
    for (var i = 0; i < 100; i++) {
      store.add('new$i.jpg');
    }
    await settle();
    expect(store.scans, before + 1);
    expect(repository.photos, hasLength(102));
  });

  test('a steady stream of changes cannot put the scan off for ever', () async {
    await repository.initialize();
    final before = store.scans;
    final watch = Stopwatch()..start();
    var i = 0;
    while (watch.elapsedMilliseconds < 500) {
      store.add('new${i++}.jpg');
      await Future.delayed(const Duration(milliseconds: 5));
    }
    expect(store.scans, greaterThan(before));
  });

  test('a change during a scan is followed by another scan', () async {
    await repository.initialize();
    store.holdScan = Completer();
    store.add('c.jpg');
    await settle(); // that scan has its list, without d.jpg, and is held up
    store.add('d.jpg');
    await settle();
    store.holdScan!.complete();
    store.holdScan = null;
    await settle();
    expect(names(), ['a.jpg', 'b.jpg', 'c.jpg', 'd.jpg']);
  });

  test('a photo that vanishes during the scan does not lose the others', () async {
    await repository.initialize();
    store.unreadable.add('a.jpg');
    store.add('c.jpg');
    await settle();
    expect(names(), ['b.jpg', 'c.jpg']);
  });

  test('a change never asks for the photo permission', () async {
    store.granted = false;
    await repository.initialize();
    final before = store.prompts;
    store.change();
    await settle();
    expect(store.prompts, before);
  });

  test('dispose stops the notifications and any pending scan', () async {
    await repository.initialize();
    final before = store.scans;
    store.add('c.jpg');
    await pumpEventQueue();
    repository.dispose();
    disposed = true;
    await settle();
    expect(store.notifyCalls, [true, false]);
    expect(store.scans, before);
  });

  test('switching to a folder stops them, switching back starts them once', () async {
    await repository.initialize();
    config.source = '';
    await repository.reinitialize();
    expect(store.notifying, isFalse);
    expect(repository.photos, isEmpty);

    config.source = 'device_photos';
    await repository.reinitialize();
    expect(store.notifyCalls, [true, false, true]);

    final before = store.scans;
    store.add('c.jpg');
    await settle();
    expect(names(), ['a.jpg', 'b.jpg', 'c.jpg']);
    expect(store.scans, before + 1);
  });

  test('a scan of the old album does not overwrite the new one', () async {
    await repository.initialize();
    store.holdScan = Completer();
    store.add('c.jpg');
    await settle();
    final seen = <List<String>>[];
    final sub = repository.onPhotosChanged.listen((_) => seen.add(names()));
    repository.setSelectedAlbum('other');
    store.holdScan!.complete();
    store.holdScan = null;
    await settle();
    expect(seen, [
      ['z.jpg'],
    ]);
    expect(store.notifyCalls, [true]);

    store.add('y.jpg', album: 'other');
    await settle();
    expect(names(), ['y.jpg', 'z.jpg']);
    await sub.cancel();
  });

  test('the slideshow takes the changes in without skipping or repeating', () async {
    store.albums['mum'] = {for (var i = 0; i < 6; i++) 'p$i.jpg': 1};
    final service = PhotoService(
      syncProviderFactory: () => NoOpSyncService(),
      playlistStrategy: PhotoOrderStrategy(
        settings: () => const PhotoOrderSettings(order: PhotoOrder.shuffle),
        random: Random(1),
      ),
      repository: repository,
      configProvider: config,
      storageProvider: storage,
    );
    await service.initialize();
    String name(photo) => photo!.file.path.split('/').last;

    final shown = [name(service.nextPhoto()), name(service.nextPhoto())];
    final current = service.nextPhoto()!;
    shown.add(name(current));

    // One new, one of those already shown changed, another deleted.
    store.add('new.jpg');
    store.add(shown[0], modified: 2);
    store.remove(shown[1]);
    await settle();

    expect(service.containsPhoto(current), isTrue, reason: 'it stays on screen');
    // Back skips the deleted photo, and shows the changed one as it is now.
    final back = service.previousPhoto()!;
    expect(name(back), shown[0]);
    expect(back.date, DateTime.fromMillisecondsSinceEpoch(2000));
    expect(name(service.nextPhoto()), shown[2]);

    // The rest of the round: every photo not shown yet, and the new one.
    final rest = {for (var i = 0; i < 4; i++) name(service.nextPhoto())};
    expect(rest, {
      for (var i = 0; i < 6; i++)
        if (!shown.contains('p$i.jpg')) 'p$i.jpg',
      'new.jpg',
    });

    service.dispose();
    disposed = true;
  });
}
