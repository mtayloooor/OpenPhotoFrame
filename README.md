# OpenPhotoFrame

> **This is a fork** of [micw/OpenPhotoFrame](https://github.com/micw/OpenPhotoFrame) for one family photo frame.
> See [What this fork adds](#-what-this-fork-adds) for everything that differs from the original. Its releases are
> signed with this fork's own key and its self-updater checks **this** repo's releases, so it can't update from (or be
> updated by) the original app. Upstream is merged in by hand.

<p align="center">
  <img src="assets/icon.png" alt="OpenPhotoFrame Icon" width="128" height="128">
</p>

**Turn your old Android tablet into a beautiful digital photo frame.**

OpenPhotoFrame is a free, open-source slideshow app that syncs photos from your private cloud (Nextcloud) or local storage. No ads, no subscriptions, no nag screens – just your photos.

## 🍴 What this fork adds

Everything below is in this fork only (version 1.13.0 onwards; the original was at 1.12.1 when it was forked in
December 2026). Per-release notes are in [`fastlane/metadata/android/en-US/changelogs/`](fastlane/metadata/android/en-US/changelogs/).

### New features

**Slideshow**
- **Photo layout:** *Whole photo* (as before, with blurred or black borders), *Fill screen* (crops the edges), or
  *Fill when the shape matches* (fills when the photo's shape is close to the screen's, otherwise shows it whole).
- **Photo order** (1.23.0): *Smart shuffle* (the default: random, every photo
  once before any repeats, newer ones tending to come first; up to 1.24.1 it could repeat photos early), *Shuffle*
  (plain random), *Date taken*, *File name* (numbers in order: IMG_2 before IMG_10), *Date added*, or
  *Place* (photos taken within 25 km grouped, places nearest or furthest from the frame first). Each sequential
  order has a direction. The frame's own location for *Place* is looked up from its internet connection (ipwho.is,
  else ipapi.co, at most once a day and only while *Place* is chosen). The place in the order survives restarts.
- **Slide duration** from 1 minute to 12 hours, or *Stay on one photo* (changes only on a swipe).
- **Screen brightness** setting, with a slider in Quick settings (*Auto* follows the device's own brightness).

**Photo information overlay**
- **Captions** from a text file next to the photo (`photo.txt`, or `photo.jpg.txt`).
- **Date styles:** 25 December 2024, Wednesday 25 December 2024, December 2024, 2024, 25/12/2024, or "5 years ago",
  with an optional fallback to the file date when a photo has no EXIF date.
- **Fonts:** Standard, Script, Serif, Handwriting, Rounded, Geometric and Modern (all bundled, OFL).
- **Per-line text style:** size (XS–XL), bold, italic and underline for the caption and the date separately.
- **Line order:** choose the order of the caption, date and place lines.
- **Live preview** of the overlay on the Photo information settings page.

**Settings**
- **Quick settings** at the top: brightness, plus one-tap tiles for photo layout, photo info, clock, turning off at
  night and gestures, each with a *Details* link.
- **A page per section** (Slideshow, Clock, Photo information, Photo source, Display schedule, Android, Drawings).
- **Saved as they change** (about half a second after each change), so the frame always matches what Settings shows.
- **Open other apps** from the Android page: Tailscale, Syncthing and Android's Settings, after a warning.
- **Wi-Fi status** (1.24.0) on the Android page: whether the frame is connected and to which network. When it isn't,
  a button opens Android's Wi-Fi settings.
- **Device actions** (1.23.0): *Restart the app* and *Reboot the frame* (as device owner, or with root).
- **Start on boot / Keep app running follow Android** (1.23.0): when the app is the default Home app, Android already
  starts it at boot and reopens it if it closes, so both switches show as on and greyed out, marked *Set by Android*.

**Drawings** (optional; only active when a `drawings.json` pointing at a drawings server is in the app's data folder)
- Tap the photo to draw over it, or on a blank page in one of 12 colours, and send it to another frame through the
  server. Drawings that arrive play back stroke by stroke in a loop with a chime, take reactions and a *Seen* button,
  and come back as a slide every few photos until seen. A history lists every drawing both ways. Without
  `drawings.json`, taps work as in the original.

### Changed from the original

- **Dates come from the photo's EXIF.** For device photos the original used MediaStore's create date, which on some
  devices (seen on Android 8) is the date the file was indexed, so every photo showed the same date.
- **Self-updates come from this fork's GitHub releases**, signed with this fork's key. A push to `master` with a new
  `pubspec.yaml` version is released by GitHub Actions; any other push builds a side-by-side test APK
  (`io.github.micw.openphotoframe.sidebyside`) in the *dev-latest* pre-release.
- **Gestures:** with drawings set up, a tap draws and a long press opens Settings.
- **Keep-alive** no longer pulls the slideshow back over Android's Settings (or another app) a few seconds after
  leaving it.

### Fixes

- (1.24.2) *Check now* said "You're up to date" whenever a check failed, found the newest release still uploading, or couldn't
  start because another was running. It now says which. Checks also have time limits: before, one stalled connection
  could block every later check until the app restarted.
- (1.24.1) With *Device photos*, photos added, removed or changed while the app was running only showed after a restart; they
  now join (or leave) the slideshow within a few seconds, without disturbing the photo on screen.
- Opening Settings while Device Admin was missing switched *native screen off* off for good; it's now kept, and the
  screen dims instead until Device Admin is back.
- Two settings saves at the same moment could fail; saves now run one at a time.
- Captions switched on show on the current photo straight away.
- The first photo after a start was skipped (two were picked and only the second shown).

## ✨ Features

- **🖼️ Beautiful Slideshow** – Smooth crossfade transitions between your photos
- **☁️ Nextcloud Sync** – Sync photos from a Nextcloud public share link (WebDAV)
- **📁 Local First** – Works offline, photos are cached locally
- **⚙️ Simple Settings** – Configure slide duration, transition speed, and sync interval
- **🌙 Always On** – Designed to run 24/7 as a dedicated photo frame
- **🔒 Privacy First** – Your photos stay on your server, no third-party cloud required

## 🚀 Why OpenPhotoFrame?

Existing apps like *Fotoo* or *PhotoCloud Frame Slideshow* are either:
- Riddled with **ads and nag screens**
- Require **paid subscriptions** for basic features
- Force you to use **public cloud services** (Google Photos, etc.)

OpenPhotoFrame is different:
- ✅ **100% Free & Open Source** (GPLv3)
- ✅ **No ads, no in-app purchases, no tracking**
- ✅ **Works with your self-hosted Nextcloud**
- ✅ **Simple & focused** – does one thing well (KISS principle)

## 📦 Installation

### Android
*Coming soon to F-Droid*

For now, build from source (see Development section).

### Linux (for Development/Testing)
```bash
flutter run -d linux
```

## 🔄 Automatic Updates

OpenPhotoFrame can update itself from GitHub releases. It is **opt-in** and **off by default** — enable it at the bottom of **Settings → Automatic updates**. This is only for installs from GitHub; if you installed via F-Droid, leave it off and update through F-Droid instead.

When enabled, the app checks the latest GitHub release roughly every 8 hours:

- **Default:** when a newer version is found you get a prompt to *Skip* or *Download & install*. Android then shows its install confirmation (you may need to allow "Install unknown apps" once).
- **Silent:** if the app is the device's **Device Owner**, updates download and install silently in the background with no prompt — ideal for a wall-mounted frame you never touch.

### Silent updates via Device Owner

Device Owner is Android's device-management mode. It is what lets the app install updates without any confirmation dialog. It can only be set on a device with **no accounts** (e.g. right after a factory reset), via ADB:

```bash
adb shell dpm set-device-owner io.github.micw.openphotoframe/.ScreenAdminReceiver
```

Then enable **Settings → Automatic updates → Install without confirmation**. To remove it again later:

```bash
adb shell dpm remove-active-admin io.github.micw.openphotoframe/.ScreenAdminReceiver
```

> Updates only install over an existing app when signed with the same key. In the original project the GitHub APKs match the F-Droid signing key; **this fork's releases use the fork's own key**, so they can only update an install of this fork.

## 🛠️ Development

### Requirements
- Flutter SDK (3.x)
- Dart SDK

### Build & Run
```bash
# Clone the repository
git clone https://github.com/micw/OpenPhotoFrame.git
cd OpenPhotoFrame

# Get dependencies
flutter pub get

# Run on Linux (fast iteration)
flutter run -d linux

# Run on connected Android device
flutter run -d <device-id>
```

### Updating the App Icon
To update the app icon, replace `assets/icon.png` with your new icon (recommended: 1024x1024 PNG), then run:
```bash
dart run flutter_launcher_icons
cp assets/icon.png fastlane/metadata/android/en-US/images/icon.png
```
This generates icons for all platforms (Android, iOS, Web, Windows, macOS, Linux) and updates the F-Droid metadata.

### Architecture
The app follows a **Local First** architecture with clean separation of concerns:

- **Player (UI)** – Displays photos from a local directory with smooth transitions
- **Syncer (Service)** – Downloads photos from cloud sources in the background
- **Repository Pattern** – Abstracts storage access
- **Strategy Pattern** – Swappable playlist algorithms (random, weighted freshness)

## ⚙️ Configuration

Tap the center of the screen during slideshow to open settings:

| Setting | Description |
|---------|-------------|
| Slide Duration | How long each photo is shown (1-15 min) |
| Transition Duration | Crossfade animation speed (0.5-5 sec) |
| Sync Source | None or Nextcloud public share link |
| Sync Interval | Auto-sync frequency (disabled, or 5-60 min) |
| Delete Orphaned Files | Remove local photos deleted from server |

### 💡 Tip: Enter URL via ADB

If typing the Nextcloud URL on a tablet is cumbersome, you can paste it via ADB:

```bash
# Focus the URL input field on the tablet, then run:
adb shell input text 'https://cloud.example.com/s/YOUR_SHARE_TOKEN'
```

### 💡 Tip: Disable Lock Screen via ADB

Some Android devices (especially Huawei with EMUI) don't allow disabling the lock screen in the settings UI. You can disable it via ADB:

```bash
adb shell locksettings set-disabled true
```

## 🤝 Contributing

Contributions are welcome! Please read [CONTRIBUTING.md](CONTRIBUTING.md) before submitting a pull request.

## 📄 License

This project is licensed under the **GNU General Public License v3.0**.

See the [LICENSE](LICENSE) file for details.
