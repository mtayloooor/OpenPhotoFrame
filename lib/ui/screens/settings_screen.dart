import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../l10n/app_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import '../../domain/interfaces/config_provider.dart';
import '../../domain/interfaces/display_controller.dart';
import '../../domain/models/overlay_text_style.dart';
import '../../domain/interfaces/photo_repository.dart';
import '../../domain/interfaces/storage_provider.dart';
import '../../domain/interfaces/sync_provider.dart';
import '../../infrastructure/repositories/hybrid_photo_repository.dart';
import '../../infrastructure/services/photo_service.dart';
import '../../infrastructure/services/native_updater_service.dart';
import '../../infrastructure/services/update_service.dart';
import '../../infrastructure/services/webdav_source_config.dart';
import '../../infrastructure/services/webdav_sync_service.dart';
import '../../infrastructure/services/autostart_service.dart';
import '../../infrastructure/services/native_screen_control_service.dart';
import '../../infrastructure/services/keep_alive_service.dart';
import '../../infrastructure/services/app_launcher_service.dart';
import '../../infrastructure/services/chime_service.dart';
import '../../infrastructure/services/drawing_service.dart';
import '../../infrastructure/services/device_control_service.dart';
import '../../infrastructure/services/frame_location_service.dart';
import '../../domain/photo_order.dart';
import '../widgets/overlay_fonts.dart';
import '../../domain/models/overlay_line_order.dart';
import '../widgets/photo_info_overlay.dart';
import '../widgets/wifi_status_tile.dart';
import 'package:permission_handler/permission_handler.dart';
import '../slide_durations.dart';

const PermissionRequestOption _devicePhotoPermissionRequest =
    PermissionRequestOption(
      androidPermission: AndroidPermission(
        type: RequestType.image,
        mediaLocation: false,
      ),
    );

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with WidgetsBindingObserver {
  static const TimeOfDay _defaultFridaySaturdayNightStartTime = TimeOfDay(
    hour: 23,
    minute: 0,
  );

  late int _slideDurationSeconds;
  late double _transitionDurationSeconds;
  late bool _blurBorders;
  late String _photoFit;
  late String _syncType;
  late TextEditingController _nextcloudUrlController;
  late WebDavAuthMode _webdavAuthMode;
  late TextEditingController _webdavUserController;
  late TextEditingController _webdavPasswordController;
  late bool _webdavAllowInvalidCertificate;
  late int _syncIntervalMinutes;
  late bool _deleteOrphanedFiles;
  late bool _autostartOnBoot;
  late bool _keepAliveEnabled;
  late String _photoOrder;
  late bool _photoOrderReverse;
  // What Android itself does for the app (Home app etc.); null until read.
  SystemLaunchInfo? _launchInfo;
  late bool _autoUpdateEnabled;
  late bool _autoUpdateSilent;
  bool _isDeviceOwner = false;
  
  // Clock settings
  late bool _showClock;
  late String _clockSize;
  late String _clockPosition;
  
  // Photo info settings
  late bool _showPhotoInfo;
  late String _photoInfoPosition;
  late List<String> _overlayLineOrder;
  late OverlayTextStyle _captionTextStyle;
  late OverlayTextStyle _dateTextStyle;
  late bool _geocodingEnabled;
  late String _metadataFont;
  late String _photoDateFormat;
  late bool _photoDateFallbackToFile;
  late bool _showCaption;
  
  // Display schedule settings
  late bool _scheduleEnabled;
  late TimeOfDay _dayStartTime;
  late TimeOfDay _nightStartTime;
  TimeOfDay? _fridaySaturdayNightStartTime;
  TimeOfDay? _lastFridaySaturdayNightStartTime;
  late bool _useNativeScreenOff;
  bool _deviceAdminEnabled = false;

  // Screen brightness while the photos show (null = the system's)
  double? _screenBrightness;
  // Where the slider sits while brightness is automatic
  double _brightnessSlider = 1.0;
  
  // Screen orientation setting
  late String _screenOrientation;

  // Which settings page is open (null = the main page)
  String? _page;

  // Other apps found on the device (Android page)
  Map<String, bool> _otherApps = const {};

  bool _isTestingConnection = false;
  String? _connectionTestResult;
  bool? _connectionTestSuccess;

  late WebDavFolderSyncMode _nextcloudFolderSyncMode;
  late Set<String> _selectedNextcloudFolders;
  List<WebDavFolder> _availableNextcloudFolders = [];
  // Number of locally synced images per folder path (relative). Used to show
  // "synced / total" in the picker.
  Map<String, int> _localFolderImageCounts = const {};
  bool _isLoadingNextcloudFolders = false;
  String? _nextcloudFolderLoadError;
  
  // Local folder path
  late String _localFolderPath;
  String _defaultFolderPath = '';
  String _appVersion = '';
  
  // Device photos album selection (Android only)
  List<AssetPathEntity> _availableAlbums = [];
  String? _selectedAlbumId;
  bool _isLoadingAlbums = false;
  
  // Track original values to detect changes
  late String _originalSyncType;
  late WebDavSourceConfig _originalWebDavSourceConfig;

  // Changes are saved as they're made (see setState below), so what the
  // frame shows always matches what Settings shows, even if the app is
  // closed, updated or restarted while Settings is open.
  Timer? _autoSaveTimer;
  bool _autoSaveReady = false;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    
    // Exit immersive mode to show status bar and navigation
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
    );
    
    // Allow all orientations in settings for easier configuration
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    
    final config = context.read<ConfigProvider>();
    _slideDurationSeconds = config.slideDurationSeconds < 0 ? 600 : config.slideDurationSeconds;
    _transitionDurationSeconds = (config.transitionDurationMs / 1000.0).clamp(0.5, 5.0);
    _blurBorders = config.blurBorders;
    _photoFit = config.photoFit;
    _photoOrder = config.photoOrder;
    _photoOrderReverse = config.photoOrderReverse;
    // Default sync type: app_folder on Android, local_folder on Desktop
    final defaultSyncType = Platform.isAndroid ? 'app_folder' : 'local_folder';
    _syncType = config.activeSourceType.isEmpty ? defaultSyncType : config.activeSourceType;
    _localFolderPath = config.customPhotoPath ?? '';
    _syncIntervalMinutes = config.syncIntervalMinutes;
    _deleteOrphanedFiles = config.deleteOrphanedFiles;
    _autostartOnBoot = config.autostartOnBoot;
    _keepAliveEnabled = config.keepAliveEnabled;
    _autoUpdateEnabled = config.autoUpdateEnabled;
    _autoUpdateSilent = config.autoUpdateSilent;
    if (Platform.isAndroid) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final isOwner = await NativeUpdaterService.isDeviceOwner();
        if (mounted) {
          setState(() => _isDeviceOwner = isOwner);
        }
      });
    }
    _showClock = config.showClock;
    _clockSize = config.clockSize;
    _clockPosition = config.clockPosition;
    
    // Photo info settings
    _showPhotoInfo = config.showPhotoInfo;
    _photoInfoPosition = config.photoInfoPosition;
    _overlayLineOrder = config.overlayLineOrder;
    _captionTextStyle = config.captionTextStyle;
    _dateTextStyle = config.dateTextStyle;
    _geocodingEnabled = config.geocodingEnabled;
    _metadataFont = config.metadataFont;
    _photoDateFormat = config.photoDateFormat;
    _photoDateFallbackToFile = config.photoDateFallbackToFile;
    _showCaption = config.showCaption;
    
    // Display schedule settings
    _scheduleEnabled = config.scheduleEnabled;
    _dayStartTime = TimeOfDay(hour: config.dayStartHour, minute: config.dayStartMinute);
    _nightStartTime = TimeOfDay(hour: config.nightStartHour, minute: config.nightStartMinute);
    final fridaySaturdayNightStartHour = config.fridaySaturdayNightStartHour;
    final fridaySaturdayNightStartMinute = config.fridaySaturdayNightStartMinute;
    _fridaySaturdayNightStartTime =
        fridaySaturdayNightStartHour != null && fridaySaturdayNightStartMinute != null
        ? TimeOfDay(
            hour: fridaySaturdayNightStartHour,
            minute: fridaySaturdayNightStartMinute,
          )
        : null;
    _lastFridaySaturdayNightStartTime = _fridaySaturdayNightStartTime;
    _useNativeScreenOff = config.useNativeScreenOff;
    _screenBrightness = config.screenBrightness;
    _brightnessSlider = _screenBrightness ?? 1.0;
    if (_screenBrightness == null) _loadSystemBrightness();
    
    // Screen orientation
    _screenOrientation = config.screenOrientation;
    
    // Check Device Admin status
    _checkDeviceAdmin();
    
    final nextcloudConfig = WebDavSourceConfig.fromMap(
      config.getSourceConfig('nextcloud_link'),
    );
    _nextcloudUrlController = TextEditingController(
      text: nextcloudConfig.url,
    );
    _webdavAuthMode = nextcloudConfig.authMode;
    _webdavUserController = TextEditingController(text: nextcloudConfig.username);
    _webdavPasswordController = TextEditingController(
      text: nextcloudConfig.password,
    );
    _webdavAllowInvalidCertificate = nextcloudConfig.allowInvalidCertificate;
    _nextcloudFolderSyncMode = nextcloudConfig.folderSyncMode;
    _selectedNextcloudFolders = {...nextcloudConfig.normalizedSelectedFolders};
    // Restore the cached folder tree so the picker renders offline (no connection).
    // Fall back to the already-selected folders for configs saved before the
    // cache existed, so previously subscribed folders still show up offline.
    final cachedFileCounts = <String, int>{
      for (final folder in nextcloudConfig.cachedFolders)
        WebDavSourceConfig.normalizeFolderPath(folder.path): folder.fileCount,
    };
    final knownFolderPaths = <String>{
      ...cachedFileCounts.keys,
      ..._selectedNextcloudFolders,
    };
    _availableNextcloudFolders = (knownFolderPaths.toList()..sort())
        .map(
          (path) => WebDavFolder.fromPath(
            path,
            fileCount: cachedFileCounts[path] ?? 0,
          ),
        )
        .toList(growable: false);
    
    // Store original values for comparison on save
    _originalSyncType = _syncType;
    _originalWebDavSourceConfig = nextcloudConfig;
    
    // Load saved album selection for device_photos mode
    final devicePhotosConfig = config.getSourceConfig('device_photos');
    _selectedAlbumId = devicePhotosConfig['albumId'] as String?;
    
    // If device_photos is active, auto-load albums (permission already granted)
    if (_syncType == 'device_photos') {
      // Use post-frame callback to avoid calling setState during build
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadDeviceAlbums();
      });
    }

    if (_syncType == 'nextcloud_link' &&
        nextcloudConfig.url.isNotEmpty &&
        _nextcloudFolderSyncMode == WebDavFolderSyncMode.selectedFolders) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _refreshLocalFolderImageCounts();
        _loadAvailableNextcloudFolders();
      });
    }
    
    // Load default folder path async
    _loadDefaultFolderPath();
    _loadAppVersion();
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoSaveReady = true);
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    if (_autoSaveReady) {
      _autoSaveTimer?.cancel();
      _autoSaveTimer = Timer(const Duration(milliseconds: 500), _autoSave);
    }
  }

  /// Saves the display settings (everything but the photo source and sync,
  /// which are saved on leaving Settings, so a half-typed address never
  /// starts a sync).
  Future<void> _autoSave() async {
    _autoSaveTimer?.cancel();
    if (!mounted) return;
    final config = context.read<ConfigProvider>();
    _applyDisplaySettings(config);
    await AutostartService.setEnabled(_autostartOnBoot);
    await KeepAliveService.setEnabled(_keepAliveEnabled);
    await config.save();
  }
  
  Future<void> _loadDefaultFolderPath() async {
    // Get the actual default directory (not custom path)
    // We need to compute it the same way StorageProvider does
    Directory? baseDir;
    String subDirName = 'photos'; // Default for Android/Sandbox

    if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      // On Desktop, use a distinct folder name in Documents
      baseDir = await getApplicationDocumentsDirectory();
      subDirName = 'OpenPhotoFrame';
    } else if (Platform.isAndroid) {
      baseDir = await getExternalStorageDirectory();
    }
    
    baseDir ??= await getApplicationDocumentsDirectory();

    final dir = Directory('${baseDir.path}/$subDirName');
    
    if (mounted) {
      setState(() {
        _defaultFolderPath = dir.path;
      });
    }
  }

  Future<void> _loadAppVersion() async {
    final packageInfo = await PackageInfo.fromPlatform();
    final version = packageInfo.version.trim();

    if (mounted) {
      setState(() {
        _appVersion = version;
      });
    }
  }
  
  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _nextcloudUrlController.dispose();
    _webdavUserController.dispose();
    _webdavPasswordController.dispose();
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-check Device Admin status when app resumes (e.g., after granting permission)
    if (state == AppLifecycleState.resumed) {
      _checkDeviceAdmin();
    }
    // Leaving the app (another app, Home, an update): save now.
    if (state == AppLifecycleState.paused && _autoSaveTimer != null) {
      _autoSave();
    }
  }
  
  Future<void> _saveSettings() async {
    final config = context.read<ConfigProvider>();
    
    // Detect if sync configuration changed
    final newNextcloudUrl = _nextcloudUrlController.text.trim();
    final newWebDavSourceConfig = _buildWebDavSourceConfig(
      url: newNextcloudUrl,
    );
    final nextcloudConfigChanged =
      !_nextcloudConfigsEqual(newWebDavSourceConfig, _originalWebDavSourceConfig);
    final syncConfigChanged =
      _syncType != _originalSyncType ||
      (_syncType == 'nextcloud_link' && nextcloudConfigChanged);
    final newSyncSourceConfigured = syncConfigChanged && 
        _syncType == 'nextcloud_link' && 
        newNextcloudUrl.isNotEmpty;
    
    _autoSaveTimer?.cancel();
    _applyDisplaySettings(config);
    // app_folder and local_folder both use empty activeSourceType (no sync)
    final isLocalMode = _syncType == 'local_folder' || _syncType == 'app_folder';
    config.activeSourceType = isLocalMode ? '' : _syncType;
    
    // Set custom photo path for local folder mode (Desktop only)
    if (_syncType == 'local_folder') {
      config.customPhotoPath = _localFolderPath.isNotEmpty ? _localFolderPath : null;
    } else {
      config.customPhotoPath = null;
    }
    config.syncIntervalMinutes = _syncIntervalMinutes;
    config.deleteOrphanedFiles = _deleteOrphanedFiles;
    
    // Sync autostart setting to SharedPreferences for BootReceiver
    await AutostartService.setEnabled(_autostartOnBoot);
    
    // Sync keep alive setting to SharedPreferences for WakeReceiver
    await KeepAliveService.setEnabled(_keepAliveEnabled);
    
    if (_syncType == 'nextcloud_link') {
      config.setSourceConfig('nextcloud_link', newWebDavSourceConfig.toMap());
    }
    
    await config.save();
    _originalSyncType = _syncType;
    _originalWebDavSourceConfig = newWebDavSourceConfig;
    
    // If a new sync source was configured, trigger an immediate sync
    // This runs in the background (fire-and-forget) so the user can continue
    if (newSyncSourceConfigured) {
      final photoService = context.read<PhotoService>();
      // Don't await - let it run in the background
      photoService.triggerSync();
    }
  }

  /// Copies every setting except the photo source and sync into the config.
  void _applyDisplaySettings(ConfigProvider config) {
    config.slideDurationSeconds = _slideDurationSeconds;
    config.transitionDurationMs = (_transitionDurationSeconds * 1000).round();
    config.blurBorders = _blurBorders;
    config.photoFit = _photoFit;
    config.photoOrder = _photoOrder;
    config.photoOrderReverse = _photoOrderReverse;
    config.autostartOnBoot = _autostartOnBoot;
    config.keepAliveEnabled = _keepAliveEnabled;
    config.autoUpdateEnabled = _autoUpdateEnabled;
    config.autoUpdateSilent = _autoUpdateSilent;
    config.showClock = _showClock;
    config.clockSize = _clockSize;
    config.clockPosition = _clockPosition;

    // Photo info settings
    config.showPhotoInfo = _showPhotoInfo;
    config.photoInfoPosition = _photoInfoPosition;
    config.overlayLineOrder = _overlayLineOrder;
    config.captionTextStyle = _captionTextStyle;
    config.dateTextStyle = _dateTextStyle;
    config.geocodingEnabled = _geocodingEnabled;
    config.metadataFont = _metadataFont;
    config.photoDateFormat = _photoDateFormat;
    config.photoDateFallbackToFile = _photoDateFallbackToFile;
    config.showCaption = _showCaption;

    // Display schedule settings
    config.scheduleEnabled = _scheduleEnabled;
    config.dayStartHour = _dayStartTime.hour;
    config.dayStartMinute = _dayStartTime.minute;
    config.nightStartHour = _nightStartTime.hour;
    config.nightStartMinute = _nightStartTime.minute;
    config.fridaySaturdayNightStartHour = _fridaySaturdayNightStartTime?.hour;
    config.fridaySaturdayNightStartMinute = _fridaySaturdayNightStartTime?.minute;
    config.useNativeScreenOff = _useNativeScreenOff;
    config.screenBrightness = _screenBrightness;

    // Screen orientation
    config.screenOrientation = _screenOrientation;
  }

  /// Which settings page is open: null = the main page (quick settings and
  /// the list of sections), else one of the _page* keys below.
  static const _pageSlideshow = 'slideshow';
  static const _pageClock = 'clock';
  static const _pagePhotoInfo = 'photoInfo';
  static const _pagePhotoSource = 'photoSource';
  static const _pageSchedule = 'schedule';
  static const _pageAndroid = 'android';
  static const _pageDrawings = 'drawings'; // fork: drawings between the frames

  Future<void> _goBack() async {
    if (_page != null) {
      setState(() => _page = null);
      return;
    }
    await _saveSettings();
    if (mounted) Navigator.of(context).pop();
  }

  String _pageTitle(String? page) {
    final l10n = AppLocalizations.of(context)!;
    switch (page) {
      case _pageSlideshow:
        return l10n.sectionSlideshow;
      case _pageClock:
        return l10n.sectionClock;
      case _pagePhotoInfo:
        return l10n.sectionPhotoInfo;
      case _pagePhotoSource:
        return l10n.sectionPhotoSource;
      case _pageSchedule:
        return l10n.sectionDisplaySchedule;
      case _pageAndroid:
        return l10n.sectionAndroid;
      case _pageDrawings:
        return 'Drawings';
      default:
        return l10n.settings;
    }
  }

  List<Widget> _pageItems(String page) {
    switch (page) {
      case _pageSlideshow:
        return _slideshowItems();
      case _pageClock:
        return _clockItems();
      case _pagePhotoInfo:
        return _photoInfoItems();
      case _pagePhotoSource:
        return _photoSourceItems();
      case _pageSchedule:
        return _scheduleItems();
      case _pageAndroid:
        return _androidItems();
      case _pageDrawings:
        return _drawingsItems();
      default:
        return const [];
    }
  }

  void _openPage(String page) {
    setState(() => _page = page);
    if (page == _pageAndroid) {
      _loadOtherApps();
      _loadLaunchInfo();
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_pageTitle(page)),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _goBack,
          ),
        ),
        body: page == _pagePhotoInfo
            ? _buildPhotoInfoPage()
            : ListView(
                key: PageStorageKey('settings_${page ?? 'main'}'),
                padding: const EdgeInsets.all(16),
                children: page == null ? _mainItems() : _pageItems(page),
              ),
      ),
    );
  }

  // === MAIN PAGE ===

  List<Widget> _mainItems() {
    final l10n = AppLocalizations.of(context)!;
    return [
      _buildSectionHeader(l10n.quickSettings),
      const SizedBox(height: 12),
      _buildQuickSettings(),
      const SizedBox(height: 24),

      _buildSectionHeader(l10n.allSettings),
      const SizedBox(height: 8),
      _buildSectionLink(
        _pageSlideshow,
        Icons.slideshow,
        '${slideDurationLabel(_slideDurationSeconds)} · ${_layoutShortLabel()}',
      ),
      _buildSectionLink(
        _pageClock,
        Icons.access_time,
        _showClock ? l10n.stateOn : l10n.stateOff,
      ),
      _buildSectionLink(_pagePhotoInfo, Icons.info_outline, _photoInfoModeLabel()),
      _buildSectionLink(
        _pagePhotoSource,
        Icons.photo_library_outlined,
        l10n.sectionPhotoSourceSummary,
      ),
      _buildSectionLink(
        _pageSchedule,
        Icons.nightlight_round,
        _scheduleEnabled
            ? '${_nightStartTime.format(context)} – ${_dayStartTime.format(context)}'
            : l10n.stateOff,
      ),
      if (_drawings?.configured ?? false)
        _buildSectionLink(
          _pageDrawings,
          Icons.brush,
          _drawings!.prefs.on ? 'On · ${_drawings!.online ? 'connected' : 'can’t reach the server'}' : l10n.stateOff,
        ),
      if (Platform.isAndroid)
        _buildSectionLink(_pageAndroid, Icons.android, l10n.sectionAndroidSummary),
      const Divider(),

      // === ABOUT ===
      ListTile(
        leading: const Icon(Icons.info_outline),
        title: Text(AppLocalizations.of(context)!.about),
        subtitle: Text(
          AppLocalizations.of(context)!.aboutSubtitle(
            _appVersion.isEmpty ? '...' : _appVersion,
          ),
        ),
        onTap: () {
          showAboutDialog(
            context: context,
            applicationName: 'Open Photo Frame',
            applicationVersion: _appVersion.isEmpty ? '...' : _appVersion,
            applicationLegalese: '© 2026 Michael Wyraz',
          );
        },
      ),
    ];
  }

  Widget _buildSectionLink(String page, IconData icon, String subtitle) {
    return ListTile(
      leading: Icon(icon),
      title: Text(_pageTitle(page)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _openPage(page),
    );
  }

  // === BRIGHTNESS ===

  /// Starts the slider at the screen's current brightness while it's automatic.
  Future<void> _loadSystemBrightness() async {
    try {
      final value = await context.read<DisplayController>().getCurrentBrightness();
      if (mounted && _screenBrightness == null) {
        super.setState(() => _brightnessSlider = value.clamp(0.05, 1.0));
      }
    } catch (_) {}
  }

  /// Shows a brightness straight away (null = the system's); it's saved by
  /// the usual auto-save.
  void _setScreenBrightness(double? value) {
    setState(() {
      _screenBrightness = value;
      if (value != null) _brightnessSlider = value;
    });
    context.read<DisplayController>().setNormalBrightness(value);
  }

  String _brightnessLabel() {
    final value = _screenBrightness;
    if (value == null) return AppLocalizations.of(context)!.brightnessAuto;
    return '${(value * 100).round()} %';
  }

  /// A slider with an "Auto" switch. [tile] styles it like a quick-settings tile.
  Widget _buildBrightnessControl({bool tile = false}) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final manual = _screenBrightness != null;
    final foreground = tile
        ? (manual ? scheme.onPrimaryContainer : scheme.onSurfaceVariant)
        : null;
    final content = Padding(
      padding: tile
          ? const EdgeInsets.fromLTRB(16, 12, 12, 4)
          : const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                manual ? Icons.brightness_6 : Icons.brightness_auto,
                size: tile ? 28 : 20,
                color: foreground,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.brightness,
                  style: tile
                      ? Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.bold,
                        )
                      : null,
                ),
              ),
              Text(
                _brightnessLabel(),
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: Text(l10n.brightnessAuto),
                selected: !manual,
                onSelected: (auto) =>
                    _setScreenBrightness(auto ? null : _brightnessSlider),
              ),
            ],
          ),
          Row(
            children: [
              Icon(Icons.brightness_low, size: 20, color: foreground),
              Expanded(
                child: Slider(
                  value: _brightnessSlider,
                  min: 0.05,
                  max: 1.0,
                  divisions: 19,
                  label: '${(_brightnessSlider * 100).round()} %',
                  onChanged: (value) => _setScreenBrightness(value),
                ),
              ),
              Icon(Icons.brightness_high, size: 20, color: foreground),
            ],
          ),
          if (!tile)
            Text(
              l10n.brightnessHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
    if (!tile) return content;
    return Material(
      color: manual ? scheme.primaryContainer : scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }

  // === QUICK SETTINGS ===

  static const _layoutCycle = ['fit', 'fill', 'smart'];

  String _layoutShortLabel() {
    final l10n = AppLocalizations.of(context)!;
    switch (_photoFit) {
      case 'fill':
        return l10n.layoutShortFill;
      case 'smart':
        return l10n.layoutShortSmart;
      default:
        return l10n.layoutShortFit;
    }
  }

  String _photoInfoModeLabel() {
    final l10n = AppLocalizations.of(context)!;
    if (_showPhotoInfo && _showCaption) return l10n.photoInfoModeBoth;
    if (_showPhotoInfo) return l10n.photoInfoModeDate;
    if (_showCaption) return l10n.photoInfoModeCaption;
    return l10n.stateOff;
  }

  /// Applies a quick-settings change and saves it straight away.
  Future<void> _quickChange(VoidCallback change) async {
    setState(change);
    await _autoSave();
  }

  void _cycleLayout() {
    final i = _layoutCycle.indexOf(_photoFit);
    _quickChange(() => _photoFit = _layoutCycle[(i + 1) % _layoutCycle.length]);
  }

  /// Off -> date -> caption -> date + caption -> off.
  void _cyclePhotoInfo() {
    _quickChange(() {
      if (!_showPhotoInfo && !_showCaption) {
        _showPhotoInfo = true;
      } else if (_showPhotoInfo && !_showCaption) {
        _showPhotoInfo = false;
        _showCaption = true;
      } else if (!_showPhotoInfo && _showCaption) {
        _showPhotoInfo = true;
      } else {
        _showPhotoInfo = false;
        _showCaption = false;
      }
    });
  }

  Widget _buildQuickSettings() {
    final l10n = AppLocalizations.of(context)!;
    final tiles = [
      _buildQuickTile(
        icon: Icons.aspect_ratio,
        title: l10n.quickLayout,
        value: _layoutShortLabel(),
        active: true,
        onTap: _cycleLayout,
        page: _pageSlideshow,
      ),
      _buildQuickTile(
        icon: Icons.info_outline,
        title: l10n.quickPhotoInfo,
        value: _photoInfoModeLabel(),
        active: _showPhotoInfo || _showCaption,
        onTap: _cyclePhotoInfo,
        page: _pagePhotoInfo,
      ),
      _buildQuickTile(
        icon: Icons.access_time,
        title: l10n.quickClock,
        value: _showClock ? l10n.stateOn : l10n.stateOff,
        active: _showClock,
        onTap: () => _quickChange(() => _showClock = !_showClock),
        page: _pageClock,
      ),
      _buildQuickTile(
        icon: Icons.nightlight_round,
        title: l10n.quickNightOff,
        value: _scheduleEnabled
            ? '${_nightStartTime.format(context)} – ${_dayStartTime.format(context)}'
            : l10n.stateOff,
        active: _scheduleEnabled,
        onTap: () => _quickChange(() => _scheduleEnabled = !_scheduleEnabled),
        page: _pageSchedule,
      ),
      _buildQuickTile(
        icon: Icons.touch_app,
        title: 'Gestures',
        value: 'Swipe · tap · hold',
        active: false,
        onTap: _showGestures,
      ),
    ];
    // Brightness on its own row, then every tile in one row below it.
    return Column(
      children: [
        _buildBrightnessControl(tile: true),
        const SizedBox(height: 12),
        SizedBox(
          height: 124,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: tiles[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickTile({
    required IconData icon,
    required String title,
    required String value,
    required bool active,
    required VoidCallback onTap,
    String? page,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final background = active ? scheme.primaryContainer : scheme.surfaceContainerHighest;
    final foreground = active ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 26, color: foreground),
              const Spacer(),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: foreground),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => page == null ? onTap() : _openPage(page),
                  style: TextButton.styleFrom(
                    foregroundColor: foreground,
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text(AppLocalizations.of(context)!.details),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // === DRAWINGS (fork) ===

  /// The drawing service, if the app has one (it always does, except in some tests).
  DrawingService? get _drawings {
    try {
      return Provider.of<DrawingService>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  /// The gestures the photo screen understands (the Gestures quick-settings tile).
  void _showGestures() {
    final drawing = _drawings?.enabled ?? false;
    final rows = <(IconData, String, String)>[
      (Icons.swipe_left, 'Swipe left', 'Next photo'),
      (Icons.swipe_right, 'Swipe right', 'Previous photo'),
      if (drawing) ...[
        (Icons.touch_app, 'Tap', 'Draw something for ${_drawings!.nameOf('home')}'),
        (Icons.pan_tool_alt, 'Press and hold', 'Settings'),
        (Icons.brush, 'Tap a drawing that has arrived', 'Reactions, Seen, Pause and Later'),
      ] else ...[
        (Icons.touch_app, 'Tap the right or left edge', 'Next or previous photo'),
        (Icons.touch_app, 'Tap the middle, or press and hold', 'Settings'),
      ],
    ];
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gestures'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (icon, what, does) in rows)
            ListTile(leading: Icon(icon, size: 32), title: Text(what), subtitle: Text(does)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))],
      ),
    );
  }

  List<Widget> _drawingsItems() {
    final s = _drawings;
    if (s == null) return const [];
    return [
      ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final p = s.prefs;
          void set(DrawingPrefs n) => s.setPrefs(n);
          return Column(children: [
            SwitchListTile(
              title: const Text('Drawings'),
              subtitle: Text('Tap a photo to draw for ${s.nameOf('home')}, and show drawings that arrive'),
              value: p.on,
              onChanged: (v) => set(p.copyWith(on: v)),
            ),
            SwitchListTile(
              title: const Text('Sound'),
              subtitle: const Text('A chime when a drawing or a reaction arrives (never while the screen is off)'),
              value: p.sound,
              onChanged: p.on ? (v) => set(p.copyWith(sound: v)) : null,
            ),
            ListTile(
              title: const Text('Volume'),
              subtitle: Slider(
                value: p.volume,
                divisions: 10,
                label: '${(p.volume * 100).round()} %',
                onChanged: p.on && p.sound ? (v) => set(p.copyWith(volume: v)) : null,
                onChangeEnd: p.on && p.sound ? (v) => ChimeService.play(v) : null,
              ),
              trailing: IconButton(
                icon: const Icon(Icons.volume_up),
                tooltip: 'Play the chime',
                onPressed: p.on && p.sound ? () => ChimeService.play(p.volume) : null,
              ),
            ),
            ListTile(
              title: const Text('Show an unseen drawing again'),
              subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.everyPhotos == 1 ? 'After every photo' : 'After every ${p.everyPhotos} photos, until it’s seen'),
                Slider(
                  value: p.everyPhotos.toDouble(),
                  min: 1,
                  max: 20,
                  divisions: 19,
                  label: '${p.everyPhotos}',
                  onChanged: p.on ? (v) => set(p.copyWith(everyPhotos: v.round())) : null,
                ),
              ]),
            ),
            ListTile(
              title: const Text('Pause at the end of each loop'),
              subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.holdMs == 0
                    ? 'No pause: it starts again straight away'
                    : 'The finished drawing stays ${_secs(p.holdMs)} before it plays again'),
                Slider(
                  value: p.holdMs.clamp(0, 5000).toDouble(),
                  min: 0,
                  max: 5000,
                  divisions: 10,
                  label: _secs(p.holdMs),
                  onChanged: p.on ? (v) => set(p.copyWith(holdMs: v.round())) : null,
                ),
              ]),
            ),
            const ListTile(
              dense: true,
              title: Text('Photos in drawings follow Photo layout'),
              subtitle: Text('A drawing on a photo shows it the way the slideshow does (Slideshow › Photo layout), here and when it’s sent from the dashboard.'),
            ),
            ListTile(
              leading: Icon(s.online ? Icons.cloud_done : Icons.cloud_off),
              title: Text(s.online ? 'Connected to the drawing server' : 'Can’t reach the drawing server'),
              subtitle: const Text('Drawings wait on the frame until it can. The server is set up in drawings.json.'),
            ),
          ]);
        },
      ),
    ];
  }

  static String _secs(int ms) {
    final s = ms / 1000;
    final t = s == s.roundToDouble() ? s.toStringAsFixed(0) : s.toStringAsFixed(1);
    return s == 1 ? '1 second' : '$t seconds';
  }

  // === SECTION PAGES ===

  List<Widget> _slideshowItems() {
    return [
      _buildBrightnessControl(),
      const SizedBox(height: 16),

      // Slide Duration
      // The steps are [slideDurationSteps]; a value saved by an older version that isn't one of them is kept
      // (and shown) until the slider is moved.
      _buildSliderSetting(
        icon: Icons.timer,
        title: AppLocalizations.of(context)!.slideDuration,
        value: nearestSlideDurationStep(_slideDurationSeconds).toDouble(),
        min: 0,
        max: (slideDurationSteps.length - 1).toDouble(),
        divisions: slideDurationSteps.length - 1,
        unit: '',
        formatValue: (_) => slideDurationLabel(_slideDurationSeconds),
        onChanged: (value) {
          final seconds = slideDurationSteps[value.round()];
          if (seconds != _slideDurationSeconds) setState(() => _slideDurationSeconds = seconds);
        },
      ),

      const SizedBox(height: 16),

      // Transition Duration (0.5 - 5 seconds, 0.5s steps)
      _buildSliderSetting(
        icon: Icons.blur_on,
        title: AppLocalizations.of(context)!.transitionDuration,
        value: _transitionDurationSeconds,
        min: 0.5,
        max: 5.0,
        divisions: 9,  // 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 4.5, 5.0
        unit: AppLocalizations.of(context)!.unitSeconds,
        formatValue: (v) => v.toStringAsFixed(1),
        onChanged: (value) {
          setState(() => _transitionDurationSeconds = value);
        },
      ),

      const SizedBox(height: 16),

      _buildPhotoLayoutSelector(),

      const SizedBox(height: 8),

      ..._buildPhotoOrderSettings(),

      const SizedBox(height: 8),

      SwitchListTile(
        title: Text(AppLocalizations.of(context)!.blurBorders),
        subtitle: Text(AppLocalizations.of(context)!.blurBordersSubtitle),
        secondary: const Icon(Icons.blur_linear),
        value: _blurBorders,
        onChanged: (value) {
          setState(() => _blurBorders = value);
        },
      ),

      const SizedBox(height: 16),

      // Screen Orientation
      _buildScreenOrientationSelector(),
    ];
  }

  List<Widget> _clockItems() {
    return [
      SwitchListTile(
        title: Text(AppLocalizations.of(context)!.showClock),
        subtitle: Text(AppLocalizations.of(context)!.showClockSubtitle),
        secondary: const Icon(Icons.access_time),
        value: _showClock,
        onChanged: (value) {
          setState(() => _showClock = value);
        },
      ),

      if (_showClock) ...[
        const SizedBox(height: 8),
        _buildClockSizeSelector(),
        const SizedBox(height: 8),
        _buildClockPositionSelector(),
      ],
    ];
  }

  List<Widget> _photoInfoItems() {
    return [
      SwitchListTile(
        title: Text(AppLocalizations.of(context)!.showPhotoInfo),
        subtitle: Text(AppLocalizations.of(context)!.showPhotoInfoSubtitle),
        secondary: const Icon(Icons.info_outline),
        value: _showPhotoInfo,
        onChanged: (value) {
          setState(() => _showPhotoInfo = value);
        },
      ),

      if (_showPhotoInfo) ...[
        const SizedBox(height: 8),
        _buildDateFormatSelector(),
        SwitchListTile(
          title: Text(AppLocalizations.of(context)!.dateFallbackToFile),
          subtitle: Text(AppLocalizations.of(context)!.dateFallbackToFileSubtitle),
          secondary: const Icon(Icons.insert_drive_file_outlined),
          value: _photoDateFallbackToFile,
          onChanged: (value) {
            setState(() => _photoDateFallbackToFile = value);
          },
        ),
      ],

      SwitchListTile(
        title: Text(AppLocalizations.of(context)!.showCaption),
        subtitle: Text(AppLocalizations.of(context)!.showCaptionSubtitle),
        secondary: const Icon(Icons.short_text),
        value: _showCaption,
        onChanged: (value) {
          setState(() => _showCaption = value);
        },
      ),

      if (_showPhotoInfo || _showCaption) ...[
        const SizedBox(height: 8),
        _buildPhotoInfoPositionSelector(),
        const SizedBox(height: 16),
        _buildOverlayFontSelector(),
        const SizedBox(height: 8),
        if (_showCaption)
          _buildTextStyleEditor(
            AppLocalizations.of(context)!.captionText,
            _captionTextStyle,
            (style) => setState(() => _captionTextStyle = style),
          ),
        if (_showPhotoInfo)
          _buildTextStyleEditor(
            AppLocalizations.of(context)!.dateText,
            _dateTextStyle,
            (style) => setState(() => _dateTextStyle = style),
          ),
        _buildLineOrderEditor(),
      ],

      if (_showPhotoInfo) ...[
        const SizedBox(height: 16),
        SwitchListTile(
          title: Text(AppLocalizations.of(context)!.resolveLocationNames),
          subtitle: Text(AppLocalizations.of(context)!.resolveLocationNamesSubtitle),
          secondary: const Icon(Icons.location_on),
          value: _geocodingEnabled,
          onChanged: (value) {
            setState(() => _geocodingEnabled = value);
          },
        ),
        if (_geocodingEnabled)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              AppLocalizations.of(context)!.nominatimHint,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
      ],
    ];
  }

  List<Widget> _photoSourceItems() {
    return [
      // Sync Type Selection (includes inline folder selector for local_folder)
      _buildSyncTypeSelector(),

      // Nextcloud URL (only visible if nextcloud selected)
      if (_syncType == 'nextcloud_link') ...[
        const SizedBox(height: 16),
        _buildNextcloudSettings(),
      ],

      // Sync options (only visible if sync enabled - i.e. Nextcloud)
      if (_syncType == 'nextcloud_link') ...[
        const SizedBox(height: 16),

        // Sync Interval Slider
        _buildSyncIntervalSlider(),

        const SizedBox(height: 8),

        // Delete orphaned files checkbox
            SwitchListTile(
          title: Text(AppLocalizations.of(context)!.deleteOrphanedFiles),
          subtitle: Text(AppLocalizations.of(context)!.deleteOrphanedFilesSubtitle),
              secondary: const Icon(Icons.delete_sweep),
          value: _deleteOrphanedFiles,
          onChanged: (value) {
                setState(() => _deleteOrphanedFiles = value);
          },
        ),

        const SizedBox(height: 16),
        _buildSyncNowButton(),

        const SizedBox(height: 8),
        _buildLastSyncInfo(),
      ],
    ];
  }

  List<Widget> _scheduleItems() {
    return [
      SwitchListTile(
        title: Text(AppLocalizations.of(context)!.dayNightSchedule),
        subtitle: Text(AppLocalizations.of(context)!.dayNightScheduleSubtitle),
        secondary: const Icon(Icons.nightlight_round),
        value: _scheduleEnabled,
        onChanged: (value) {
          setState(() => _scheduleEnabled = value);
        },
      ),

      if (_scheduleEnabled) ..._buildScheduleSettings(),
    ];
  }

  List<Widget> _androidItems() {
    return [
      if (Platform.isAndroid && _deviceAdminEnabled) ..._buildDeviceAdminWarning(),
      if (Platform.isAndroid) ...[
        _buildSectionHeader(AppLocalizations.of(context)!.sectionWifi),
        const SizedBox(height: 8),
        WifiStatusTile(
          onOpenWifiSettings: () => _openOtherApp(AppLauncherService.wifiSettings),
        ),
        const SizedBox(height: 16),
      ],
      // When Android itself starts the app (it's the Home app), the switch
      // shows that, greyed out; the app's own setting is kept underneath.
      _launchInfo?.systemStartsOnBoot == true
          ? _buildSystemSetSwitch(
              icon: Icons.power_settings_new,
              title: AppLocalizations.of(context)!.startOnBoot,
              explanation: AppLocalizations.of(context)!.startOnBootBySystem,
            )
          : SwitchListTile(
              title: Text(AppLocalizations.of(context)!.startOnBoot),
              subtitle: Text(AppLocalizations.of(context)!.startOnBootSubtitle),
              secondary: const Icon(Icons.power_settings_new),
              value: _autostartOnBoot,
              onChanged: (value) {
                setState(() => _autostartOnBoot = value);
              },
            ),

      const SizedBox(height: 8),

      if (_launchInfo?.systemKeepsRunning == true)
        _buildSystemSetSwitch(
          icon: Icons.memory,
          title: AppLocalizations.of(context)!.keepAppRunning,
          explanation: AppLocalizations.of(context)!.keepAppRunningBySystem,
        )
      else
      SwitchListTile(
        title: Text(AppLocalizations.of(context)!.keepAppRunning),
        subtitle: Text(AppLocalizations.of(context)!.keepAppRunningSubtitle),
        secondary: const Icon(Icons.memory),
        value: _keepAliveEnabled,
        onChanged: (value) async {
          if (value) {
            // Show explanation dialog before enabling
            final confirmed = await _showKeepAliveExplanation();
            if (!confirmed) return;

            // Check if notification permission is needed
            if (await KeepAliveService.shouldRequestNotificationPermission()) {
              final permissionGranted = await _requestNotificationPermission();
              if (!permissionGranted) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppLocalizations.of(context)!.notificationPermissionRequired),
                      duration: Duration(seconds: 4),
                    ),
                  );
                }
                return;
              }
            }
          }
          setState(() => _keepAliveEnabled = value);
        },
      ),

      const SizedBox(height: 8),
      _buildAutoUpdateSection(),

      const SizedBox(height: 24),
      _buildDeviceSection(),

      const SizedBox(height: 24),
      _buildOtherAppsSection(),
    ];
  }

  // === START-UP AND DEVICE (Android page; fork) ===

  Future<void> _loadLaunchInfo() async {
    final info = await DeviceControlService.launchInfo();
    if (mounted) setState(() => _launchInfo = info);
  }

  /// A switch that Android has already turned on: shown on and greyed out,
  /// with why, instead of the app's own (unneeded) setting.
  Widget _buildSystemSetSwitch({
    required IconData icon,
    required String title,
    required String explanation,
  }) {
    final theme = Theme.of(context);
    return SwitchListTile(
      title: Row(
        children: [
          Flexible(child: Text(title)),
          const SizedBox(width: 8),
          Chip(
            avatar: Icon(Icons.android, size: 16, color: theme.colorScheme.primary),
            label: Text(AppLocalizations.of(context)!.setByAndroid),
            labelStyle: theme.textTheme.labelSmall,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
      subtitle: Text(explanation),
      secondary: Icon(icon),
      value: true,
      onChanged: null,
    );
  }

  Widget _buildDeviceSection() {
    final l10n = AppLocalizations.of(context)!;
    final canReboot = _launchInfo?.canReboot ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(l10n.sectionDevice),
        const SizedBox(height: 8),
        ListTile(
          leading: const Icon(Icons.restart_alt),
          title: Text(l10n.restartApp),
          subtitle: Text(l10n.restartAppSubtitle),
          onTap: _restartApp,
        ),
        ListTile(
          leading: const Icon(Icons.power_settings_new),
          title: Text(l10n.rebootDevice),
          subtitle: Text(
            _launchInfo != null && !canReboot ? l10n.rebootDeviceUnavailable : l10n.rebootDeviceSubtitle,
          ),
          enabled: _launchInfo == null || canReboot,
          onTap: _rebootDevice,
        ),
      ],
    );
  }

  Future<bool> _confirmDeviceAction(String question, String action) async {
    final l10n = AppLocalizations.of(context)!;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return go == true && mounted;
  }

  Future<void> _restartApp() async {
    final l10n = AppLocalizations.of(context)!;
    if (!await _confirmDeviceAction(l10n.restartAppConfirm, l10n.restartAction)) return;
    // Keep what was changed here first.
    await _saveSettings();
    await DeviceControlService.restartApp();
  }

  Future<void> _rebootDevice() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    if (!await _confirmDeviceAction(l10n.rebootDeviceConfirm, l10n.rebootAction)) return;
    await _saveSettings();
    final ok = await DeviceControlService.reboot();
    if (!ok) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.rebootFailed)));
    }
  }

  // === PHOTO ORDER (Slideshow page; fork) ===

  List<Widget> _buildPhotoOrderSettings() {
    final l10n = AppLocalizations.of(context)!;
    final labels = {
      PhotoOrder.smartShuffle: l10n.photoOrderSmartShuffle,
      PhotoOrder.shuffle: l10n.photoOrderShuffle,
      PhotoOrder.date: l10n.photoOrderDate,
      PhotoOrder.name: l10n.photoOrderName,
      PhotoOrder.added: l10n.photoOrderAdded,
      PhotoOrder.location: l10n.photoOrderLocation,
    };
    final hints = {
      PhotoOrder.smartShuffle: l10n.photoOrderSmartShuffleHint,
      PhotoOrder.shuffle: l10n.photoOrderShuffleHint,
      PhotoOrder.date: l10n.photoOrderDateHint,
      PhotoOrder.name: l10n.photoOrderNameHint,
      PhotoOrder.added: l10n.photoOrderAddedHint,
      PhotoOrder.location: l10n.photoOrderLocationHint,
    };
    final directions = switch (_photoOrder) {
      PhotoOrder.name => (l10n.orderAToZ, l10n.orderZToA),
      PhotoOrder.location => (l10n.orderNearestFirst, l10n.orderFurthestFirst),
      _ => (l10n.orderOldestFirst, l10n.orderNewestFirst),
    };
    return [
      ListTile(
        leading: const Icon(Icons.sort),
        title: Text(l10n.photoOrder),
        subtitle: Text(hints[_photoOrder] ?? ''),
        trailing: DropdownButton<String>(
          value: labels.containsKey(_photoOrder) ? _photoOrder : PhotoOrder.defaultOrder,
          underline: const SizedBox(),
          items: labels.entries
              .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
              .toList(),
          onChanged: (value) {
            if (value == null) return;
            setState(() {
              _photoOrder = value;
              _photoOrderReverse = false;
            });
            if (value == PhotoOrder.location) {
              context.read<FrameLocationService>().ensureFresh();
            }
          },
        ),
      ),
      if (PhotoOrder.hasDirection(_photoOrder))
        Padding(
          padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text(directions.$1)),
                ButtonSegment(value: true, label: Text(directions.$2)),
              ],
              selected: {_photoOrderReverse},
              showSelectedIcon: false,
              onSelectionChanged: (selection) {
                setState(() => _photoOrderReverse = selection.first);
              },
            ),
          ),
        ),
      if (_photoOrder == PhotoOrder.location) _buildFrameLocationInfo(),
    ];
  }

  Widget _buildFrameLocationInfo() {
    final l10n = AppLocalizations.of(context)!;
    final location = context.watch<FrameLocationService>();
    final coords = location.location;
    final String status;
    if (coords != null) {
      status = location.place ??
          '${coords.latitude.toStringAsFixed(2)}, ${coords.longitude.toStringAsFixed(2)}';
    } else if (location.busy || !location.attempted) {
      status = l10n.frameLocationFinding;
    } else {
      status = l10n.frameLocationUnknown;
    }
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(72, 0, 16, 0),
      dense: true,
      title: Text(l10n.frameLocation),
      subtitle: Text(status),
      trailing: coords == null && !location.busy && location.attempted
          ? TextButton(
              onPressed: () => location.refresh(force: true),
              child: Text(l10n.frameLocationRetry),
            )
          : null,
    );
  }

  // === OTHER APPS (Android page) ===

  Future<void> _loadOtherApps() async {
    final targets = [
      AppLauncherService.tailscale,
      AppLauncherService.syncthingFork,
      AppLauncherService.syncthing,
      AppLauncherService.androidSettings,
    ];
    final found = <String, bool>{};
    for (final t in targets) {
      found[t] = await AppLauncherService.isAvailable(t);
    }
    if (mounted) setState(() => _otherApps = found);
  }

  Future<void> _openOtherApp(String target) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded),
        title: Text(l10n.leaveAppTitle),
        content: Text(l10n.otherAppsWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.openApp),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    // Keep what was changed here before leaving the app.
    await _saveSettings();
    final ok = await AppLauncherService.open(target);
    if (!ok) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.openAppFailed)));
    }
  }

  Widget _buildOtherAppsSection() {
    final l10n = AppLocalizations.of(context)!;
    final syncthing = _otherApps[AppLauncherService.syncthingFork] == true
        ? AppLauncherService.syncthingFork
        : (_otherApps[AppLauncherService.syncthing] == true
            ? AppLauncherService.syncthing
            : null);
    final buttons = <Widget>[
      if (_otherApps[AppLauncherService.tailscale] == true)
        OutlinedButton.icon(
          onPressed: () => _openOtherApp(AppLauncherService.tailscale),
          icon: const Icon(Icons.vpn_lock),
          label: Text(l10n.openTailscale),
        ),
      if (syncthing != null)
        OutlinedButton.icon(
          onPressed: () => _openOtherApp(syncthing),
          icon: const Icon(Icons.sync),
          label: Text(l10n.openSyncthing),
        ),
      if (_otherApps[AppLauncherService.androidSettings] == true)
        OutlinedButton.icon(
          onPressed: () => _openOtherApp(AppLauncherService.androidSettings),
          icon: const Icon(Icons.settings),
          label: Text(l10n.openAndroidSettings),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(l10n.otherApps),
        const SizedBox(height: 8),
        Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.otherAppsWarning,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 8, children: buttons),
      ],
    );
  }

  Widget _buildOverlayFontSelector() {
    final l10n = AppLocalizations.of(context)!;
    final labels = {
      'default': l10n.fontDefault,
      'script': l10n.fontScript,
      'serif': l10n.fontSerif,
      'handwritten': l10n.fontHandwritten,
      'rounded': l10n.fontRounded,
      'geometric': l10n.fontGeometric,
      'modern': l10n.fontModern,
    };
    TextStyle styleFor(String key) {
      final font = OverlayFont.byKey(key);
      return TextStyle(
        fontFamily: font.family,
        fontVariations: font.variations,
        fontSize: 16 * font.scale,
      );
    }
    final current = labels.containsKey(_metadataFont) ? _metadataFont : 'default';
    return ListTile(
      leading: const Icon(Icons.font_download),
      title: Text(l10n.overlayFont),
      subtitle: Text(labels[current]!, style: styleFor(current)),
      trailing: DropdownButton<String>(
        value: current,
        underline: const SizedBox(),
        items: labels.entries
            .map((e) => DropdownMenuItem(
                  value: e.key,
                  child: Text(e.value, style: styleFor(e.key)),
                ))
            .toList(),
        onChanged: (value) {
          if (value != null) setState(() => _metadataFont = value);
        },
      ),
    );
  }

  Widget _buildAutoUpdateSection() {
    final l10n = AppLocalizations.of(context)!;
    final hintColor = Theme.of(context).colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          title: Text(l10n.autoUpdateTitle),
          subtitle: Text(l10n.autoUpdateSubtitle),
          secondary: const Icon(Icons.system_update),
          value: _autoUpdateEnabled,
          onChanged: (value) {
            setState(() {
              _autoUpdateEnabled = value;
              if (!value) _autoUpdateSilent = false;
            });
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            l10n.autoUpdateFdroidNote,
            style: TextStyle(fontSize: 12, color: hintColor),
          ),
        ),
        if (_autoUpdateEnabled) ...[
          if (_isDeviceOwner)
            CheckboxListTile(
              title: Text(l10n.autoUpdateSilentTitle),
              subtitle: Text(l10n.autoUpdateSilentSubtitle),
              value: _autoUpdateSilent,
              onChanged: (value) =>
                  setState(() => _autoUpdateSilent = value ?? false),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                l10n.autoUpdatePromptNote,
                style: TextStyle(fontSize: 12, color: hintColor),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton.icon(
              onPressed: _checkForUpdateNow,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(l10n.autoUpdateCheckNow),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _checkForUpdateNow() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context)!;
    final service = context.read<UpdateService>();
    // Persist the toggles so the service sees the current configuration.
    await _saveSettings();
    void show(String text, {Duration duration = const Duration(seconds: 4)}) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(text), duration: duration));
    }

    // Stays until there's an answer (the service gives up by itself).
    show(l10n.autoUpdateChecking, duration: const Duration(minutes: 5));
    final status = await service.checkForUpdate(manual: true);
    if (!messenger.mounted) return;
    switch (status) {
      case UpdateCheckStatus.upToDate:
        show(l10n.autoUpdateUpToDate);
      case UpdateCheckStatus.notReady:
        show(l10n.autoUpdateNotReady);
      case UpdateCheckStatus.failed:
        show(l10n.autoUpdateCheckFailed);
      case UpdateCheckStatus.installFailed:
        show(l10n.autoUpdateInstallFailed);
      case UpdateCheckStatus.busy:
        show(l10n.autoUpdateBusy);
      case UpdateCheckStatus.available: // the prompt, or the install, says so
      case UpdateCheckStatus.skipped:
        messenger.clearSnackBars();
    }
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.bold,
      ),
    );
  }
  
  Widget _buildSliderSetting({
    required IconData icon,
    required String title,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String unit,
    required ValueChanged<double> onChanged,
    String Function(double)? formatValue,
  }) {
    final displayValue = formatValue != null ? formatValue(value) : '${value.round()}';
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(title)),
            Text(
              '$displayValue $unit',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
  
  Widget _buildSyncTypeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // On Android: "App Folder", on Desktop: "Local Folder"
        if (Platform.isAndroid) ...[
          RadioListTile<String>(
            title: Text(AppLocalizations.of(context)!.appFolder),
            subtitle: Text(AppLocalizations.of(context)!.appFolderSubtitle),
            value: 'app_folder',
            groupValue: _syncType,
            onChanged: (value) {
              setState(() => _syncType = value!);
            },
          ),
          if (_syncType == 'app_folder')
            _buildAppFolderInfo(),
          RadioListTile<String>(
            title: Text(AppLocalizations.of(context)!.devicePhotos),
            subtitle: Text(AppLocalizations.of(context)!.devicePhotosSubtitle),
            value: 'device_photos',
            groupValue: _syncType,
            onChanged: (value) {
              setState(() => _syncType = value!);
              // Auto-load albums when switching to device_photos
              if (_availableAlbums.isEmpty) {
                _loadDeviceAlbums();
              }
            },
          ),
          if (_syncType == 'device_photos')
            _buildDevicePhotosSelector(),
        ] else ...[
          RadioListTile<String>(
            title: Text(AppLocalizations.of(context)!.localFolder),
            subtitle: Text(AppLocalizations.of(context)!.localFolderSubtitle),
            value: 'local_folder',
            groupValue: _syncType,
            onChanged: (value) {
              setState(() => _syncType = value!);
            },
          ),
          if (_syncType == 'local_folder')
            _buildLocalFolderSelector(),
        ],
        RadioListTile<String>(
          title: Text(AppLocalizations.of(context)!.nextcloud),
          subtitle: Text(AppLocalizations.of(context)!.nextcloudSubtitle),
          value: 'nextcloud_link',
          groupValue: _syncType,
          onChanged: (value) {
            setState(() => _syncType = value!);
          },
        ),
      ],
    );
  }
  
  /// Android only: Show app folder path with warning
  Widget _buildAppFolderInfo() {
    return Padding(
      padding: const EdgeInsets.only(left: 56, right: 16, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _getDefaultFolderPath(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 16,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppLocalizations.of(context)!.appFolderWarning,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  /// Android only: Device photos album selector using MediaStore
  Widget _buildDevicePhotosSelector() {
    return Padding(
      padding: const EdgeInsets.only(left: 56, right: 16, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isLoadingAlbums)
            Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 8),
                Text(AppLocalizations.of(context)!.loadingAlbums),
              ],
            )
          else if (_availableAlbums.isEmpty)
            Row(
              children: [
                Expanded(
                  child: Text(
                    AppLocalizations.of(context)!.tapToLoadAlbums,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _loadDeviceAlbums,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(AppLocalizations.of(context)!.load),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _selectedAlbumId,
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(context)!.photoAlbum,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: [
                      DropdownMenuItem<String>(
                        value: null,
                        child: Text(AppLocalizations.of(context)!.allPhotos),
                      ),
                      ..._availableAlbums.map((album) => DropdownMenuItem<String>(
                        value: album.id,
                        child: Text(album.name),
                      )),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedAlbumId = value);
                      _onAlbumSelected(value);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _loadDeviceAlbums,
                  icon: const Icon(Icons.refresh, size: 20),
                  tooltip: AppLocalizations.of(context)!.refreshAlbums,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
        ],
      ),
    );
  }
  
  Future<void> _loadDeviceAlbums() async {
    setState(() => _isLoadingAlbums = true);
    
    try {
      final permission = await PhotoManager.requestPermissionExtend(
        requestOption: _devicePhotoPermissionRequest,
      );
      if (!permission.hasAccess) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context)!.photoPermissionDenied)),
          );
        }
        return;
      }
      
      final albums = await PhotoManager.getAssetPathList(type: RequestType.image);
      
      // Load current selection from config
      final photoRepo = context.read<PhotoRepository>();
      String? currentAlbumId;
      if (photoRepo is HybridPhotoRepository) {
        final config = context.read<ConfigProvider>();
        final sourceConfig = config.getSourceConfig('device_photos');
        currentAlbumId = sourceConfig['albumId'] as String?;
      }
      
      if (mounted) {
        setState(() {
          _availableAlbums = albums;
          _selectedAlbumId = currentAlbumId;
          _isLoadingAlbums = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingAlbums = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.errorLoadingAlbums(e.toString()))),
        );
      }
    }
  }
  
  void _onAlbumSelected(String? albumId) {
    final photoRepo = context.read<PhotoRepository>();
    if (photoRepo is HybridPhotoRepository) {
      photoRepo.setSelectedAlbum(albumId);
    }
  }
  
  /// Desktop only: Local folder with Change button
  Widget _buildLocalFolderSelector() {
    // Show the actual path (either custom or default)
    final displayPath = _localFolderPath.isNotEmpty 
        ? _localFolderPath 
        : _getDefaultFolderPath();
    
    return Padding(
      padding: const EdgeInsets.only(left: 56, right: 16, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              displayPath,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: _pickFolder,
            icon: const Icon(Icons.folder_open, size: 18),
            label: Text(AppLocalizations.of(context)!.change),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          if (_localFolderPath.isNotEmpty) ...[
            const SizedBox(width: 4),
            TextButton(
              onPressed: () {
                setState(() => _localFolderPath = '');
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(AppLocalizations.of(context)!.reset),
            ),
          ],
        ],
      ),
    );
  }
  
  String _getDefaultFolderPath() {
    return _defaultFolderPath.isNotEmpty ? _defaultFolderPath : AppLocalizations.of(context)!.loading;
  }
  
  Future<void> _pickFolder() async {
    try {
      String? selectedDirectory = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Select Photo Folder',
      );
      
      if (selectedDirectory != null) {
        setState(() {
          _localFolderPath = selectedDirectory;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.failedToPickFolder(e.toString()))),
        );
      }
    }
  }
  
  Widget _buildNextcloudSettings() {
    final localizations = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<WebDavAuthMode>(
            segments: [
              ButtonSegment(
                value: WebDavAuthMode.publicShare,
                label: Text(localizations.webdavAuthPublicShare),
              ),
              ButtonSegment(
                value: WebDavAuthMode.userPassword,
                label: Text(localizations.webdavAuthLogin),
              ),
            ],
            selected: {_webdavAuthMode},
            onSelectionChanged: (selection) {
              setState(() {
                _webdavAuthMode = selection.first;
                _connectionTestResult = null;
                _connectionTestSuccess = null;
                _availableNextcloudFolders = [];
                _nextcloudFolderLoadError = null;
              });
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nextcloudUrlController,
            decoration: InputDecoration(
              labelText: _webdavAuthMode == WebDavAuthMode.userPassword
                  ? localizations.webdavUrlLabel
                  : localizations.nextcloudPublicShareUrl,
              hintText: _webdavAuthMode == WebDavAuthMode.userPassword
                  ? localizations.webdavUrlHint
                  : localizations.nextcloudUrlHint,
              prefixIcon: const Icon(Icons.link),
              border: const OutlineInputBorder(),
            ),
            keyboardType: TextInputType.url,
            onChanged: (_) {
              setState(() {
                _connectionTestResult = null;
                _connectionTestSuccess = null;
                _availableNextcloudFolders = [];
                _nextcloudFolderLoadError = null;
              });
            },
          ),
          if (_webdavAuthMode == WebDavAuthMode.userPassword) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _webdavUserController,
              decoration: InputDecoration(
                labelText: localizations.webdavUsername,
                prefixIcon: const Icon(Icons.person),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                setState(() {
                  _connectionTestResult = null;
                  _connectionTestSuccess = null;
                });
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _webdavPasswordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: localizations.webdavPassword,
                prefixIcon: const Icon(Icons.lock),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                setState(() {
                  _connectionTestResult = null;
                  _connectionTestSuccess = null;
                });
              },
            ),
          ],
          const SizedBox(height: 4),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _webdavAllowInvalidCertificate,
            title: Text(localizations.webdavAllowInvalidCertificate),
            subtitle: Text(
              localizations.webdavAllowInvalidCertificateWarning,
              style: const TextStyle(fontSize: 12, color: Colors.orange),
            ),
            onChanged: (value) {
              setState(() {
                _webdavAllowInvalidCertificate = value ?? false;
                _connectionTestResult = null;
                _connectionTestSuccess = null;
              });
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _isTestingConnection ? null : _testConnection,
            icon: _isTestingConnection
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.wifi_find, size: 18),
            label: Text(_isTestingConnection ? AppLocalizations.of(context)!.testing : AppLocalizations.of(context)!.testConnection),
          ),
          if (_connectionTestResult != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  _connectionTestSuccess! ? Icons.check_circle : Icons.error,
                  size: 16,
                  color: _connectionTestSuccess! ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _connectionTestResult!,
                    style: TextStyle(
                      fontSize: 12,
                      color: _connectionTestSuccess! ? Colors.green : Colors.red,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          RadioListTile<WebDavFolderSyncMode>(
            title: Text(localizations.syncAllNextcloudFolders),
            subtitle: Text(localizations.syncAllNextcloudFoldersSubtitle),
            value: WebDavFolderSyncMode.all,
            groupValue: _nextcloudFolderSyncMode,
            onChanged: (value) {
              if (value == null) {
                return;
              }
              setState(() {
                _nextcloudFolderSyncMode = value;
              });
            },
          ),
          RadioListTile<WebDavFolderSyncMode>(
            title: Text(localizations.syncSelectedNextcloudFolders),
            subtitle: Text(localizations.syncSelectedNextcloudFoldersSubtitle),
            value: WebDavFolderSyncMode.selectedFolders,
            groupValue: _nextcloudFolderSyncMode,
            onChanged: (value) {
              if (value == null) {
                return;
              }
              setState(() {
                _nextcloudFolderSyncMode = value;
                if (_selectedNextcloudFolders.isEmpty) {
                  _selectedNextcloudFolders = {''};
                }
              });
            },
          ),
          if (_nextcloudFolderSyncMode == WebDavFolderSyncMode.selectedFolders) ...[
            const SizedBox(height: 8),
            _buildWebDavFolderSelection(),
          ],
        ],
      ),
    );
  }

  Widget _buildWebDavFolderSelection() {
    final localizations = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: _isLoadingNextcloudFolders ? null : _loadAvailableNextcloudFolders,
          icon: _isLoadingNextcloudFolders
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.folder_open, size: 18),
          label: Text(
            _isLoadingNextcloudFolders
                ? localizations.loadingNextcloudFolders
                : localizations.loadNextcloudFolders,
          ),
        ),
        if (_nextcloudFolderLoadError != null) ...[
          const SizedBox(height: 8),
          Text(
            localizations.nextcloudFoldersLoadError(_nextcloudFolderLoadError!),
            style: const TextStyle(color: Colors.red, fontSize: 12),
          ),
        ],
        if (_availableNextcloudFolders.isEmpty && !_isLoadingNextcloudFolders) ...[
          const SizedBox(height: 8),
          Text(
            localizations.nextcloudFolderSelectionHint,
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
        if (_availableNextcloudFolders.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            localizations.nextcloudFolderSelectionHint,
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: _availableNextcloudFolders.map((folder) {
                final isSelected = _selectedNextcloudFolders.contains(folder.path);
                final displayName = folder.path.isEmpty
                    ? localizations.nextcloudShareRoot
                    : folder.name;

                return CheckboxListTile(
                  value: isSelected,
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  contentPadding: EdgeInsets.only(
                    left: 12 + (folder.depth * 20),
                    right: 12,
                  ),
                  title: Text(displayName),
                  subtitle: folder.path.isEmpty
                      ? Text(localizations.nextcloudShareRootSubtitle)
                      : null,
                  secondary: _buildFolderSyncBadge(folder),
                  onChanged: (value) {
                    setState(() {
                      if (value ?? false) {
                        _selectedNextcloudFolders.add(folder.path);
                      } else {
                        _selectedNextcloudFolders.remove(folder.path);
                      }
                    });
                  },
                );
              }).toList(growable: false),
            ),
          ),
        ],
      ],
    );
  }
  
  Future<void> _testConnection() async {
    setState(() {
      _isTestingConnection = true;
      _connectionTestResult = null;
      _connectionTestSuccess = null;
    });
    
    final error = await WebDavSyncService.testConnection(
      _buildWebDavSourceConfig(url: _nextcloudUrlController.text.trim()),
    );
    
    if (mounted) {
      setState(() {
        _isTestingConnection = false;
        _connectionTestSuccess = error == null;
        _connectionTestResult = error == null
            ? AppLocalizations.of(context)!.connectionSuccessful
            : _localizeNextcloudError(error);
      });
    }
  }

  Future<void> _loadAvailableNextcloudFolders() async {
    final publicLink = _nextcloudUrlController.text.trim();
    if (publicLink.isEmpty) {
      setState(() {
        _nextcloudFolderLoadError = AppLocalizations.of(context)!.nextcloudErrorInvalidUrlEmpty;
        _availableNextcloudFolders = [];
      });
      return;
    }

    setState(() {
      _isLoadingNextcloudFolders = true;
      _nextcloudFolderLoadError = null;
    });

    try {
      final folders = await WebDavSyncService.listAvailableFolders(
        _buildWebDavSourceConfig(url: publicLink),
      );
      final availablePaths = folders.map((folder) => folder.path).toSet();

      if (!mounted) {
        return;
      }

      setState(() {
        _availableNextcloudFolders = folders;
        _selectedNextcloudFolders = _selectedNextcloudFolders
            .where(availablePaths.contains)
            .toSet();
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _nextcloudFolderLoadError = _localizeNextcloudError(e);
        // Keep the cached folder tree visible so the picker still works offline.
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingNextcloudFolders = false;
        });
      }
    }
  }

  /// Trailing badge for a folder row: "synced / total" with a check mark once
  /// every image in that folder is present locally.
  Widget _buildFolderSyncBadge(WebDavFolder folder) {
    final colorScheme = Theme.of(context).colorScheme;
    final total = folder.fileCount;
    final rawLocal = _localFolderImageCounts[folder.path] ?? 0;
    final local = total > 0 ? rawLocal.clamp(0, total) : rawLocal;
    final fullySynced = total > 0 && local >= total;
    final label = total > 0 ? '$local / $total' : '$rawLocal';
    final color = fullySynced ? Colors.green : colorScheme.onSurfaceVariant;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          fullySynced ? Icons.check_circle : Icons.cloud_download_outlined,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 12, color: color)),
      ],
    );
  }

  /// Counts the locally synced images per folder so the picker can show
  /// "synced / total". Reads the local photo directory (works offline).
  Future<void> _refreshLocalFolderImageCounts() async {
    final storage = context.read<StorageProvider>();
    try {
      final dir = await storage.getPhotoDirectory();
      final counts = <String, int>{};
      if (await dir.exists()) {
        final prefixLength = dir.path.endsWith('/')
            ? dir.path.length
            : dir.path.length + 1;
        await for (final entity
            in dir.list(recursive: true, followLinks: false)) {
          if (entity is! File) {
            continue;
          }
          final name = entity.path.split('/').last;
          if (name.endsWith('.part') || !_isImageFileName(name)) {
            continue;
          }
          final relativePath = entity.path.length > prefixLength
              ? entity.path.substring(prefixLength)
              : '';
          final folder = WebDavSourceConfig.parentDirectoryOf(relativePath);
          counts[folder] = (counts[folder] ?? 0) + 1;
        }
      }

      if (!mounted) {
        return;
      }
      setState(() => _localFolderImageCounts = counts);
    } catch (_) {
      // Local counts are a nice-to-have; ignore failures (e.g. missing dir).
    }
  }

  bool _isImageFileName(String name) {
    final lower = name.toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp');
  }

  WebDavSourceConfig _buildWebDavSourceConfig({required String url}) {
    var resolvedUrl = url;
    var username = _webdavUserController.text.trim();
    var password = _webdavPasswordController.text;

    if (_webdavAuthMode == WebDavAuthMode.userPassword) {
      // Accept an inline `user:pass@host` URL; explicit fields take priority.
      final split = WebDavSourceConfig.splitInlineCredentials(url);
      resolvedUrl = split.url;
      if (username.isEmpty && split.username != null) username = split.username!;
      if (password.isEmpty && split.password != null) password = split.password!;
    }

    final isUserPassword = _webdavAuthMode == WebDavAuthMode.userPassword;
    return WebDavSourceConfig(
      url: resolvedUrl,
      authMode: _webdavAuthMode,
      username: isUserPassword ? username : '',
      password: isUserPassword ? password : '',
      allowInvalidCertificate: _webdavAllowInvalidCertificate,
      folderSyncMode: _nextcloudFolderSyncMode,
      selectedFolders: _selectedNextcloudFolders.toList()..sort(),
      cachedFolders: _availableNextcloudFolders
          .map(
            (folder) => CachedWebDavFolder(
              path: folder.path,
              fileCount: folder.fileCount,
            ),
          )
          .toList(),
    );
  }

  bool _nextcloudConfigsEqual(
    WebDavSourceConfig left,
    WebDavSourceConfig right,
  ) {
    final leftFolders = left.normalizedSelectedFolders.toList()..sort();
    final rightFolders = right.normalizedSelectedFolders.toList()..sort();

    if (left.url != right.url ||
        left.authMode != right.authMode ||
        left.username != right.username ||
        left.password != right.password ||
        left.allowInvalidCertificate != right.allowInvalidCertificate ||
        left.folderSyncMode != right.folderSyncMode) {
      return false;
    }

    if (leftFolders.length != rightFolders.length) {
      return false;
    }

    for (var index = 0; index < leftFolders.length; index++) {
      if (leftFolders[index] != rightFolders[index]) {
        return false;
      }
    }

    return true;
  }
  
  Widget _buildSyncIntervalSlider() {
    // Values: 0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60
    final displayValue = _syncIntervalMinutes == 0 
        ? AppLocalizations.of(context)!.disabled 
        : '$_syncIntervalMinutes ${AppLocalizations.of(context)!.unitMinutes}';
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.schedule, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(AppLocalizations.of(context)!.autoSyncInterval)),
            Text(
              displayValue,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        Slider(
          value: _syncIntervalMinutes.toDouble(),
          min: 0,
          max: 60,
          divisions: 12, // 0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60
          onChanged: (value) {
            // Snap to 5-minute steps
            final snapped = (value / 5).round() * 5;
            setState(() => _syncIntervalMinutes = snapped);
          },
        ),
      ],
    );
  }
  
  Widget _buildSyncNowButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Consumer<PhotoService>(
        builder: (context, photoService, _) {
          final syncProgress = photoService.syncProgress;
          final isSyncing = photoService.isSyncing;
          final progressValue = syncProgress?.fraction;
          final progressLabel = syncProgress?.counterLabel;
          final statusText = _localizeSyncStatus(photoService.syncStatus);
          final statusIsError = photoService.syncStatus?.kind == SyncStatusKind.error;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isSyncing) ...[
                _buildSyncProgressIndicator(
                  progressValue: progressValue,
                  label: progressLabel ?? AppLocalizations.of(context)!.syncing,
                ),
                if (syncProgress != null && syncProgress.folders.length > 1)
                  _buildSyncFolderBreakdown(syncProgress.folders),
              ] else
                ElevatedButton.icon(
                  onPressed: _triggerSync,
                  icon: const Icon(Icons.sync),
                  label: Text(AppLocalizations.of(context)!.syncNow),
                ),
              if (statusText != null) ...[
                const SizedBox(height: 8),
                Text(
                  statusText,
                  style: TextStyle(
                    color: statusIsError ? Colors.red : Colors.green,
                    fontSize: 12,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildSyncProgressIndicator({
    required double? progressValue,
    required String label,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 48,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            LinearProgressIndicator(
              value: progressValue,
              backgroundColor: colorScheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
            ),
            Center(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSyncFolderBreakdown(List<SyncFolderProgress> folders) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final folder in folders)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      folder.folderPath.isEmpty
                          ? l10n.nextcloudShareRoot
                          : folder.folderPath,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    folder.counterLabel,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: folder.completedFiles >= folder.totalFiles
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String? _localizeSyncStatus(SyncStatus? status) {
    final l10n = AppLocalizations.of(context)!;
    if (status == null) {
      return null;
    }

    return switch (status.kind) {
      SyncStatusKind.success => l10n.syncCompletedSuccessfully,
      SyncStatusKind.cancelled => l10n.syncCancelled,
      SyncStatusKind.error => l10n.syncError(
        _localizeNextcloudError(status.error),
      ),
    };
  }

  String _localizeNextcloudError(Object? error) {
    final l10n = AppLocalizations.of(context)!;
    if (error is WebDavSyncException) {
      return switch (error.code) {
        WebDavSyncErrorCode.invalidShareLink =>
          l10n.nextcloudErrorInvalidShareLink,
        WebDavSyncErrorCode.shareInaccessible =>
          l10n.nextcloudErrorShareInaccessible,
        WebDavSyncErrorCode.connectionTimeout =>
          l10n.nextcloudErrorConnectionTimeout,
        WebDavSyncErrorCode.connectionFailed =>
          l10n.nextcloudErrorConnectionFailed,
        WebDavSyncErrorCode.downloadStalled =>
          l10n.nextcloudErrorDownloadStalled,
        WebDavSyncErrorCode.invalidUrlEmpty =>
          l10n.nextcloudErrorInvalidUrlEmpty,
        WebDavSyncErrorCode.invalidUrlScheme =>
          l10n.nextcloudErrorInvalidUrlScheme,
        WebDavSyncErrorCode.invalidUrlNoHost =>
          l10n.nextcloudErrorInvalidUrlNoHost,
        WebDavSyncErrorCode.invalidUrlFormat =>
          l10n.nextcloudErrorInvalidUrlFormat(error.details ?? ''),
        WebDavSyncErrorCode.unknown =>
          l10n.nextcloudErrorUnknown(error.details ?? error.cause?.toString() ?? ''),
      };
    }

    return l10n.nextcloudErrorUnknown(error?.toString() ?? '');
  }
  
  Widget _buildLastSyncInfo() {
    final config = context.read<ConfigProvider>();
    final lastSync = config.lastSuccessfulSync;
    final l10n = AppLocalizations.of(context)!;
    
    String text;
    if (lastSync == null) {
      text = l10n.neverSynced;
    } else {
      final now = DateTime.now();
      final diff = now.difference(lastSync);
      
      if (diff.inMinutes < 1) {
        text = l10n.lastSyncJustNow;
      } else if (diff.inMinutes < 60) {
        text = l10n.lastSyncMinutesAgo(diff.inMinutes);
      } else if (diff.inHours < 24) {
        text = l10n.lastSyncHoursAgo(diff.inHours);
      } else {
        // Format as date
        final dateStr = '${lastSync.day}.${lastSync.month}.${lastSync.year} '
               '${lastSync.hour.toString().padLeft(2, '0')}:'
               '${lastSync.minute.toString().padLeft(2, '0')}';
        text = l10n.lastSyncDate(dateStr);
      }
    }
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Colors.grey,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
  
  Widget _buildScreenOrientationSelector() {
    String getOrientationLabel(String value) {
      switch (value) {
        case 'auto':
          return AppLocalizations.of(context)!.screenOrientationAuto;
        case 'portraitUp':
          return AppLocalizations.of(context)!.screenOrientationPortraitUp;
        case 'portraitDown':
          return AppLocalizations.of(context)!.screenOrientationPortraitDown;
        case 'landscapeLeft':
          return AppLocalizations.of(context)!.screenOrientationLandscapeLeft;
        case 'landscapeRight':
          return AppLocalizations.of(context)!.screenOrientationLandscapeRight;
        default:
          return AppLocalizations.of(context)!.screenOrientationAuto;
      }
    }
    
    return ListTile(
      leading: const Icon(Icons.screen_rotation),
      title: Text(AppLocalizations.of(context)!.screenOrientation),
      subtitle: Text(getOrientationLabel(_screenOrientation)),
      trailing: DropdownButton<String>(
        value: _screenOrientation,
        underline: const SizedBox(),
        items: [
          DropdownMenuItem(
            value: 'auto',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.screen_rotation, size: 20),
                const SizedBox(width: 8),
                Text(AppLocalizations.of(context)!.screenOrientationAuto),
              ],
            ),
          ),
          DropdownMenuItem(
            value: 'portraitUp',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.stay_current_portrait, size: 20),
                const SizedBox(width: 8),
                Text(AppLocalizations.of(context)!.screenOrientationPortraitUp),
              ],
            ),
          ),
          DropdownMenuItem(
            value: 'portraitDown',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.rotate(
                  angle: 3.14159, // 180 degrees
                  child: const Icon(Icons.stay_current_portrait, size: 20),
                ),
                const SizedBox(width: 8),
                Text(AppLocalizations.of(context)!.screenOrientationPortraitDown),
              ],
            ),
          ),
          DropdownMenuItem(
            value: 'landscapeLeft',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.stay_current_landscape, size: 20),
                const SizedBox(width: 8),
                Text(AppLocalizations.of(context)!.screenOrientationLandscapeLeft),
              ],
            ),
          ),
          DropdownMenuItem(
            value: 'landscapeRight',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.flip(
                  flipX: true,
                  child: const Icon(Icons.stay_current_landscape, size: 20),
                ),
                const SizedBox(width: 8),
                Text(AppLocalizations.of(context)!.screenOrientationLandscapeRight),
              ],
            ),
          ),
        ],
        onChanged: (value) {
          if (value != null) {
            setState(() => _screenOrientation = value);
          }
        },
      ),
    );
  }
  
  Widget _buildClockSizeSelector() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          const Icon(Icons.format_size, size: 20),
          const SizedBox(width: 12),
          Text(AppLocalizations.of(context)!.size),
          const Spacer(),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'small', label: Text('S')),
              ButtonSegment(value: 'medium', label: Text('M')),
              ButtonSegment(value: 'large', label: Text('L')),
            ],
            selected: {_clockSize},
            onSelectionChanged: (value) {
              setState(() => _clockSize = value.first);
            },
          ),
        ],
      ),
    );
  }
  
  Widget _buildClockPositionSelector() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.grid_view, size: 20),
              const SizedBox(width: 12),
              Text(AppLocalizations.of(context)!.position),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: Container(
              width: 160,
              height: 100,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Stack(
                children: [
                  // Top Left
                  Positioned(
                    top: 8,
                    left: 8,
                    child: _buildPositionButton('topLeft', '⌜'),
                  ),
                  // Top Right
                  Positioned(
                    top: 8,
                    right: 8,
                    child: _buildPositionButton('topRight', '⌝'),
                  ),
                  // Bottom Left
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: _buildPositionButton('bottomLeft', '⌞'),
                  ),
                  // Bottom Right
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: _buildPositionButton('bottomRight', '⌟'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildPositionButton(String position, String label) {
    final isSelected = _clockPosition == position;
    return GestureDetector(
      onTap: () => setState(() => _clockPosition = position),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 18,
              color: isSelected ? Colors.white : Colors.grey,
            ),
          ),
        ),
      ),
    );
  }
  
  Future<void> _triggerSync() async {
    // First save the current settings
    await _saveSettings();
    
    try {
      final photoService = context.read<PhotoService>();
      
      // Use centralized sync via PhotoService
      // This handles cancellation of running syncs and uses current config
      await photoService.triggerSync();
    } catch (_) {
      // PhotoService already exposes the sync result for the UI.
    } finally {
      // Refresh the per-folder "synced / total" counts after the sync.
      await _refreshLocalFolderImageCounts();
    }
  }
  
  // === Device Admin and Schedule Methods ===
  
  Future<void> _checkDeviceAdmin() async {
    if (!Platform.isAndroid) return;
    
    final enabled = await NativeScreenControlService.isDeviceAdminEnabled();
    if (mounted) {
      setState(() {
        _deviceAdminEnabled = enabled;
        // Keep _useNativeScreenOff as it is even when Device Admin is missing:
        // the display controller checks for Device Admin each time it turns the
        // screen off and dims instead without it. Clearing the setting here
        // turned "fully off" off for good whenever Settings was opened while
        // Device Admin was briefly missing (e.g. after a reboot).
      });
    }
  }
  
  Future<void> _requestDeviceAdmin() async {
    await NativeScreenControlService.requestDeviceAdmin();
    // Check again after a delay (user might grant permission)
    await Future.delayed(const Duration(seconds: 1));
    await _checkDeviceAdmin();
  }

  Future<void> _openDeviceAdminSettings() async {
    await NativeScreenControlService.openDeviceAdminSettings();
  }

  /// Device Admin is on: a plain status note (it's what lets the screen
  /// switch fully off), with how to switch it off before uninstalling.
  List<Widget> _buildDeviceAdminWarning() {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.verified_user_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.deviceAdminActive,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(l10n.deviceAdminActiveInfo),
            const SizedBox(height: 4),
            Text(
              l10n.deviceAdminUninstallWarning,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _openDeviceAdminSettings,
              icon: const Icon(Icons.settings, size: 18),
              label: Text(l10n.openDeviceAdminSettings),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
    ];
  }
  
  List<Widget> _buildScheduleSettings() {
    return [
      const SizedBox(height: 8),
      
      // Day start time
      ListTile(
        leading: const Icon(Icons.wb_sunny),
        title: Text(AppLocalizations.of(context)!.dayStartsAt),
        trailing: TextButton(
          onPressed: () => _selectTime(isDay: true),
          child: Text(
            _formatTimeOfDay(_dayStartTime),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
      
      // Night start time
      ListTile(
        leading: const Icon(Icons.nights_stay),
        title: Text(AppLocalizations.of(context)!.nightStartsAt),
        trailing: TextButton(
          onPressed: () => _selectTime(isDay: false),
          child: Text(
            _formatTimeOfDay(_nightStartTime),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),

      SwitchListTile(
        title: Text(
          AppLocalizations.of(context)!.differentNightTimeOnFridaysAndSaturdays,
        ),
        secondary: const Icon(Icons.schedule),
        value: _fridaySaturdayNightStartTime != null,
        onChanged: (_) => _toggleFridaySaturdayNightOverride(),
      ),

      if (_fridaySaturdayNightStartTime != null)
        ListTile(
          contentPadding: const EdgeInsets.only(left: 56, right: 16),
          title: Text(
            AppLocalizations.of(context)!.differentNightTimeFridaysAndSaturdays,
          ),
          trailing: TextButton(
            onPressed: _selectFridaySaturdayNightTime,
            child: Text(
              _formatTimeOfDay(_fridaySaturdayNightStartTime!),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
      
      const SizedBox(height: 8),
      
      // Native screen off (Android only)
      if (Platform.isAndroid) ...[
        const Divider(),
        const SizedBox(height: 8),
        
        SwitchListTile(
          title: Text(AppLocalizations.of(context)!.nativeScreenOff),
          subtitle: Text(
            _deviceAdminEnabled
                ? AppLocalizations.of(context)!.nativeScreenOffEnabledSubtitle
                : AppLocalizations.of(context)!.nativeScreenOffDisabledSubtitle,
          ),
          secondary: const Icon(Icons.screen_lock_portrait),
          value: _useNativeScreenOff,
          onChanged: _deviceAdminEnabled
              ? (value) {
                  setState(() => _useNativeScreenOff = value);
                }
              : null, // Disabled if no Device Admin
        ),
        
        if (!_deviceAdminEnabled) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context)!.deviceAdminExplanation,
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _requestDeviceAdmin,
                  icon: const Icon(Icons.admin_panel_settings, size: 18),
                  label: Text(AppLocalizations.of(context)!.grantDeviceAdmin),
                ),
              ],
            ),
          ),
        ],
        
        if (_deviceAdminEnabled && _useNativeScreenOff) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.check_circle, size: 16, color: Colors.green),
                    const SizedBox(width: 8),
                    Text(
                      AppLocalizations.of(context)!.deviceAdminEnabled,
                      style: TextStyle(fontSize: 12, color: Colors.green[700]),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber, size: 16, color: Colors.orange),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context)!.screenLockWarning,
                        style: TextStyle(fontSize: 12, color: Colors.orange[700]),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    ];
  }
  
  Future<void> _selectTime({required bool isDay}) async {
    final initialTime = isDay ? _dayStartTime : _nightStartTime;
    final picked = await _pickTime(initialTime);

    if (picked != null && mounted) {
      setState(() {
        if (isDay) {
          _dayStartTime = picked;
        } else {
          _nightStartTime = picked;
        }
      });
    }
  }

  void _toggleFridaySaturdayNightOverride() {
    setState(() {
      if (_fridaySaturdayNightStartTime == null) {
        _fridaySaturdayNightStartTime =
            _lastFridaySaturdayNightStartTime ??
            _defaultFridaySaturdayNightStartTime;
      } else {
        _lastFridaySaturdayNightStartTime = _fridaySaturdayNightStartTime;
        _fridaySaturdayNightStartTime = null;
      }
    });
  }

  Future<void> _selectFridaySaturdayNightTime() async {
    final picked = await _pickTime(
      _fridaySaturdayNightStartTime ?? _defaultFridaySaturdayNightStartTime,
    );

    if (picked != null && mounted) {
      setState(() {
        _fridaySaturdayNightStartTime = picked;
        _lastFridaySaturdayNightStartTime = picked;
      });
    }
  }

  Future<TimeOfDay?> _pickTime(TimeOfDay initialTime) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );

    return picked;
  }
  
  String _formatTimeOfDay(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
  
  Widget _buildPhotoLayoutSelector() {
    final l10n = AppLocalizations.of(context)!;
    final labels = {
      'fit': l10n.photoLayoutFit,
      'fill': l10n.photoLayoutFill,
      'smart': l10n.photoLayoutSmart,
    };
    return ListTile(
      leading: const Icon(Icons.aspect_ratio),
      title: Text(l10n.photoLayout),
      subtitle: Text(labels[_photoFit] ?? l10n.photoLayoutFit),
      trailing: DropdownButton<String>(
        value: labels.containsKey(_photoFit) ? _photoFit : 'fit',
        underline: const SizedBox(),
        items: labels.entries
            .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
            .toList(),
        onChanged: (value) {
          if (value != null) setState(() => _photoFit = value);
        },
      ),
    );
  }

  Widget _buildDateFormatSelector() {
    final l10n = AppLocalizations.of(context)!;
    final labels = {
      'full': l10n.dateFormatFull,
      'weekday': l10n.dateFormatWeekday,
      'monthYear': l10n.dateFormatMonthYear,
      'year': l10n.dateFormatYear,
      'numeric': l10n.dateFormatNumeric,
      'relative': l10n.dateFormatRelative,
    };
    return ListTile(
      leading: const Icon(Icons.calendar_today),
      title: Text(l10n.dateFormat),
      subtitle: Text(labels[_photoDateFormat] ?? l10n.dateFormatFull),
      trailing: DropdownButton<String>(
        value: labels.containsKey(_photoDateFormat) ? _photoDateFormat : 'full',
        underline: const SizedBox(),
        items: labels.entries
            .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
            .toList(),
        onChanged: (value) {
          if (value != null) setState(() => _photoDateFormat = value);
        },
      ),
    );
  }

  /// The Photo info page: the settings, with a live preview of the overlay
  /// beside them on a wide screen (so it stays in view), else above them.
  Widget _buildPhotoInfoPage() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ListView(
                  key: const PageStorageKey('settings_photoInfo'),
                  padding: const EdgeInsets.all(16),
                  children: _photoInfoItems(),
                ),
              ),
              SizedBox(
                width: constraints.maxWidth * 0.42,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 16, 16, 16),
                  child: _buildOverlayPreview(),
                ),
              ),
            ],
          );
        }
        return ListView(
          key: const PageStorageKey('settings_photoInfo'),
          padding: const EdgeInsets.all(16),
          children: [
            _buildOverlayPreview(),
            const SizedBox(height: 16),
            ..._photoInfoItems(),
          ],
        );
      },
    );
  }

  /// The overlay as it will look on the frame, on a plain background: the
  /// whole screen drawn at full size and scaled down, so sizes and places
  /// match exactly.
  Widget _buildOverlayPreview() {
    final l10n = AppLocalizations.of(context)!;
    final screen = MediaQuery.of(context).size;
    final date = _showPhotoInfo
        ? PhotoInfoOverlay.formatDate(context, DateTime(2021, 12, 25), _photoDateFormat)
        : null;
    final place = _showPhotoInfo && _geocodingEnabled ? l10n.previewPlace : null;
    final caption = _showCaption ? l10n.previewCaption : null;
    final empty = date == null && caption == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.preview, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: screen.width / screen.height,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF55657A), Color(0xFF1B222C)],
                ),
              ),
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: screen.width,
                  height: screen.height,
                  child: empty
                      ? Center(
                          child: Text(
                            l10n.previewNothing,
                            style: const TextStyle(color: Colors.white70, fontSize: 40),
                          ),
                        )
                      : OverlayTextBlock(
                          caption: caption,
                          date: date,
                          place: place,
                          order: _overlayLineOrder,
                          position: _photoInfoPosition,
                          font: _metadataFont,
                          captionStyle: _captionTextStyle,
                          dateStyle: _dateTextStyle,
                        ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The order of the overlay's lines, top to bottom, with arrows to move
  /// them. Only the lines that are switched on are listed.
  Widget _buildLineOrderEditor() {
    final l10n = AppLocalizations.of(context)!;
    final visible = <String>{
      if (_showCaption) OverlayLineOrder.caption,
      if (_showPhotoInfo) OverlayLineOrder.date,
      if (_showPhotoInfo && _geocodingEnabled) OverlayLineOrder.place,
    };
    if (visible.length < 2) return const SizedBox.shrink();
    final labels = {
      OverlayLineOrder.caption: (l10n.captionText, Icons.short_text),
      OverlayLineOrder.date: (l10n.lineDate, Icons.calendar_today),
      OverlayLineOrder.place: (l10n.linePlace, Icons.location_on_outlined),
    };
    final shown = _overlayLineOrder.where(visible.contains).toList();
    void move(String line, bool up) => setState(() => _overlayLineOrder =
        OverlayLineOrder.move(_overlayLineOrder, line, up: up, visible: visible));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.swap_vert, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(l10n.lineOrder, style: Theme.of(context).textTheme.titleMedium),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 32, top: 2, bottom: 4),
            child: Text(
              l10n.lineOrderHint,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          for (var i = 0; i < shown.length; i++)
            Padding(
              padding: const EdgeInsets.only(left: 32),
              child: Row(
                children: [
                  Icon(labels[shown[i]]!.$2, size: 18),
                  const SizedBox(width: 12),
                  Expanded(child: Text(labels[shown[i]]!.$1)),
                  IconButton(
                    tooltip: l10n.moveUp,
                    icon: const Icon(Icons.arrow_upward),
                    onPressed: i == 0 ? null : () => move(shown[i], true),
                  ),
                  IconButton(
                    tooltip: l10n.moveDown,
                    icon: const Icon(Icons.arrow_downward),
                    onPressed: i == shown.length - 1 ? null : () => move(shown[i], false),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Size, bold, italic and underline for one line of the overlay.
  Widget _buildTextStyleEditor(
    String label,
    OverlayTextStyle style,
    ValueChanged<OverlayTextStyle> onChanged,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final sizeLabels = {
      'xsmall': l10n.sizeXSmall,
      'small': l10n.sizeSmall,
      'medium': l10n.sizeMedium,
      'large': l10n.sizeLarge,
      'xlarge': l10n.sizeXLarge,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.text_fields, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label, style: Theme.of(context).textTheme.titleMedium),
              ),
              ToggleButtons(
                isSelected: [style.bold, style.italic, style.underline],
                borderRadius: BorderRadius.circular(8),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 40),
                onPressed: (i) => onChanged(style.copyWith(
                  bold: i == 0 ? !style.bold : null,
                  italic: i == 1 ? !style.italic : null,
                  underline: i == 2 ? !style.underline : null,
                )),
                children: [
                  Tooltip(message: l10n.textBold, child: const Icon(Icons.format_bold)),
                  Tooltip(message: l10n.textItalic, child: const Icon(Icons.format_italic)),
                  Tooltip(message: l10n.textUnderline, child: const Icon(Icons.format_underlined)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const SizedBox(width: 32),
              Text(l10n.size),
              const SizedBox(width: 12),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: [
                      for (final size in OverlayTextStyle.sizes)
                        ButtonSegment(value: size, label: Text(sizeLabels[size]!)),
                    ],
                    selected: {style.size},
                    onSelectionChanged: (value) => onChanged(style.copyWith(size: value.first)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoInfoPositionSelector() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.grid_view, size: 20),
              const SizedBox(width: 12),
              Text(AppLocalizations.of(context)!.position),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: Container(
              width: 160,
              height: 100,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Stack(
                children: [
                  // Top Left
                  Positioned(
                    top: 8,
                    left: 8,
                    child: _buildPhotoInfoPositionButton('topLeft', '⌜'),
                  ),
                  // Top Right
                  Positioned(
                    top: 8,
                    right: 8,
                    child: _buildPhotoInfoPositionButton('topRight', '⌝'),
                  ),
                  // Bottom Left
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: _buildPhotoInfoPositionButton('bottomLeft', '⌞'),
                  ),
                  // Bottom Right
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: _buildPhotoInfoPositionButton('bottomRight', '⌟'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Show explanation dialog for Keep App Running feature
  Future<bool> _showKeepAliveExplanation() async {
    final l10n = AppLocalizations.of(context)!;
    return await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.keepAliveDialogTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.keepAliveWhatDoes,
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 8),
                Text(l10n.keepAliveWhatDoesExplanation),
                SizedBox(height: 16),
                Text(
                  l10n.keepAliveWhyNeed,
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 8),
                Text(l10n.keepAliveWhyNeedExplanation),
                SizedBox(height: 16),
                Text(
                  l10n.keepAliveWhatHappens,
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 8),
                Text(l10n.keepAliveWhatHappensExplanation),
                SizedBox(height: 16),
                Text(
                  l10n.keepAliveDisableAnytime,
                  style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.enable),
            ),
          ],
        );
      },
    ) ?? false;
  }

  /// Request notification permission (Android 13+)
  Future<bool> _requestNotificationPermission() async {
    final status = await Permission.notification.request();
    return status.isGranted;
  }
  
  Widget _buildPhotoInfoPositionButton(String position, String label) {
    final isSelected = _photoInfoPosition == position;
    return GestureDetector(
      onTap: () => setState(() => _photoInfoPosition = position),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 16,
              color: isSelected ? Colors.white : Colors.grey,
            ),
          ),
        ),
      ),
    );
  }
}
