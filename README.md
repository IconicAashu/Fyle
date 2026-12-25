# Fyle

Minimalist, offline-first Android file manager built with **Flutter** and native **Kotlin** — zero extra third-party plugins, 120Hz fluidity, and automatic Light / Dark AMOLED parity.

- **Package:** `com.iconicaashu.fyle`
- **Version:** `1.0.0` (`versionCode: 1`)
- **Target:** Android 7.0+ (`minSdk 24`), `arm64-v8a`
- **License:** [GNU General Public License v3.0](LICENSE)

## Features

- **Overview:** Clean header, bold Hero Storage Card (donut ring, Used/Free pill chips, quick tap to Storage Analyzer), balanced Category grid (Docs, Images, Videos, Audio, APKs, Archives), and Recent files.
- **Browse (`My Files`):** Instant search (current folder or global), sort/filter, list & grid views, theme-matched purple 2-tone folders, auto-hiding `+` FAB on scroll, multi-select copy/move/ZIP/delete, and Recycle Bin support.
- **Floating Dock:** Translucent 3-tab glass dock (`Overview`, `Browse`, `Tools`) with tap and continuous press-and-hold slide scrubbing with haptic ticks.
- **Built-in Media Viewers (Zero Extra Plugins):**
  - **Photo Viewer:** Full-screen AMOLED gallery with swipe navigation, pinch/double-tap zoom, vertical drag-to-dismiss, resolution readout, Share, Info, Delete/Trash, and Open With.
  - **Video Player:** Hardware-accelerated Android `MediaPlayer` + Flutter `SurfaceTexture` with auto-hiding controls, double-tap `±10s` seek, speed cycle (`0.5x–2.0x`), mute, rotation toggle, and Open With.
  - **Audio Player:** Native `MediaPlayer` + `MediaMetadataRetriever` modal sheet with embedded album art, seek bar, prev/next/`±10s`, loop toggle, Share, and Open With.
- **Tools:**
  - **Wi-Fi PC Bridge:** Local HTTP server with foreground service, optional 4-digit PIN lock, Phone-to-PC **Quick Share Queue**, live thumbnails (`/api/thumb`), and upgraded PC Web UI with streamed upload/download progress and speed readouts.
  - **Storage Analyzer:** Scans large files, exact SHA-256 duplicates, and empty folders.
  - **Private Vault:** App-private hidden storage protected by salted SHA-256 PIN and biometric/device credential unlock with auto-lock on background.
  - **Recycle Bin:** Soft-delete to app-private `filesDir/trash/` with JSON manifest, restore to original path, empty bin, and 30-day auto-purge.
  - **APK Extractor:** Native `PackageManager` listing of user-installed apps with real icons, search, 1-tap extract to `Download/Fyle APKs/`, and share via `FileProvider`.
- **In-App Updates & Settings:** Theme selector (System / AMOLED / Light), haptics toggle, hidden files toggle, thumbnail cache cleaner, and GitHub Releases update checker.

## Architecture

Fyle uses a layered Flutter + Kotlin architecture with zero third-party pub plugins (only `flutter` and `material_ui`):

```text
lib/
  app/                 App bootstrap & lifecycle (auto-lock, theme mode)
  data/
    repositories/      Storage & permission repositories
    services/          File system, Trash, Vault, ZIP, Updater, Wi-Fi Bridge, Thumbnails, Native channel
  domain/models/       Immutable models (FileEntry, TrashItem, InstalledAppInfo, TransferItem, ...)
  state/               ChangeNotifier controllers
  ui/
    core/              Theme, palette, physics, route transitions, FloatingDock, icons, thumbnails
    features/          Onboarding, Overview, Browse, Tools, Viewers, Settings, Shell
android/app/src/main/kotlin/com/iconicaashu/fyle/
  MainActivity.kt          Edge-to-edge window, high refresh rate mode selection
  FyleNativeChannel.kt     MediaStore, StatFs, thumbnails, ZIP, biometric, APK extractor, MediaPlayer
  WifiBridgeService.kt     Foreground notification service for Wi-Fi PC Bridge
```

## Build from Source

### Prerequisites

- Flutter SDK compatible with `^3.14.0`
- Android SDK (`minSdk 24`, Java 17)

### Debug Build

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

### Signed Release Build (`arm64-v8a`)

1. Generate your own keystore (never commit it):
   ```bash
   keytool -genkeypair -v -keystore android/app/fyle-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias fyle
   ```
2. Copy the example signing config and fill in your credentials:
   ```bash
   cp android/key.properties.example android/key.properties
   ```
   If `android/key.properties` is absent, Gradle automatically falls back to debug signing so contributors can build cleanly without a private keystore.
3. Build the release APK:
   ```bash
   flutter build apk --release --target-platform android-arm64
   ```

## Developer

**Aashu Kumar** — Creator & Developer of Fyle

- GitHub: [@IconicAashu](https://github.com/IconicAashu)
- Repository: [IconicAashu/Fyle](https://github.com/IconicAashu/Fyle)
- Telegram: [t.me/VCDevlopement](https://t.me/VCDevlopement)
- Email: [Aashu@hilmail.co](mailto:Aashu@hilmail.co)
