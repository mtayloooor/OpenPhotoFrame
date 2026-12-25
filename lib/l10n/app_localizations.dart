import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @sectionSlideshow.
  ///
  /// In en, this message translates to:
  /// **'Slideshow'**
  String get sectionSlideshow;

  /// No description provided for @slideDuration.
  ///
  /// In en, this message translates to:
  /// **'Slide Duration'**
  String get slideDuration;

  /// No description provided for @transitionDuration.
  ///
  /// In en, this message translates to:
  /// **'Transition Duration'**
  String get transitionDuration;

  /// No description provided for @blurBorders.
  ///
  /// In en, this message translates to:
  /// **'Blur Borders'**
  String get blurBorders;

  /// No description provided for @blurBordersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Extend image to screen size'**
  String get blurBordersSubtitle;

  /// No description provided for @unitMinutes.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get unitMinutes;

  /// No description provided for @unitSeconds.
  ///
  /// In en, this message translates to:
  /// **'sec'**
  String get unitSeconds;

  /// No description provided for @sectionClock.
  ///
  /// In en, this message translates to:
  /// **'Clock'**
  String get sectionClock;

  /// No description provided for @showClock.
  ///
  /// In en, this message translates to:
  /// **'Show Clock'**
  String get showClock;

  /// No description provided for @showClockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Display time on slideshow'**
  String get showClockSubtitle;

  /// No description provided for @size.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get size;

  /// No description provided for @position.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get position;

  /// No description provided for @sectionPhotoInfo.
  ///
  /// In en, this message translates to:
  /// **'Photo Information'**
  String get sectionPhotoInfo;

  /// No description provided for @showPhotoInfo.
  ///
  /// In en, this message translates to:
  /// **'Show Photo Info'**
  String get showPhotoInfo;

  /// No description provided for @showPhotoInfoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Display date and location on slideshow'**
  String get showPhotoInfoSubtitle;

  /// No description provided for @useScriptFont.
  ///
  /// In en, this message translates to:
  /// **'Use Script Font'**
  String get useScriptFont;

  /// No description provided for @useScriptFontSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Display metadata in elegant handwritten style'**
  String get useScriptFontSubtitle;

  /// No description provided for @resolveLocationNames.
  ///
  /// In en, this message translates to:
  /// **'Resolve Location Names'**
  String get resolveLocationNames;

  /// No description provided for @resolveLocationNamesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use OpenStreetMap to show place names instead of coordinates'**
  String get resolveLocationNamesSubtitle;

  /// No description provided for @nominatimHint.
  ///
  /// In en, this message translates to:
  /// **'Uses Nominatim (OpenStreetMap). No API key required.'**
  String get nominatimHint;

  /// No description provided for @sectionPhotoSource.
  ///
  /// In en, this message translates to:
  /// **'Photo Source'**
  String get sectionPhotoSource;

  /// No description provided for @appFolder.
  ///
  /// In en, this message translates to:
  /// **'App Folder'**
  String get appFolder;

  /// No description provided for @appFolderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Photos stored in app folder'**
  String get appFolderSubtitle;

  /// No description provided for @appFolderWarning.
  ///
  /// In en, this message translates to:
  /// **'Copy photos to this folder. They will be deleted when uninstalling the app.'**
  String get appFolderWarning;

  /// No description provided for @devicePhotos.
  ///
  /// In en, this message translates to:
  /// **'Device Photos'**
  String get devicePhotos;

  /// No description provided for @devicePhotosSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show photos from your device'**
  String get devicePhotosSubtitle;

  /// No description provided for @localFolder.
  ///
  /// In en, this message translates to:
  /// **'Local Folder'**
  String get localFolder;

  /// No description provided for @localFolderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use photos from a local folder'**
  String get localFolderSubtitle;

  /// No description provided for @nextcloud.
  ///
  /// In en, this message translates to:
  /// **'Nextcloud'**
  String get nextcloud;

  /// No description provided for @nextcloudSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sync from Nextcloud public share link'**
  String get nextcloudSubtitle;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @loadingAlbums.
  ///
  /// In en, this message translates to:
  /// **'Loading albums...'**
  String get loadingAlbums;

  /// No description provided for @tapToLoadAlbums.
  ///
  /// In en, this message translates to:
  /// **'Tap to load device photo albums'**
  String get tapToLoadAlbums;

  /// No description provided for @load.
  ///
  /// In en, this message translates to:
  /// **'Load'**
  String get load;

  /// No description provided for @photoAlbum.
  ///
  /// In en, this message translates to:
  /// **'Photo Album'**
  String get photoAlbum;

  /// No description provided for @allPhotos.
  ///
  /// In en, this message translates to:
  /// **'All Photos'**
  String get allPhotos;

  /// No description provided for @refreshAlbums.
  ///
  /// In en, this message translates to:
  /// **'Refresh albums'**
  String get refreshAlbums;

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @photoPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Photo permission denied'**
  String get photoPermissionDenied;

  /// No description provided for @errorLoadingAlbums.
  ///
  /// In en, this message translates to:
  /// **'Error loading albums: {error}'**
  String errorLoadingAlbums(String error);

  /// No description provided for @failedToPickFolder.
  ///
  /// In en, this message translates to:
  /// **'Failed to pick folder: {error}'**
  String failedToPickFolder(String error);

  /// No description provided for @selectPhotoFolder.
  ///
  /// In en, this message translates to:
  /// **'Select Photo Folder'**
  String get selectPhotoFolder;

  /// No description provided for @nextcloudPublicShareUrl.
  ///
  /// In en, this message translates to:
  /// **'Nextcloud Public Share URL'**
  String get nextcloudPublicShareUrl;

  /// No description provided for @nextcloudUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://cloud.example.com/s/abc123'**
  String get nextcloudUrlHint;

  /// No description provided for @webdavAuthPublicShare.
  ///
  /// In en, this message translates to:
  /// **'Public share'**
  String get webdavAuthPublicShare;

  /// No description provided for @webdavAuthLogin.
  ///
  /// In en, this message translates to:
  /// **'WebDAV login'**
  String get webdavAuthLogin;

  /// No description provided for @webdavUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'WebDAV URL'**
  String get webdavUrlLabel;

  /// No description provided for @webdavUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://cloud.example.com/remote.php/dav/files/user/'**
  String get webdavUrlHint;

  /// No description provided for @webdavUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get webdavUsername;

  /// No description provided for @webdavPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get webdavPassword;

  /// No description provided for @webdavAllowInvalidCertificate.
  ///
  /// In en, this message translates to:
  /// **'Accept invalid certificate'**
  String get webdavAllowInvalidCertificate;

  /// No description provided for @webdavAllowInvalidCertificateWarning.
  ///
  /// In en, this message translates to:
  /// **'Insecure: only for self-signed certificates on trusted networks.'**
  String get webdavAllowInvalidCertificateWarning;

  /// No description provided for @testConnection.
  ///
  /// In en, this message translates to:
  /// **'Test Connection'**
  String get testConnection;

  /// No description provided for @testing.
  ///
  /// In en, this message translates to:
  /// **'Testing...'**
  String get testing;

  /// No description provided for @connectionSuccessful.
  ///
  /// In en, this message translates to:
  /// **'Connection successful!'**
  String get connectionSuccessful;

  /// No description provided for @syncAllNextcloudFolders.
  ///
  /// In en, this message translates to:
  /// **'All folders'**
  String get syncAllNextcloudFolders;

  /// No description provided for @syncAllNextcloudFoldersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sync images from the share root and every subfolder'**
  String get syncAllNextcloudFoldersSubtitle;

  /// No description provided for @syncSelectedNextcloudFolders.
  ///
  /// In en, this message translates to:
  /// **'Selected folders'**
  String get syncSelectedNextcloudFolders;

  /// No description provided for @syncSelectedNextcloudFoldersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose the folders whose direct images should be used'**
  String get syncSelectedNextcloudFoldersSubtitle;

  /// No description provided for @loadNextcloudFolders.
  ///
  /// In en, this message translates to:
  /// **'Load folders'**
  String get loadNextcloudFolders;

  /// No description provided for @loadingNextcloudFolders.
  ///
  /// In en, this message translates to:
  /// **'Loading folders...'**
  String get loadingNextcloudFolders;

  /// No description provided for @nextcloudFolderSelectionHint.
  ///
  /// In en, this message translates to:
  /// **'Select the share root and any subfolders you want to include.'**
  String get nextcloudFolderSelectionHint;

  /// No description provided for @nextcloudShareRoot.
  ///
  /// In en, this message translates to:
  /// **'Share root'**
  String get nextcloudShareRoot;

  /// No description provided for @nextcloudShareRootSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Images directly in the shared root folder'**
  String get nextcloudShareRootSubtitle;

  /// No description provided for @nextcloudFolderPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 photo} other{{count} photos}}'**
  String nextcloudFolderPhotoCount(int count);

  /// No description provided for @nextcloudFoldersLoadError.
  ///
  /// In en, this message translates to:
  /// **'Error loading folders: {error}'**
  String nextcloudFoldersLoadError(String error);

  /// No description provided for @autoSyncInterval.
  ///
  /// In en, this message translates to:
  /// **'Auto-Sync Interval'**
  String get autoSyncInterval;

  /// No description provided for @disabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get disabled;

  /// No description provided for @deleteOrphanedFiles.
  ///
  /// In en, this message translates to:
  /// **'Delete orphaned files'**
  String get deleteOrphanedFiles;

  /// No description provided for @deleteOrphanedFilesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Remove local files that are no longer on server'**
  String get deleteOrphanedFilesSubtitle;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync Now'**
  String get syncNow;

  /// No description provided for @syncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing...'**
  String get syncing;

  /// No description provided for @syncCompletedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Sync completed successfully!'**
  String get syncCompletedSuccessfully;

  /// No description provided for @syncCancelled.
  ///
  /// In en, this message translates to:
  /// **'Sync cancelled.'**
  String get syncCancelled;

  /// No description provided for @syncError.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String syncError(String error);

  /// No description provided for @nextcloudErrorInvalidShareLink.
  ///
  /// In en, this message translates to:
  /// **'The Nextcloud share link is no longer valid.'**
  String get nextcloudErrorInvalidShareLink;

  /// No description provided for @nextcloudErrorShareInaccessible.
  ///
  /// In en, this message translates to:
  /// **'The Nextcloud share is no longer accessible.'**
  String get nextcloudErrorShareInaccessible;

  /// No description provided for @nextcloudErrorConnectionTimeout.
  ///
  /// In en, this message translates to:
  /// **'Connection to Nextcloud timed out.'**
  String get nextcloudErrorConnectionTimeout;

  /// No description provided for @nextcloudErrorConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to Nextcloud. Check internet connection and share link.'**
  String get nextcloudErrorConnectionFailed;

  /// No description provided for @nextcloudErrorDownloadStalled.
  ///
  /// In en, this message translates to:
  /// **'Download timed out after 15 minutes without receiving data.'**
  String get nextcloudErrorDownloadStalled;

  /// No description provided for @nextcloudErrorInvalidUrlEmpty.
  ///
  /// In en, this message translates to:
  /// **'URL is empty.'**
  String get nextcloudErrorInvalidUrlEmpty;

  /// No description provided for @nextcloudErrorInvalidUrlScheme.
  ///
  /// In en, this message translates to:
  /// **'Invalid URL scheme. Use http or https.'**
  String get nextcloudErrorInvalidUrlScheme;

  /// No description provided for @nextcloudErrorInvalidUrlNoHost.
  ///
  /// In en, this message translates to:
  /// **'Invalid URL. Host is missing.'**
  String get nextcloudErrorInvalidUrlNoHost;

  /// No description provided for @nextcloudErrorInvalidUrlFormat.
  ///
  /// In en, this message translates to:
  /// **'Invalid URL format: {error}'**
  String nextcloudErrorInvalidUrlFormat(String error);

  /// No description provided for @nextcloudErrorUnknown.
  ///
  /// In en, this message translates to:
  /// **'Nextcloud sync failed: {error}'**
  String nextcloudErrorUnknown(String error);

  /// No description provided for @neverSynced.
  ///
  /// In en, this message translates to:
  /// **'Never synced'**
  String get neverSynced;

  /// No description provided for @lastSyncJustNow.
  ///
  /// In en, this message translates to:
  /// **'Last sync: Just now'**
  String get lastSyncJustNow;

  /// No description provided for @lastSyncMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {minutes} min ago'**
  String lastSyncMinutesAgo(int minutes);

  /// No description provided for @lastSyncHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {hours} hours ago'**
  String lastSyncHoursAgo(int hours);

  /// No description provided for @lastSyncDate.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {date}'**
  String lastSyncDate(String date);

  /// No description provided for @sectionDisplaySchedule.
  ///
  /// In en, this message translates to:
  /// **'Display Schedule'**
  String get sectionDisplaySchedule;

  /// No description provided for @dayNightSchedule.
  ///
  /// In en, this message translates to:
  /// **'Day/Night Schedule'**
  String get dayNightSchedule;

  /// No description provided for @dayNightScheduleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Turn off display at night'**
  String get dayNightScheduleSubtitle;

  /// No description provided for @dayStartsAt.
  ///
  /// In en, this message translates to:
  /// **'Day starts at'**
  String get dayStartsAt;

  /// No description provided for @nightStartsAt.
  ///
  /// In en, this message translates to:
  /// **'Night starts at'**
  String get nightStartsAt;

  /// No description provided for @differentNightTimeOnFridaysAndSaturdays.
  ///
  /// In en, this message translates to:
  /// **'Different night time on Fridays and Saturdays'**
  String get differentNightTimeOnFridaysAndSaturdays;

  /// No description provided for @differentNightTimeFridaysAndSaturdays.
  ///
  /// In en, this message translates to:
  /// **'Night starts on Fridays and Saturdays at'**
  String get differentNightTimeFridaysAndSaturdays;

  /// No description provided for @nativeScreenOff.
  ///
  /// In en, this message translates to:
  /// **'Native Screen Off'**
  String get nativeScreenOff;

  /// No description provided for @nativeScreenOffEnabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use Device Admin to completely turn off screen'**
  String get nativeScreenOffEnabledSubtitle;

  /// No description provided for @nativeScreenOffDisabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Requires Device Admin permission'**
  String get nativeScreenOffDisabledSubtitle;

  /// No description provided for @deviceAdminExplanation.
  ///
  /// In en, this message translates to:
  /// **'Device Admin permission is required to fully turn off the screen. Without it, the display will only be dimmed.'**
  String get deviceAdminExplanation;

  /// No description provided for @grantDeviceAdmin.
  ///
  /// In en, this message translates to:
  /// **'Grant Device Admin'**
  String get grantDeviceAdmin;

  /// No description provided for @deviceAdminEnabled.
  ///
  /// In en, this message translates to:
  /// **'Device Admin enabled - screen will turn off completely'**
  String get deviceAdminEnabled;

  /// No description provided for @screenLockWarning.
  ///
  /// In en, this message translates to:
  /// **'Important: Screen lock (PIN/Pattern/Password) must be disabled for automatic wake-up to work. Go to Settings → Security → Screen lock → None.'**
  String get screenLockWarning;

  /// No description provided for @deviceAdminActive.
  ///
  /// In en, this message translates to:
  /// **'Device Admin is on'**
  String get deviceAdminActive;

  /// No description provided for @deviceAdminUninstallWarning.
  ///
  /// In en, this message translates to:
  /// **'To uninstall this app, you must first disable Device Admin permission in Android settings.'**
  String get deviceAdminUninstallWarning;

  /// No description provided for @openDeviceAdminSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Device Admin Settings'**
  String get openDeviceAdminSettings;

  /// No description provided for @sectionAndroid.
  ///
  /// In en, this message translates to:
  /// **'Android'**
  String get sectionAndroid;

  /// No description provided for @startOnBoot.
  ///
  /// In en, this message translates to:
  /// **'Start on Boot'**
  String get startOnBoot;

  /// No description provided for @startOnBootSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically start app when device boots'**
  String get startOnBootSubtitle;

  /// No description provided for @keepAppRunning.
  ///
  /// In en, this message translates to:
  /// **'Keep App Running'**
  String get keepAppRunning;

  /// No description provided for @keepAppRunningSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Prevent app from being stopped on low memory'**
  String get keepAppRunningSubtitle;

  /// No description provided for @notificationPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Notification permission is required for Keep App Running'**
  String get notificationPermissionRequired;

  /// No description provided for @autoUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Automatic updates'**
  String get autoUpdateTitle;

  /// No description provided for @autoUpdateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Check GitHub for new versions and install them'**
  String get autoUpdateSubtitle;

  /// No description provided for @autoUpdateFdroidNote.
  ///
  /// In en, this message translates to:
  /// **'Only for installs from GitHub. If you installed via F-Droid, leave this off and update through F-Droid.'**
  String get autoUpdateFdroidNote;

  /// No description provided for @autoUpdateSilentTitle.
  ///
  /// In en, this message translates to:
  /// **'Install without confirmation'**
  String get autoUpdateSilentTitle;

  /// No description provided for @autoUpdateSilentSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Device Owner detected: updates can be installed silently in the background.'**
  String get autoUpdateSilentSubtitle;

  /// No description provided for @autoUpdatePromptNote.
  ///
  /// In en, this message translates to:
  /// **'When an update is available, you\'ll be asked before it is installed.'**
  String get autoUpdatePromptNote;

  /// No description provided for @autoUpdateCheckNow.
  ///
  /// In en, this message translates to:
  /// **'Check now'**
  String get autoUpdateCheckNow;

  /// No description provided for @autoUpdateUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You\'re up to date.'**
  String get autoUpdateUpToDate;

  /// No description provided for @autoUpdateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get autoUpdateChecking;

  /// No description provided for @autoUpdateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check for updates. Check the internet connection, or try again later.'**
  String get autoUpdateCheckFailed;

  /// No description provided for @autoUpdateNotReady.
  ///
  /// In en, this message translates to:
  /// **'The newest version isn\'t ready to download yet. Try again in a few minutes.'**
  String get autoUpdateNotReady;

  /// No description provided for @autoUpdateInstallFailed.
  ///
  /// In en, this message translates to:
  /// **'Found a new version, but couldn\'t download or install it. Try again later.'**
  String get autoUpdateInstallFailed;

  /// No description provided for @autoUpdateBusy.
  ///
  /// In en, this message translates to:
  /// **'Already checking for or installing an update.'**
  String get autoUpdateBusy;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updateAvailableTitle;

  /// No description provided for @updateAvailableMessage.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is available. Download and install it now?'**
  String updateAvailableMessage(String version);

  /// No description provided for @updateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get updateDownloading;

  /// No description provided for @updateSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get updateSkip;

  /// No description provided for @updateDownloadInstall.
  ///
  /// In en, this message translates to:
  /// **'Download & install'**
  String get updateDownloadInstall;

  /// No description provided for @keepAliveDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep App Running'**
  String get keepAliveDialogTitle;

  /// No description provided for @keepAliveWhatDoes.
  ///
  /// In en, this message translates to:
  /// **'What does this do?'**
  String get keepAliveWhatDoes;

  /// No description provided for @keepAliveWhatDoesExplanation.
  ///
  /// In en, this message translates to:
  /// **'This feature keeps the photo frame app running continuously, even when the device is low on memory.'**
  String get keepAliveWhatDoesExplanation;

  /// No description provided for @keepAliveWhyNeed.
  ///
  /// In en, this message translates to:
  /// **'Why would I need this?'**
  String get keepAliveWhyNeed;

  /// No description provided for @keepAliveWhyNeedExplanation.
  ///
  /// In en, this message translates to:
  /// **'On older devices with limited RAM, Android may stop the app to free up memory. This prevents that by running the app as a foreground service.'**
  String get keepAliveWhyNeedExplanation;

  /// No description provided for @keepAliveWhatHappens.
  ///
  /// In en, this message translates to:
  /// **'What will happen?'**
  String get keepAliveWhatHappens;

  /// No description provided for @keepAliveWhatHappensExplanation.
  ///
  /// In en, this message translates to:
  /// **'• A small notification will appear in the status bar\n• The app will be less likely to be stopped by Android\n• On Android 13+, you\'ll need to grant notification permission'**
  String get keepAliveWhatHappensExplanation;

  /// No description provided for @keepAliveDisableAnytime.
  ///
  /// In en, this message translates to:
  /// **'You can disable this at any time from the settings.'**
  String get keepAliveDisableAnytime;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @enable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get enable;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @aboutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Open Photo Frame v{version}'**
  String aboutSubtitle(String version);

  /// No description provided for @noPhotosFound.
  ///
  /// In en, this message translates to:
  /// **'No photos found'**
  String get noPhotosFound;

  /// No description provided for @tapCenterToOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Tap center of screen to open settings'**
  String get tapCenterToOpenSettings;

  /// No description provided for @screenOrientation.
  ///
  /// In en, this message translates to:
  /// **'Screen Orientation'**
  String get screenOrientation;

  /// No description provided for @screenOrientationAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic (Sensor)'**
  String get screenOrientationAuto;

  /// No description provided for @screenOrientationPortraitUp.
  ///
  /// In en, this message translates to:
  /// **'Portrait'**
  String get screenOrientationPortraitUp;

  /// No description provided for @screenOrientationPortraitDown.
  ///
  /// In en, this message translates to:
  /// **'Portrait (upside down)'**
  String get screenOrientationPortraitDown;

  /// No description provided for @screenOrientationLandscapeLeft.
  ///
  /// In en, this message translates to:
  /// **'Landscape (left)'**
  String get screenOrientationLandscapeLeft;

  /// No description provided for @screenOrientationLandscapeRight.
  ///
  /// In en, this message translates to:
  /// **'Landscape (right)'**
  String get screenOrientationLandscapeRight;

  /// No description provided for @photoLayout.
  ///
  /// In en, this message translates to:
  /// **'Photo layout'**
  String get photoLayout;

  /// No description provided for @photoLayoutFit.
  ///
  /// In en, this message translates to:
  /// **'Whole photo'**
  String get photoLayoutFit;

  /// No description provided for @photoLayoutFill.
  ///
  /// In en, this message translates to:
  /// **'Fill screen (crops edges)'**
  String get photoLayoutFill;

  /// No description provided for @photoLayoutSmart.
  ///
  /// In en, this message translates to:
  /// **'Fill when the shape matches'**
  String get photoLayoutSmart;

  /// No description provided for @dateFormat.
  ///
  /// In en, this message translates to:
  /// **'Date format'**
  String get dateFormat;

  /// No description provided for @dateFormatFull.
  ///
  /// In en, this message translates to:
  /// **'25 December 2024'**
  String get dateFormatFull;

  /// No description provided for @dateFormatWeekday.
  ///
  /// In en, this message translates to:
  /// **'Wednesday, 25 December 2024'**
  String get dateFormatWeekday;

  /// No description provided for @dateFormatMonthYear.
  ///
  /// In en, this message translates to:
  /// **'December 2024'**
  String get dateFormatMonthYear;

  /// No description provided for @dateFormatYear.
  ///
  /// In en, this message translates to:
  /// **'2024'**
  String get dateFormatYear;

  /// No description provided for @dateFormatNumeric.
  ///
  /// In en, this message translates to:
  /// **'25/12/2024'**
  String get dateFormatNumeric;

  /// No description provided for @dateFormatRelative.
  ///
  /// In en, this message translates to:
  /// **'How long ago (5 years ago)'**
  String get dateFormatRelative;

  /// No description provided for @datePatternFull.
  ///
  /// In en, this message translates to:
  /// **'d MMMM y'**
  String get datePatternFull;

  /// No description provided for @datePatternWeekday.
  ///
  /// In en, this message translates to:
  /// **'EEEE, d MMMM y'**
  String get datePatternWeekday;

  /// No description provided for @datePatternNumeric.
  ///
  /// In en, this message translates to:
  /// **'dd/MM/y'**
  String get datePatternNumeric;

  /// No description provided for @dateToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get dateToday;

  /// No description provided for @dateFallbackToFile.
  ///
  /// In en, this message translates to:
  /// **'Use the file date if there is no EXIF date'**
  String get dateFallbackToFile;

  /// No description provided for @dateFallbackToFileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Otherwise photos without a recorded date show no date'**
  String get dateFallbackToFileSubtitle;

  /// No description provided for @showCaption.
  ///
  /// In en, this message translates to:
  /// **'Show captions'**
  String get showCaption;

  /// No description provided for @showCaptionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'From a .txt file with the same name next to the photo'**
  String get showCaptionSubtitle;

  /// No description provided for @dateDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Yesterday} other{{count} days ago}}'**
  String dateDaysAgo(int count);

  /// No description provided for @dateMonthsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 month ago} other{{count} months ago}}'**
  String dateMonthsAgo(int count);

  /// No description provided for @dateYearsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 year ago} other{{count} years ago}}'**
  String dateYearsAgo(int count);

  /// No description provided for @quickSettings.
  ///
  /// In en, this message translates to:
  /// **'Quick settings'**
  String get quickSettings;

  /// No description provided for @allSettings.
  ///
  /// In en, this message translates to:
  /// **'All settings'**
  String get allSettings;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @quickLayout.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get quickLayout;

  /// No description provided for @quickPhotoInfo.
  ///
  /// In en, this message translates to:
  /// **'Photo info'**
  String get quickPhotoInfo;

  /// No description provided for @quickClock.
  ///
  /// In en, this message translates to:
  /// **'Clock'**
  String get quickClock;

  /// No description provided for @quickNightOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off at night'**
  String get quickNightOff;

  /// No description provided for @stateOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get stateOn;

  /// No description provided for @stateOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get stateOff;

  /// No description provided for @photoInfoModeDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get photoInfoModeDate;

  /// No description provided for @photoInfoModeCaption.
  ///
  /// In en, this message translates to:
  /// **'Caption'**
  String get photoInfoModeCaption;

  /// No description provided for @photoInfoModeBoth.
  ///
  /// In en, this message translates to:
  /// **'Date + caption'**
  String get photoInfoModeBoth;

  /// No description provided for @layoutShortFit.
  ///
  /// In en, this message translates to:
  /// **'Whole photo'**
  String get layoutShortFit;

  /// No description provided for @layoutShortFill.
  ///
  /// In en, this message translates to:
  /// **'Fill screen'**
  String get layoutShortFill;

  /// No description provided for @layoutShortSmart.
  ///
  /// In en, this message translates to:
  /// **'Smart fill'**
  String get layoutShortSmart;

  /// No description provided for @overlayFont.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get overlayFont;

  /// No description provided for @fontDefault.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get fontDefault;

  /// No description provided for @fontScript.
  ///
  /// In en, this message translates to:
  /// **'Script (Rouge Script)'**
  String get fontScript;

  /// No description provided for @fontSerif.
  ///
  /// In en, this message translates to:
  /// **'Serif (Playfair Display)'**
  String get fontSerif;

  /// No description provided for @fontHandwritten.
  ///
  /// In en, this message translates to:
  /// **'Handwriting (Caveat)'**
  String get fontHandwritten;

  /// No description provided for @fontRounded.
  ///
  /// In en, this message translates to:
  /// **'Rounded (Quicksand)'**
  String get fontRounded;

  /// No description provided for @fontGeometric.
  ///
  /// In en, this message translates to:
  /// **'Geometric (Montserrat)'**
  String get fontGeometric;

  /// No description provided for @fontModern.
  ///
  /// In en, this message translates to:
  /// **'Modern (Inter)'**
  String get fontModern;

  /// No description provided for @lineOrder.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get lineOrder;

  /// No description provided for @lineOrderHint.
  ///
  /// In en, this message translates to:
  /// **'Top to bottom. Use the arrows to move a line.'**
  String get lineOrderHint;

  /// No description provided for @lineDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get lineDate;

  /// No description provided for @linePlace.
  ///
  /// In en, this message translates to:
  /// **'Place'**
  String get linePlace;

  /// No description provided for @moveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveUp;

  /// No description provided for @moveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get moveDown;

  /// No description provided for @sectionPhotoSourceSummary.
  ///
  /// In en, this message translates to:
  /// **'Where the photos come from'**
  String get sectionPhotoSourceSummary;

  /// No description provided for @sectionAndroidSummary.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi, start on boot, updates, restart, other apps'**
  String get sectionAndroidSummary;

  /// No description provided for @otherApps.
  ///
  /// In en, this message translates to:
  /// **'Other apps'**
  String get otherApps;

  /// No description provided for @otherAppsWarning.
  ///
  /// In en, this message translates to:
  /// **'Opening one of these apps leaves the photo frame app. There is no way back to it from the frame itself, so the frame may need to be restarted (unplug it and plug it back in) to show photos again.'**
  String get otherAppsWarning;

  /// No description provided for @openTailscale.
  ///
  /// In en, this message translates to:
  /// **'Open Tailscale'**
  String get openTailscale;

  /// No description provided for @openSyncthing.
  ///
  /// In en, this message translates to:
  /// **'Open Syncthing'**
  String get openSyncthing;

  /// No description provided for @openAndroidSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Android Settings'**
  String get openAndroidSettings;

  /// No description provided for @leaveAppTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave the photo frame?'**
  String get leaveAppTitle;

  /// No description provided for @openApp.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openApp;

  /// No description provided for @openAppFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the app'**
  String get openAppFailed;

  /// No description provided for @sectionWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi'**
  String get sectionWifi;

  /// No description provided for @wifiConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get wifiConnected;

  /// No description provided for @wifiNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get wifiNotConnected;

  /// No description provided for @wifiOff.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi is switched off.'**
  String get wifiOff;

  /// No description provided for @wifiNameHidden.
  ///
  /// In en, this message translates to:
  /// **'Android doesn\'t tell this app the network\'s name.'**
  String get wifiNameHidden;

  /// No description provided for @wifiChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get wifiChecking;

  /// No description provided for @wifiUnknown.
  ///
  /// In en, this message translates to:
  /// **'The Wi-Fi status couldn\'t be read.'**
  String get wifiUnknown;

  /// No description provided for @openWifiSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Wi-Fi settings'**
  String get openWifiSettings;

  /// No description provided for @deviceAdminActiveInfo.
  ///
  /// In en, this message translates to:
  /// **'It lets the screen switch fully off at night.'**
  String get deviceAdminActiveInfo;

  /// No description provided for @captionText.
  ///
  /// In en, this message translates to:
  /// **'Caption'**
  String get captionText;

  /// No description provided for @dateText.
  ///
  /// In en, this message translates to:
  /// **'Date and place'**
  String get dateText;

  /// No description provided for @preview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get preview;

  /// No description provided for @previewPlace.
  ///
  /// In en, this message translates to:
  /// **'Melbourne'**
  String get previewPlace;

  /// No description provided for @previewCaption.
  ///
  /// In en, this message translates to:
  /// **'Christmas at the beach'**
  String get previewCaption;

  /// No description provided for @previewNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing is shown'**
  String get previewNothing;

  /// No description provided for @sizeXSmall.
  ///
  /// In en, this message translates to:
  /// **'XS'**
  String get sizeXSmall;

  /// No description provided for @sizeSmall.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get sizeSmall;

  /// No description provided for @sizeMedium.
  ///
  /// In en, this message translates to:
  /// **'M'**
  String get sizeMedium;

  /// No description provided for @sizeLarge.
  ///
  /// In en, this message translates to:
  /// **'L'**
  String get sizeLarge;

  /// No description provided for @sizeXLarge.
  ///
  /// In en, this message translates to:
  /// **'XL'**
  String get sizeXLarge;

  /// No description provided for @textBold.
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get textBold;

  /// No description provided for @textItalic.
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get textItalic;

  /// No description provided for @textUnderline.
  ///
  /// In en, this message translates to:
  /// **'Underline'**
  String get textUnderline;

  /// No description provided for @brightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// No description provided for @brightnessAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get brightnessAuto;

  /// No description provided for @brightnessHint.
  ///
  /// In en, this message translates to:
  /// **'Brightness while the photos show. Auto follows the frame\'s own brightness setting.'**
  String get brightnessHint;

  /// No description provided for @photoOrder.
  ///
  /// In en, this message translates to:
  /// **'Photo order'**
  String get photoOrder;

  /// No description provided for @photoOrderSmartShuffle.
  ///
  /// In en, this message translates to:
  /// **'Smart shuffle'**
  String get photoOrderSmartShuffle;

  /// No description provided for @photoOrderShuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get photoOrderShuffle;

  /// No description provided for @photoOrderDate.
  ///
  /// In en, this message translates to:
  /// **'Date taken'**
  String get photoOrderDate;

  /// No description provided for @photoOrderName.
  ///
  /// In en, this message translates to:
  /// **'File name'**
  String get photoOrderName;

  /// No description provided for @photoOrderAdded.
  ///
  /// In en, this message translates to:
  /// **'Date added'**
  String get photoOrderAdded;

  /// No description provided for @photoOrderLocation.
  ///
  /// In en, this message translates to:
  /// **'Place'**
  String get photoOrderLocation;

  /// No description provided for @photoOrderSmartShuffleHint.
  ///
  /// In en, this message translates to:
  /// **'Random, and every photo is shown once before any repeats. Newer photos tend to come first.'**
  String get photoOrderSmartShuffleHint;

  /// No description provided for @photoOrderShuffleHint.
  ///
  /// In en, this message translates to:
  /// **'Completely random. Some photos may repeat before others have been shown.'**
  String get photoOrderShuffleHint;

  /// No description provided for @photoOrderDateHint.
  ///
  /// In en, this message translates to:
  /// **'By the date each photo was taken (the file\'s date if the photo has none).'**
  String get photoOrderDateHint;

  /// No description provided for @photoOrderNameHint.
  ///
  /// In en, this message translates to:
  /// **'By file name, with numbers in order (IMG_2 before IMG_10).'**
  String get photoOrderNameHint;

  /// No description provided for @photoOrderAddedHint.
  ///
  /// In en, this message translates to:
  /// **'By when each photo arrived in the folder.'**
  String get photoOrderAddedHint;

  /// No description provided for @photoOrderLocationHint.
  ///
  /// In en, this message translates to:
  /// **'Photos from the same place together, by the place\'s distance from the frame. Photos without a location come last.'**
  String get photoOrderLocationHint;

  /// No description provided for @orderOldestFirst.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get orderOldestFirst;

  /// No description provided for @orderNewestFirst.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get orderNewestFirst;

  /// No description provided for @orderAToZ.
  ///
  /// In en, this message translates to:
  /// **'A → Z'**
  String get orderAToZ;

  /// No description provided for @orderZToA.
  ///
  /// In en, this message translates to:
  /// **'Z → A'**
  String get orderZToA;

  /// No description provided for @orderNearestFirst.
  ///
  /// In en, this message translates to:
  /// **'Nearest first'**
  String get orderNearestFirst;

  /// No description provided for @orderFurthestFirst.
  ///
  /// In en, this message translates to:
  /// **'Furthest first'**
  String get orderFurthestFirst;

  /// No description provided for @frameLocation.
  ///
  /// In en, this message translates to:
  /// **'Frame location (from its internet connection)'**
  String get frameLocation;

  /// No description provided for @frameLocationFinding.
  ///
  /// In en, this message translates to:
  /// **'Looking it up…'**
  String get frameLocationFinding;

  /// No description provided for @frameLocationUnknown.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t be found, so places are grouped but in no particular order.'**
  String get frameLocationUnknown;

  /// No description provided for @frameLocationRetry.
  ///
  /// In en, this message translates to:
  /// **'Look up again'**
  String get frameLocationRetry;

  /// No description provided for @startOnBootBySystem.
  ///
  /// In en, this message translates to:
  /// **'On: this app is the frame\'s Home app, so Android opens it at start-up. This switch isn\'t needed.'**
  String get startOnBootBySystem;

  /// No description provided for @keepAppRunningBySystem.
  ///
  /// In en, this message translates to:
  /// **'On: Android reopens the Home app straight away if it closes. This switch isn\'t needed.'**
  String get keepAppRunningBySystem;

  /// No description provided for @setByAndroid.
  ///
  /// In en, this message translates to:
  /// **'Set by Android'**
  String get setByAndroid;

  /// No description provided for @sectionDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get sectionDevice;

  /// No description provided for @restartApp.
  ///
  /// In en, this message translates to:
  /// **'Restart the app'**
  String get restartApp;

  /// No description provided for @restartAppSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Closes the photo frame app and opens it again.'**
  String get restartAppSubtitle;

  /// No description provided for @restartAppConfirm.
  ///
  /// In en, this message translates to:
  /// **'Restart the photo frame app now?'**
  String get restartAppConfirm;

  /// No description provided for @restartAction.
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get restartAction;

  /// No description provided for @rebootDevice.
  ///
  /// In en, this message translates to:
  /// **'Reboot the frame'**
  String get rebootDevice;

  /// No description provided for @rebootDeviceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Restarts the whole device. The photos are back in a minute or two.'**
  String get rebootDeviceSubtitle;

  /// No description provided for @rebootDeviceConfirm.
  ///
  /// In en, this message translates to:
  /// **'Reboot the frame now? The screen goes dark for a minute or two.'**
  String get rebootDeviceConfirm;

  /// No description provided for @rebootAction.
  ///
  /// In en, this message translates to:
  /// **'Reboot'**
  String get rebootAction;

  /// No description provided for @rebootDeviceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Android doesn\'t let this app reboot the device (it needs to be the device owner, or root).'**
  String get rebootDeviceUnavailable;

  /// No description provided for @rebootFailed.
  ///
  /// In en, this message translates to:
  /// **'The frame couldn\'t be rebooted.'**
  String get rebootFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
