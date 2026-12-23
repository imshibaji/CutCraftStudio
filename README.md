# VideoEditsPro

**Version:** `1.3.6+118`  
**Repository:** `https://github.com/imshibaji/VideoEditsPro`  
**Theme:** Studio Teal / Emerald Dark UI  
**Targets:** Android • iOS • Web (Chrome / Edge) • macOS • Windows • Linux

VideoEditsPro is a cross-platform Flutter video editor powered by native **Media3 `1.9.2` (Android)**, **AVFoundation (iOS)**, and **HTML5 Canvas + Web Audio API (Web)** compositing engines.

---

## Complete Feature List

### 1. Multi-Track Timeline & Layer Management
- **Track Naming System:** `V1` (base video), `A1` (base audio), `T2/T3+` (combined video+audio overlays), `V2/V3+` (video-only/image/detached overlays), `A2/A3+` (additional audio tracks).
- **Split, Trim, Delete, Move & Swap:** Non-destructive cut at playhead, drag handles, shift clips across tracks (`T1 → T2/T3+`), and one-tap **Flip** swap between `T1` and overlay tracks.
- **10-Hour Timeline Freedom:** Unrestricted horizontal placement/movement across long timelines (`maxTimelineMs = 36000000`).
- **Track Controls:** Lock icon (prevent accidental cuts/edits), Visibility toggle (video tracks), and instant **Speaker Mute** button on `A1` and every `A2+` audio track.
- **Smooth Mobile Playback:** Throttled playhead rebuilds (~25–30 FPS), coalesced overlay video seeks, and cached DSP sync for stutter-free frame monitoring.

### 2. Video Effects, Color Grading & Transitions
- **Color Presets & Manual Controls:** Vivid, Cinema, B&W/Mono, Warm, Cool, Vintage, Sepia, Cyberpunk, Fade, Keep Red/Green/Blue, plus brightness, contrast, and saturation sliders.
- **Per-Section FX:** Apply Video FX independently to `V1` clips and individual `T2+`/`V2+` overlay sections.
- **Transitions:** Drag/apply Cross Fade, Slide Left/Right, Zoom In, Flash White, and Wipe between clips.
- **Masks, Text & Keyframes:** Shape masking editor, movable/trimmable text overlays, scale/pan/opacity controls, and pinch/zoom timeline inspection.

### 3. True Speed-Independent Audio DSP & Smart Cut
- **Web Audio DSP Engine (`web/audio_dsp.js`):** Real-time dual-tap granular pitch shifting (formant-compensated, **never** speeds up audio when pitch changes), 5-band EQ (`60Hz`–`14kHz`), Echo, Reverb, Ring Modulation, Compressor, and Noise Gate.
- **Voice Presets:** Studio, Voice Boost, Deep Bass, Radio, Chipmunk, Male, Female, Baby, Helium, Robot, Alien, Monster, Cave.
- **Per-Track Audio FX:** Apply full Audio DSP independently on `A1`, `A2+`, and detached/overlay audio tracks.
- **Live Speech-to-Text (`Web Speech API`):** Scan audio into timestamped SRT text inside **Smart Cut — Offline Whisper Words** (Bengali `bn-IN`, English `en-US` / `en-IN`, Hindi `hi-IN`), copy transcript, paste JSON/SRT/VTT, and auto-detect filler words to remove.
- **Silence Detector:** Find and bulk-cut dead air / silence sections.

### 4. Export Engine (`144p → 4K UHD`)
- **Custom or Auto File Naming:** Optional **File Name** input in the Export Sheet; leave empty to save automatically as **`VDP_<number>.mp4`**.
- **Resolution & Codecs:** `144p` to `2160p (4K)`, `24 / 30 / 60 FPS` (hardware capability guarded), `H.264` & `H.265 (HEVC)`.
- **Background Export Bar:** Keep navigating the app while rendering completes, with live progress and direct download/open/share.

### 5. Cache Manager & Auto-Update System
- **One-Tap Clear Cache Button:** Available in both **HomeScreen** and **EditorScreen** AppBars. Safely clears Android internal/external cache, temp/APK files, and RAM thumbnail/waveform caches while preserving saved projects and gallery videos.
- **GitHub Releases Auto-Update:** Checks `https://github.com/imshibaji/VideoEditsPro/releases/latest` on app launch and every `15 minutes`.
  - **Android:** Downloads APK to app cache and launches native `FileProvider` installer (`REQUEST_INSTALL_PACKAGES`).
  - **Windows / macOS / Linux:** Downloads archive, runs a detached updater script to replace the app in place, and relaunches automatically.
  - **Web:** Fetches latest release via `web/auto_update.js`, clears stale Service Worker caches, and performs a version-busted reload.
  - **iOS:** Displays update notice with release link (iOS OS policy blocks silent self-install).

---

## Prerequisites

| Platform / Tool | Required Version / Component |
| :--- | :--- |
| **Flutter SDK** | `3.24+` (Dart `3.5+`, stable channel) |
| **Android** | JDK `21` (CI), Gradle bytecode `JVM_17`, Android SDK `API 34+`, `minSdk = 24`, Media3 `1.9.2` |
| **iOS / macOS** | macOS with Xcode `15+`, CocoaPods (`sudo gem install cocoapods`) |
| **Windows** | Visual Studio 2022 with **Desktop development with C++** |
| **Linux** | `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev`, `liblzma-dev` |
| **Web** | Google Chrome or Microsoft Edge (recommended for Web Speech API & Web Audio DSP) |

Verify your environment:
```bash
flutter doctor -v
```

---

## Download, Setup & Local Launch

### Step 1: Clone or Extract Source Code
```bash
git clone https://github.com/imshibaji/VideoEditsPro.git
cd VideoEditsPro
```
*(Or extract the downloaded `VideoEditsPro_v1.3.6.zip` archive and `cd` into the project directory.)*

### Step 2: Install Dependencies
```bash
flutter pub get
```

### Step 3: Run Static Checks & Tests
```bash
flutter analyze
flutter test
```

### Step 4: Launch & Test Per Platform

#### Web (Chrome / Edge)
```bash
flutter run -d chrome
```
> **Tip:** To test Web Audio DSP and Speech-to-Text locally, always use Chrome/Edge on `localhost` (HTTPS or `localhost` is required for microphone/Web Speech permissions).

#### Android (Emulator or Physical Phone)
```bash
flutter devices
flutter run -d <android-device-id>
```
> First-time APK auto-install test requires enabling **Install unknown apps** for VideoEditsPro once when prompted by Android.

#### iOS (macOS only)
```bash
cd ios && pod install && cd ..
flutter run -d <ios-device-id>
```

#### Desktop (macOS / Windows / Linux)
```bash
flutter run -d macos
flutter run -d windows
flutter run -d linux
```

---

## Multi-Platform Production Builds

### Android (APK & App Bundle)
```bash
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk

flutter build appbundle --release
# Output: build/app/outputs/bundle/release/app-release.aab
```

### Web
```bash
flutter build web --release
# Output: build/web/
```

### macOS
```bash
flutter build macos --release
# Output: build/macos/Build/Products/Release/VideoEditsPro.app
```

### Windows
```bash
flutter build windows --release
# Output: build/windows/x64/runner/Release/
```

### Linux
```bash
flutter build linux --release
# Output: build/linux/x64/release/bundle/
```

### iOS (Unsigned CI Archive)
```bash
flutter build ios --release --no-codesign
```

---

## Automated GitHub Actions Releases

Pushing a semantic version tag (`v1.3.6`, `v1.3.6`, etc.) triggers `.github/workflows/multiplatform-release.yml`, which builds and attaches all platform artifacts to GitHub Releases:

- `VideoEditsPro-android.apk` & `VideoEditsPro-android.aab`
- `VideoEditsPro-web.zip`
- `VideoEditsPro-macos.zip`
- `VideoEditsPro-windows.zip`
- `VideoEditsPro-linux.tar.gz`
- `VideoEditsPro-ios-unsigned.zip`

```bash
git add .
git commit -m "Release v1.3.6"
git tag v1.3.6
git push origin main --tags
```

---

## Documentation Index

- **`DEVELOPER_GUIDE.md`** — Full 143-file project map, architecture invariants, key code contracts, and manual bug-fix runbook.
- **`USER_MANUAL.md`** — Complete step-by-step end-user guide (in Bengali) for every feature.
