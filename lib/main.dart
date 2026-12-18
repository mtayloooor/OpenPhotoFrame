import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_localizations.dart';
import 'package:logging/logging.dart';
import 'package:provider/provider.dart';

import 'domain/interfaces/config_provider.dart';
import 'domain/interfaces/metadata_provider.dart';
import 'domain/interfaces/playlist_strategy.dart';
import 'domain/interfaces/sync_provider.dart';
import 'domain/interfaces/storage_provider.dart';
import 'domain/interfaces/photo_repository.dart';
import 'domain/interfaces/display_controller.dart';
import 'domain/photo_order.dart';
import 'infrastructure/services/app_initializer.dart';
import 'infrastructure/services/json_config_service.dart';
import 'infrastructure/services/exif_metadata_provider.dart';
import 'infrastructure/services/webdav_source_config.dart';
import 'infrastructure/services/webdav_sync_service.dart';
import 'infrastructure/services/noop_sync_service.dart';
import 'infrastructure/services/photo_service.dart';
import 'infrastructure/services/local_storage_provider.dart';
import 'infrastructure/services/native_display_controller.dart';
import 'infrastructure/services/update_service.dart';
import 'infrastructure/services/drawing_service.dart';
import 'infrastructure/repositories/hybrid_photo_repository.dart';
import 'infrastructure/services/file_playlist_state_store.dart';
import 'infrastructure/services/frame_location_service.dart';
import 'infrastructure/services/photo_metadata_indexer.dart';
import 'infrastructure/strategies/photo_order_strategy.dart';
import 'ui/dialogs/update_dialog.dart';
import 'ui/screens/slideshow_screen.dart';

/// Used by the auto-updater to show the update prompt over the running app.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  // Setup Logging
  Logger.root.level = Level.ALL;
  Logger.root.onRecord.listen((record) {
    print('${record.level.name}: ${record.time}: ${record.message}');
    if (record.error != null) {
      print('ERROR: ${record.error}');
    }
    if (record.stackTrace != null) {
      print(record.stackTrace);
    }
  });

  WidgetsFlutterBinding.ensureInitialized();

  // Hide Status Bar and Navigation Bar (Immersive Mode)
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final configService = JsonConfigService();
  final appInitializer = AppInitializer(configProvider: configService);
  final initializationResult = await appInitializer.initialize();

  runApp(
    OpenPhotoFrameApp(
      configProvider: configService,
      initialConfigLoadResult: initializationResult.configLoadResult,
    ),
  );
}

class OpenPhotoFrameApp extends StatelessWidget {
  final JsonConfigService configProvider;
  final ConfigLoadResult initialConfigLoadResult;

  const OpenPhotoFrameApp({
    super.key,
    required this.configProvider,
    this.initialConfigLoadResult = const ConfigLoadResult.clean(),
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // 1. Infrastructure Services (Singletons)
        ChangeNotifierProvider<ConfigProvider>.value(value: configProvider),
        ProxyProvider<ConfigProvider, StorageProvider>(
          update: (_, config, previous) => 
              previous ?? LocalStorageProvider(configProvider: config),
          dispose: (_, storage) => (storage as LocalStorageProvider).dispose(),
        ),
        Provider<MetadataProvider>(
          create: (_) => ExifMetadataProvider(),
        ),
        // The frame's rough location, for the "place" photo order (fork)
        ChangeNotifierProvider<FrameLocationService>(
          create: (_) => FrameLocationService()..restore(),
        ),
        Provider<DisplayController>(
          create: (_) => NativeDisplayController(),
          dispose: (_, controller) => controller.dispose(),
        ),
        
        // Repository needs Storage, Metadata, and Config - REUSE existing instance
        ProxyProvider3<StorageProvider, MetadataProvider, ConfigProvider, PhotoRepository>(
          update: (_, storage, metadata, config, previous) => 
              previous ?? HybridPhotoRepository(
                storageProvider: storage,
                metadataProvider: metadata,
                configProvider: config,
              ),
          dispose: (_, repo) => repo.dispose(),
        ),

        // Reads every photo's date taken and GPS for the orders that need them (fork)
        ProxyProvider<PhotoRepository, PhotoMetadataIndexer>(
          update: (_, repo, previous) =>
              previous ?? PhotoMetadataIndexer(repository: repo),
          dispose: (_, indexer) => indexer.dispose(),
        ),

        // The photo order chosen in Settings → Slideshow (fork)
        Provider<PlaylistStrategy>(
          create: (context) {
            final config = context.read<ConfigProvider>();
            final frameLocation = context.read<FrameLocationService>();
            final indexer = context.read<PhotoMetadataIndexer>();
            return PhotoOrderStrategy(
              settings: () {
                final order = config.photoOrder;
                if (order == PhotoOrder.location) frameLocation.ensureFresh();
                return PhotoOrderSettings(
                  order: order,
                  reverse: config.photoOrderReverse,
                  origin: frameLocation.location,
                );
              },
              onNeedsMetadata: indexer.ensureIndexed,
              store: FilePlaylistStateStore(),
            );
          },
        ),
        
        // 2. Application Services (Dependent on Infrastructure)
        // Note: SyncProvider is created dynamically via factory to pick up config changes
        // REUSE existing PhotoService instance
        ChangeNotifierProvider<PhotoService>(
          create: (context) {
            final storage = context.read<StorageProvider>();
            final playlist = context.read<PlaylistStrategy>();
            final repo = context.read<PhotoRepository>();
            final config = context.read<ConfigProvider>();

            // Factory function that creates a SyncProvider with current config
            SyncProvider createSyncProvider() {
              final type = config.activeSourceType;
              final sourceConfig = config.getSourceConfig(type);

              if (type == 'nextcloud_link') {
                final webdavConfig = WebDavSourceConfig.fromMap(sourceConfig);
                if (webdavConfig.url.isNotEmpty) {
                  return WebDavSyncService.fromConfig(webdavConfig, storage);
                }
              }

              return NoOpSyncService();
            }

            return PhotoService(
              syncProviderFactory: createSyncProvider,
              playlistStrategy: playlist,
              repository: repo,
              configProvider: config,
              storageProvider: storage,
            );
          },
        ),

        // Drawings to and from the home frame (fork; off unless drawings.json is set up)
        ChangeNotifierProvider<DrawingService>(
          lazy: false,
          create: (_) => DrawingService()..start(),
        ),

        // Opt-in GitHub self-updater (no-op unless enabled in settings)
        ChangeNotifierProvider<UpdateService>(
          lazy: false,
          create: (context) {
            final service = UpdateService(
              configProvider: context.read<ConfigProvider>(),
            );
            service.onUpdateAvailable = (info) {
              final navContext = appNavigatorKey.currentContext;
              if (navContext != null) {
                showUpdateDialog(navContext, info, service);
              }
            };
            service.start();
            return service;
          },
        ),
      ],
      child: MaterialApp(
        navigatorKey: appNavigatorKey,
        title: 'OpenPhotoFrame',
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [
          Locale('en'),
          Locale('de'),
        ],
        themeMode: ThemeMode.dark,
        darkTheme: ThemeData(
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.deepPurple,
            brightness: Brightness.dark,
          ),
          useMaterial3: true,
          scaffoldBackgroundColor: Colors.black,
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
        ),
        theme: ThemeData(
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.deepPurple,
            brightness: Brightness.dark,
          ),
          useMaterial3: true,
          scaffoldBackgroundColor: Colors.black,
        ),
        home: SlideshowScreen(
          initialConfigLoadResult: initialConfigLoadResult,
        ),
      ),
    );
  }
}
