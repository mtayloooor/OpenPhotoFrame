// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get settings => 'Settings';

  @override
  String get sectionSlideshow => 'Slideshow';

  @override
  String get slideDuration => 'Slide Duration';

  @override
  String get transitionDuration => 'Transition Duration';

  @override
  String get blurBorders => 'Blur Borders';

  @override
  String get blurBordersSubtitle => 'Extend image to screen size';

  @override
  String get unitMinutes => 'min';

  @override
  String get unitSeconds => 'sec';

  @override
  String get sectionClock => 'Clock';

  @override
  String get showClock => 'Show Clock';

  @override
  String get showClockSubtitle => 'Display time on slideshow';

  @override
  String get size => 'Size';

  @override
  String get position => 'Position';

  @override
  String get sectionPhotoInfo => 'Photo Information';

  @override
  String get showPhotoInfo => 'Show Photo Info';

  @override
  String get showPhotoInfoSubtitle => 'Display date and location on slideshow';

  @override
  String get useScriptFont => 'Use Script Font';

  @override
  String get useScriptFontSubtitle =>
      'Display metadata in elegant handwritten style';

  @override
  String get resolveLocationNames => 'Resolve Location Names';

  @override
  String get resolveLocationNamesSubtitle =>
      'Use OpenStreetMap to show place names instead of coordinates';

  @override
  String get nominatimHint =>
      'Uses Nominatim (OpenStreetMap). No API key required.';

  @override
  String get sectionPhotoSource => 'Photo Source';

  @override
  String get appFolder => 'App Folder';

  @override
  String get appFolderSubtitle => 'Photos stored in app folder';

  @override
  String get appFolderWarning =>
      'Copy photos to this folder. They will be deleted when uninstalling the app.';

  @override
  String get devicePhotos => 'Device Photos';

  @override
  String get devicePhotosSubtitle => 'Show photos from your device';

  @override
  String get localFolder => 'Local Folder';

  @override
  String get localFolderSubtitle => 'Use photos from a local folder';

  @override
  String get nextcloud => 'Nextcloud';

  @override
  String get nextcloudSubtitle => 'Sync from Nextcloud public share link';

  @override
  String get loading => 'Loading...';

  @override
  String get loadingAlbums => 'Loading albums...';

  @override
  String get tapToLoadAlbums => 'Tap to load device photo albums';

  @override
  String get load => 'Load';

  @override
  String get photoAlbum => 'Photo Album';

  @override
  String get allPhotos => 'All Photos';

  @override
  String get refreshAlbums => 'Refresh albums';

  @override
  String get change => 'Change';

  @override
  String get reset => 'Reset';

  @override
  String get photoPermissionDenied => 'Photo permission denied';

  @override
  String errorLoadingAlbums(String error) {
    return 'Error loading albums: $error';
  }

  @override
  String failedToPickFolder(String error) {
    return 'Failed to pick folder: $error';
  }

  @override
  String get selectPhotoFolder => 'Select Photo Folder';

  @override
  String get nextcloudPublicShareUrl => 'Nextcloud Public Share URL';

  @override
  String get nextcloudUrlHint => 'https://cloud.example.com/s/abc123';

  @override
  String get webdavAuthPublicShare => 'Public share';

  @override
  String get webdavAuthLogin => 'WebDAV login';

  @override
  String get webdavUrlLabel => 'WebDAV URL';

  @override
  String get webdavUrlHint =>
      'https://cloud.example.com/remote.php/dav/files/user/';

  @override
  String get webdavUsername => 'Username';

  @override
  String get webdavPassword => 'Password';

  @override
  String get webdavAllowInvalidCertificate => 'Accept invalid certificate';

  @override
  String get webdavAllowInvalidCertificateWarning =>
      'Insecure: only for self-signed certificates on trusted networks.';

  @override
  String get testConnection => 'Test Connection';

  @override
  String get testing => 'Testing...';

  @override
  String get connectionSuccessful => 'Connection successful!';

  @override
  String get syncAllNextcloudFolders => 'All folders';

  @override
  String get syncAllNextcloudFoldersSubtitle =>
      'Sync images from the share root and every subfolder';

  @override
  String get syncSelectedNextcloudFolders => 'Selected folders';

  @override
  String get syncSelectedNextcloudFoldersSubtitle =>
      'Choose the folders whose direct images should be used';

  @override
  String get loadNextcloudFolders => 'Load folders';

  @override
  String get loadingNextcloudFolders => 'Loading folders...';

  @override
  String get nextcloudFolderSelectionHint =>
      'Select the share root and any subfolders you want to include.';

  @override
  String get nextcloudShareRoot => 'Share root';

  @override
  String get nextcloudShareRootSubtitle =>
      'Images directly in the shared root folder';

  @override
  String nextcloudFolderPhotoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String nextcloudFoldersLoadError(String error) {
    return 'Error loading folders: $error';
  }

  @override
  String get autoSyncInterval => 'Auto-Sync Interval';

  @override
  String get disabled => 'Disabled';

  @override
  String get deleteOrphanedFiles => 'Delete orphaned files';

  @override
  String get deleteOrphanedFilesSubtitle =>
      'Remove local files that are no longer on server';

  @override
  String get syncNow => 'Sync Now';

  @override
  String get syncing => 'Syncing...';

  @override
  String get syncCompletedSuccessfully => 'Sync completed successfully!';

  @override
  String get syncCancelled => 'Sync cancelled.';

  @override
  String syncError(String error) {
    return 'Error: $error';
  }

  @override
  String get nextcloudErrorInvalidShareLink =>
      'The Nextcloud share link is no longer valid.';

  @override
  String get nextcloudErrorShareInaccessible =>
      'The Nextcloud share is no longer accessible.';

  @override
  String get nextcloudErrorConnectionTimeout =>
      'Connection to Nextcloud timed out.';

  @override
  String get nextcloudErrorConnectionFailed =>
      'Could not connect to Nextcloud. Check internet connection and share link.';

  @override
  String get nextcloudErrorDownloadStalled =>
      'Download timed out after 15 minutes without receiving data.';

  @override
  String get nextcloudErrorInvalidUrlEmpty => 'URL is empty.';

  @override
  String get nextcloudErrorInvalidUrlScheme =>
      'Invalid URL scheme. Use http or https.';

  @override
  String get nextcloudErrorInvalidUrlNoHost => 'Invalid URL. Host is missing.';

  @override
  String nextcloudErrorInvalidUrlFormat(String error) {
    return 'Invalid URL format: $error';
  }

  @override
  String nextcloudErrorUnknown(String error) {
    return 'Nextcloud sync failed: $error';
  }

  @override
  String get neverSynced => 'Never synced';

  @override
  String get lastSyncJustNow => 'Last sync: Just now';

  @override
  String lastSyncMinutesAgo(int minutes) {
    return 'Last sync: $minutes min ago';
  }

  @override
  String lastSyncHoursAgo(int hours) {
    return 'Last sync: $hours hours ago';
  }

  @override
  String lastSyncDate(String date) {
    return 'Last sync: $date';
  }

  @override
  String get sectionDisplaySchedule => 'Display Schedule';

  @override
  String get dayNightSchedule => 'Day/Night Schedule';

  @override
  String get dayNightScheduleSubtitle => 'Turn off display at night';

  @override
  String get dayStartsAt => 'Day starts at';

  @override
  String get nightStartsAt => 'Night starts at';

  @override
  String get differentNightTimeOnFridaysAndSaturdays =>
      'Different night time on Fridays and Saturdays';

  @override
  String get differentNightTimeFridaysAndSaturdays =>
      'Night starts on Fridays and Saturdays at';

  @override
  String get nativeScreenOff => 'Native Screen Off';

  @override
  String get nativeScreenOffEnabledSubtitle =>
      'Use Device Admin to completely turn off screen';

  @override
  String get nativeScreenOffDisabledSubtitle =>
      'Requires Device Admin permission';

  @override
  String get deviceAdminExplanation =>
      'Device Admin permission is required to fully turn off the screen. Without it, the display will only be dimmed.';

  @override
  String get grantDeviceAdmin => 'Grant Device Admin';

  @override
  String get deviceAdminEnabled =>
      'Device Admin enabled - screen will turn off completely';

  @override
  String get screenLockWarning =>
      'Important: Screen lock (PIN/Pattern/Password) must be disabled for automatic wake-up to work. Go to Settings → Security → Screen lock → None.';

  @override
  String get deviceAdminActive => 'Device Admin is on';

  @override
  String get deviceAdminUninstallWarning =>
      'To uninstall this app, you must first disable Device Admin permission in Android settings.';

  @override
  String get openDeviceAdminSettings => 'Open Device Admin Settings';

  @override
  String get sectionAndroid => 'Android';

  @override
  String get startOnBoot => 'Start on Boot';

  @override
  String get startOnBootSubtitle => 'Automatically start app when device boots';

  @override
  String get keepAppRunning => 'Keep App Running';

  @override
  String get keepAppRunningSubtitle =>
      'Prevent app from being stopped on low memory';

  @override
  String get notificationPermissionRequired =>
      'Notification permission is required for Keep App Running';

  @override
  String get autoUpdateTitle => 'Automatic updates';

  @override
  String get autoUpdateSubtitle =>
      'Check GitHub for new versions and install them';

  @override
  String get autoUpdateFdroidNote =>
      'Only for installs from GitHub. If you installed via F-Droid, leave this off and update through F-Droid.';

  @override
  String get autoUpdateSilentTitle => 'Install without confirmation';

  @override
  String get autoUpdateSilentSubtitle =>
      'Device Owner detected: updates can be installed silently in the background.';

  @override
  String get autoUpdatePromptNote =>
      'When an update is available, you\'ll be asked before it is installed.';

  @override
  String get autoUpdateCheckNow => 'Check now';

  @override
  String get autoUpdateUpToDate => 'You\'re up to date.';

  @override
  String get autoUpdateChecking => 'Checking for updates…';

  @override
  String get autoUpdateCheckFailed =>
      'Couldn\'t check for updates. Check the internet connection, or try again later.';

  @override
  String get autoUpdateNotReady =>
      'The newest version isn\'t ready to download yet. Try again in a few minutes.';

  @override
  String get autoUpdateInstallFailed =>
      'Found a new version, but couldn\'t download or install it. Try again later.';

  @override
  String get autoUpdateBusy => 'Already checking for or installing an update.';

  @override
  String get updateAvailableTitle => 'Update available';

  @override
  String updateAvailableMessage(String version) {
    return 'Version $version is available. Download and install it now?';
  }

  @override
  String get updateDownloading => 'Downloading…';

  @override
  String get updateSkip => 'Skip';

  @override
  String get updateDownloadInstall => 'Download & install';

  @override
  String get keepAliveDialogTitle => 'Keep App Running';

  @override
  String get keepAliveWhatDoes => 'What does this do?';

  @override
  String get keepAliveWhatDoesExplanation =>
      'This feature keeps the photo frame app running continuously, even when the device is low on memory.';

  @override
  String get keepAliveWhyNeed => 'Why would I need this?';

  @override
  String get keepAliveWhyNeedExplanation =>
      'On older devices with limited RAM, Android may stop the app to free up memory. This prevents that by running the app as a foreground service.';

  @override
  String get keepAliveWhatHappens => 'What will happen?';

  @override
  String get keepAliveWhatHappensExplanation =>
      '• A small notification will appear in the status bar\n• The app will be less likely to be stopped by Android\n• On Android 13+, you\'ll need to grant notification permission';

  @override
  String get keepAliveDisableAnytime =>
      'You can disable this at any time from the settings.';

  @override
  String get cancel => 'Cancel';

  @override
  String get enable => 'Enable';

  @override
  String get about => 'About';

  @override
  String aboutSubtitle(String version) {
    return 'Open Photo Frame v$version';
  }

  @override
  String get noPhotosFound => 'No photos found';

  @override
  String get tapCenterToOpenSettings => 'Tap center of screen to open settings';

  @override
  String get screenOrientation => 'Screen Orientation';

  @override
  String get screenOrientationAuto => 'Automatic (Sensor)';

  @override
  String get screenOrientationPortraitUp => 'Portrait';

  @override
  String get screenOrientationPortraitDown => 'Portrait (upside down)';

  @override
  String get screenOrientationLandscapeLeft => 'Landscape (left)';

  @override
  String get screenOrientationLandscapeRight => 'Landscape (right)';

  @override
  String get photoLayout => 'Photo layout';

  @override
  String get photoLayoutFit => 'Whole photo';

  @override
  String get photoLayoutFill => 'Fill screen (crops edges)';

  @override
  String get photoLayoutSmart => 'Fill when the shape matches';

  @override
  String get dateFormat => 'Date format';

  @override
  String get dateFormatFull => '25 December 2024';

  @override
  String get dateFormatWeekday => 'Wednesday, 25 December 2024';

  @override
  String get dateFormatMonthYear => 'December 2024';

  @override
  String get dateFormatYear => '2024';

  @override
  String get dateFormatNumeric => '25/12/2024';

  @override
  String get dateFormatRelative => 'How long ago (5 years ago)';

  @override
  String get datePatternFull => 'd MMMM y';

  @override
  String get datePatternWeekday => 'EEEE, d MMMM y';

  @override
  String get datePatternNumeric => 'dd/MM/y';

  @override
  String get dateToday => 'Today';

  @override
  String get dateFallbackToFile => 'Use the file date if there is no EXIF date';

  @override
  String get dateFallbackToFileSubtitle =>
      'Otherwise photos without a recorded date show no date';

  @override
  String get showCaption => 'Show captions';

  @override
  String get showCaptionSubtitle =>
      'From a .txt file with the same name next to the photo';

  @override
  String dateDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: 'Yesterday',
    );
    return '$_temp0';
  }

  @override
  String dateMonthsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months ago',
      one: '1 month ago',
    );
    return '$_temp0';
  }

  @override
  String dateYearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years ago',
      one: '1 year ago',
    );
    return '$_temp0';
  }

  @override
  String get quickSettings => 'Quick settings';

  @override
  String get allSettings => 'All settings';

  @override
  String get details => 'Details';

  @override
  String get quickLayout => 'Layout';

  @override
  String get quickPhotoInfo => 'Photo info';

  @override
  String get quickClock => 'Clock';

  @override
  String get quickNightOff => 'Turn off at night';

  @override
  String get stateOn => 'On';

  @override
  String get stateOff => 'Off';

  @override
  String get photoInfoModeDate => 'Date';

  @override
  String get photoInfoModeCaption => 'Caption';

  @override
  String get photoInfoModeBoth => 'Date + caption';

  @override
  String get layoutShortFit => 'Whole photo';

  @override
  String get layoutShortFill => 'Fill screen';

  @override
  String get layoutShortSmart => 'Smart fill';

  @override
  String get overlayFont => 'Font';

  @override
  String get fontDefault => 'Standard';

  @override
  String get fontScript => 'Script (Rouge Script)';

  @override
  String get fontSerif => 'Serif (Playfair Display)';

  @override
  String get fontHandwritten => 'Handwriting (Caveat)';

  @override
  String get fontRounded => 'Rounded (Quicksand)';

  @override
  String get fontGeometric => 'Geometric (Montserrat)';

  @override
  String get fontModern => 'Modern (Inter)';

  @override
  String get lineOrder => 'Order';

  @override
  String get lineOrderHint => 'Top to bottom. Use the arrows to move a line.';

  @override
  String get lineDate => 'Date';

  @override
  String get linePlace => 'Place';

  @override
  String get moveUp => 'Move up';

  @override
  String get moveDown => 'Move down';

  @override
  String get sectionPhotoSourceSummary => 'Where the photos come from';

  @override
  String get sectionAndroidSummary =>
      'Wi-Fi, start on boot, updates, restart, other apps';

  @override
  String get otherApps => 'Other apps';

  @override
  String get otherAppsWarning =>
      'Opening one of these apps leaves the photo frame app. There is no way back to it from the frame itself, so the frame may need to be restarted (unplug it and plug it back in) to show photos again.';

  @override
  String get openTailscale => 'Open Tailscale';

  @override
  String get openSyncthing => 'Open Syncthing';

  @override
  String get openAndroidSettings => 'Open Android Settings';

  @override
  String get leaveAppTitle => 'Leave the photo frame?';

  @override
  String get openApp => 'Open';

  @override
  String get openAppFailed => 'Could not open the app';

  @override
  String get sectionWifi => 'Wi-Fi';

  @override
  String get wifiConnected => 'Connected';

  @override
  String get wifiNotConnected => 'Not connected';

  @override
  String get wifiOff => 'Wi-Fi is switched off.';

  @override
  String get wifiNameHidden =>
      'Android doesn\'t tell this app the network\'s name.';

  @override
  String get wifiChecking => 'Checking…';

  @override
  String get wifiUnknown => 'The Wi-Fi status couldn\'t be read.';

  @override
  String get openWifiSettings => 'Open Wi-Fi settings';

  @override
  String get deviceAdminActiveInfo =>
      'It lets the screen switch fully off at night.';

  @override
  String get captionText => 'Caption';

  @override
  String get dateText => 'Date and place';

  @override
  String get preview => 'Preview';

  @override
  String get previewPlace => 'Melbourne';

  @override
  String get previewCaption => 'Christmas at the beach';

  @override
  String get previewNothing => 'Nothing is shown';

  @override
  String get sizeXSmall => 'XS';

  @override
  String get sizeSmall => 'S';

  @override
  String get sizeMedium => 'M';

  @override
  String get sizeLarge => 'L';

  @override
  String get sizeXLarge => 'XL';

  @override
  String get textBold => 'Bold';

  @override
  String get textItalic => 'Italic';

  @override
  String get textUnderline => 'Underline';

  @override
  String get brightness => 'Brightness';

  @override
  String get brightnessAuto => 'Auto';

  @override
  String get brightnessHint =>
      'Brightness while the photos show. Auto follows the frame\'s own brightness setting.';

  @override
  String get photoOrder => 'Photo order';

  @override
  String get photoOrderSmartShuffle => 'Smart shuffle';

  @override
  String get photoOrderShuffle => 'Shuffle';

  @override
  String get photoOrderDate => 'Date taken';

  @override
  String get photoOrderName => 'File name';

  @override
  String get photoOrderAdded => 'Date added';

  @override
  String get photoOrderLocation => 'Place';

  @override
  String get photoOrderSmartShuffleHint =>
      'Random, and every photo is shown once before any repeats. Newer photos tend to come first.';

  @override
  String get photoOrderShuffleHint =>
      'Completely random. Some photos may repeat before others have been shown.';

  @override
  String get photoOrderDateHint =>
      'By the date each photo was taken (the file\'s date if the photo has none).';

  @override
  String get photoOrderNameHint =>
      'By file name, with numbers in order (IMG_2 before IMG_10).';

  @override
  String get photoOrderAddedHint => 'By when each photo arrived in the folder.';

  @override
  String get photoOrderLocationHint =>
      'Photos from the same place together, by the place\'s distance from the frame. Photos without a location come last.';

  @override
  String get orderOldestFirst => 'Oldest first';

  @override
  String get orderNewestFirst => 'Newest first';

  @override
  String get orderAToZ => 'A → Z';

  @override
  String get orderZToA => 'Z → A';

  @override
  String get orderNearestFirst => 'Nearest first';

  @override
  String get orderFurthestFirst => 'Furthest first';

  @override
  String get frameLocation => 'Frame location (from its internet connection)';

  @override
  String get frameLocationFinding => 'Looking it up…';

  @override
  String get frameLocationUnknown =>
      'Couldn\'t be found, so places are grouped but in no particular order.';

  @override
  String get frameLocationRetry => 'Look up again';

  @override
  String get startOnBootBySystem =>
      'On: this app is the frame\'s Home app, so Android opens it at start-up. This switch isn\'t needed.';

  @override
  String get keepAppRunningBySystem =>
      'On: Android reopens the Home app straight away if it closes. This switch isn\'t needed.';

  @override
  String get setByAndroid => 'Set by Android';

  @override
  String get sectionDevice => 'Device';

  @override
  String get restartApp => 'Restart the app';

  @override
  String get restartAppSubtitle =>
      'Closes the photo frame app and opens it again.';

  @override
  String get restartAppConfirm => 'Restart the photo frame app now?';

  @override
  String get restartAction => 'Restart';

  @override
  String get rebootDevice => 'Reboot the frame';

  @override
  String get rebootDeviceSubtitle =>
      'Restarts the whole device. The photos are back in a minute or two.';

  @override
  String get rebootDeviceConfirm =>
      'Reboot the frame now? The screen goes dark for a minute or two.';

  @override
  String get rebootAction => 'Reboot';

  @override
  String get rebootDeviceUnavailable =>
      'Android doesn\'t let this app reboot the device (it needs to be the device owner, or root).';

  @override
  String get rebootFailed => 'The frame couldn\'t be rebooted.';
}
