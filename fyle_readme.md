<div align="center">
  <h1>Fyle</h1>
  <p><strong>Minimalist, offline-first Android File Manager with built-in Wi-Fi PC Bridge, Private Vault, and native media viewers.</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Version-1.0.0-7C5CFF?style=for-the-badge" alt="Version 1.0.0" />
    <img src="https://img.shields.io/badge/Platform-Android%20(arm64--v8a)-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Android arm64-v8a" />
    <img src="https://img.shields.io/badge/Built%20With-Flutter%20%2B%20Kotlin-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter + Kotlin" />
    <img src="https://img.shields.io/badge/Plugins-Zero%20Third--Party-10B981?style=for-the-badge" alt="Zero Third-Party Plugins" />
    <img src="https://img.shields.io/badge/License-GPL--3.0-E11D48?style=for-the-badge" alt="GPL-3.0 License" />
  </p>
</div>

---

## Screenshots

<p align="center">
  <img src="screenshots/home.jpg" width="260" alt="Fyle Home Screen" />
  &nbsp;&nbsp;
  <img src="screenshots/my_files.jpg" width="260" alt="Fyle My Files Screen" />
  &nbsp;&nbsp;
  <img src="screenshots/tools.jpg" width="260" alt="Fyle Tools Screen" />
</p>

---

## Highlights

- **Zero Bloat, Zero Third-Party Plugins:** Built purely with Flutter and native Android/Kotlin APIs (`MethodChannel`, `MediaStore`, `StatFs`, `FileProvider`, `MediaPlayer`, `BiometricPrompt`, `java.util.zip`) for a lean ~18.8 MB signed APK and instant cold start.
- **120Hz Fluid UI:** Edge-to-edge full-screen layout, automatic **System / AMOLED Dark / Light** themes, continuous **press-and-hold slide floating dock**, spring physics, and subtle haptic feedback.
- **Complete File Explorer:** Clickable breadcrumbs, List/Grid view toggle, instant local & global search, long-press multi-select action bar, floating clipboard pill (`Copy` / `Move`), and built-in **ZIP compress & extract** with Zip-Slip protection.
- **Built-in Default Media Viewers:**
  - **Photo Viewer:** Full-screen AMOLED viewer with swipe gallery, pinch-to-zoom, and swipe-down to dismiss.
  - **Video Player:** Hardware-accelerated native playback with `±10s` double-tap seek, playback speed controls, and orientation toggle.
  - **Audio Player:** Native audio playback with embedded album art, seek bar, and track controls.
  - System **`Open With`** is always available in one tap.
- **Wi-Fi PC Bridge:** Local HTTP server with an embedded dark drag-and-drop web UI, live photo/video thumbnails, real-time upload & download progress (`MB/s`), Phone-to-PC Quick Share queue, foreground service notification, and optional 4-digit PIN lock.
- **Built-in Power Tools:**
  - **Storage Analyzer:** Fast background Isolate scanner for Large Files, 2-pass SHA-256 exact Duplicates, and safe Empty Folders cleanup.
  - **Private Vault:** Salted SHA-256 PIN + Biometric lock, hidden app-private storage invisible to Gallery, and instant auto-lock on background.
  - **Recycle Bin:** Safe soft-delete with 1-tap restore and 30-day auto-cleanup.
  - **APK Extractor:** Export or share installed apps cleanly as `.apk` files.
- **In-App Updates:** Automatic GitHub Releases check with direct in-app APK download and native install.

---

## Download

Download the latest signed `arm64-v8a` release APK (`Fyle-v1.0.0-arm64-v8a.apk`) from the [**Releases**](https://github.com/IconicAashu/Fyle/releases/latest) page.

---

## Build From Source

### Prerequisites
- Flutter SDK (stable) & Dart
- Android SDK (`minSdk 24`, `arm64-v8a`)

### Steps
```bash
git clone https://github.com/IconicAashu/Fyle.git
cd Fyle
flutter pub get
```

- **Debug APK:**
  ```bash
  flutter build apk --debug
  ```

- **Signed Release APK:**
  1. Copy `android/key.properties.example` to `android/key.properties` and fill in your keystore credentials.
  2. Build the release APK:
     ```bash
     flutter build apk --release --target-platform android-arm64
     ```

---

## Developer

**Aashu Kumar** — Creator & Developer of Fyle

- **GitHub:** [IconicAashu](https://github.com/IconicAashu)
- **Telegram:** [t.me/VCDevlopement](https://t.me/VCDevlopement)
- **Email:** [Aashu@hilmail.co](mailto:Aashu@hilmail.co)

---

## License

This project is licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see the [LICENSE](LICENSE) file for details.