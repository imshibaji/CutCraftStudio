# CutCraft (`v1.2.73+79`)

একই **Flutter কোডবেস** দিয়ে **Android, iOS, Web, macOS, Windows, এবং Linux**-এ চালানোর উপযোগী একটি ক্রস-প্ল্যাটফর্ম মাল্টি-ট্র্যাক ভিডিও এডিটর অ্যাপ। এতে রয়েছে **InShot/CapCut-স্টাইল সেন্টার-ফিক্সড প্লেহেড টাইমলাইন**, **Filmora-স্টাইল মিররড অডিও ওয়েভফর্ম**, **অফলাইন Whisper + Sound/Noise Smart Cut**, **Silence Detector**, **Keyframed Blur/Pixelate/Hide Mask**, **Clownfish-স্টাইল Voice Changer Presets (কাস্টম প্রিসেটসহ)**, এবং **`144p → 4K`** হার্ডওয়্যার ও ওয়েব এক্সপোর্ট ইঞ্জিন (Android **Jetpack Media3 1.9.2** + iOS **AVFoundation / VideoToolbox** + Web **HTML5 Canvas / MediaRecorder**)।

- **Live Web App:** [https://imshibaji.github.io/CutCraftStudio/](https://imshibaji.github.io/CutCraftStudio/)
- **Source Repository:** [https://github.com/imshibaji/CutCraftStudio](https://github.com/imshibaji/CutCraftStudio)
- **GitHub Actions CI/CD:** [https://github.com/imshibaji/CutCraftStudio/actions](https://github.com/imshibaji/CutCraftStudio/actions)

### ডকুমেন্টেশন সূচি
- **`README.md`** — সম্পূর্ণ অ্যাপ সেটআপ গাইড, বিল্ড ও লঞ্চ, ভার্সন হিস্ট্রি এবং ডেভেলপড বাই।
- **`DEVELOPER_GUIDE.md`** — সম্পূর্ণ ফাইল স্ট্রাকচার, কোন ফাইলে কী কাজ, আন্তঃফাইল লিংক/আর্কিটেকচার এবং কোথায় কী কোড আপডেট করতে হবে।
- **`USER_MANUAL.md`** — অ্যাপের সব ফিচার ও প্রতিটি ফিচার ধাপে ধাপে ব্যবহারের সম্পূর্ণ ইউজার ম্যানুয়াল।

---

## ১. Prerequisites (প্রয়োজনীয় সফটওয়্যার)

| টুল / প্ল্যাটফর্ম | প্রয়োজনীয় ভার্সন / সেটআপ |
| :--- | :--- |
| **Flutter SDK** | `stable` চ্যানেল (Dart `>= 3.3.0 < 4.0.0`) |
| **IDE** | VS Code (Flutter & Dart এক্সটেনশনসহ) বা Android Studio |
| **Android Build** | **JDK 21** (CI/CD লিন্ট কম্প্যাটিবিলিটির জন্য), Android SDK (`minSdk = 24`), bytecode `JVM_17` |
| **iOS / macOS Build** | macOS + Xcode + CocoaPods |
| **Windows Build** | Visual Studio 2022 ("Desktop development with C++") |
| **Linux Build** | `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev` |
| **Web Build** | Google Chrome বা Microsoft Edge |

---

## ২. Complete App Setup Guide (শুরু থেকে শেষ)

### ধাপ ১: প্রজেক্ট ওপেন ও প্ল্যাটফর্ম ফোল্ডার জেনারেট
ZIP আনজিপ করে (বা রিপো ক্লোন করে) প্রজেক্ট ফোল্ডারে যান:

```bash
cd cutcraft_video_editor

# সব প্ল্যাটফর্ম সাপোর্ট সক্রিয় করুন
flutter config --enable-web --enable-macos-desktop --enable-windows-desktop --enable-linux-desktop

# যে প্ল্যাটফর্ম ফোল্ডারগুলো নেই (ios, macos, windows, linux) সেগুলো তৈরি করুন
# এটি আপনার lib/, android/, web/ বা কাস্টম Native কোড মুছবে না
flutter create --platforms=ios,macos,windows,linux --org com.shibaji.cutcraft .

# ডিপেন্ডেন্সি ইনস্টল করুন
flutter pub get
```

> **গুরুত্বপূর্ণ:** `pubspec.yaml`-এ কেবল ভেরিফায়েড প্যাকেজগুলো রাখা হয়েছে (`provider`, `image_picker`, `video_player`, `path_provider`, `shared_preferences`, `uuid`, `share_plus`)।

### ধাপ ২: Android সেটআপ যাচাই
- `android/app/build.gradle.kts`-এ আগে থেকেই সেট করা আছে:
  - `namespace = "com.shibaji.cutcraft.cutcraft_video_editor"`
  - `applicationId = "com.shibaji.cutcraft.cutcraft_video_editor"`
  - `minSdk = 24`
  - `media3Version = "1.9.2"` (`media3-common`, `media3-effect`, `media3-transformer`)
  - `lint { checkReleaseBuilds = false; abortOnError = false }`
- `android/build.gradle.kts`-এ থার্ড-পার্টি প্লাগইন লিন্ট ক্র্যাশ ঠেকাতে `subprojects`-এ `lintVital` টাস্ক বন্ধ রাখা হয়েছে।
- `android/app/src/main/kotlin/com/shibaji/cutcraft/cutcraft_video_editor/MainActivity.kt`-এ `VideoEnginePlugin` রেজিস্টার করা আছে।
- `android/app/src/main/AndroidManifest.xml`-এ `flutterEmbedding = 2`, `READ_MEDIA_VIDEO`, `WAKE_LOCK`, ও `FOREGROUND_SERVICE` পারমিশন দেওয়া আছে।

### ধাপ ৩: iOS ১-বারের সেটআপ (Xcode)
`flutter create` করার পর Xcode-এ `ios/Runner.xcworkspace` ওপেন করে:
1. বাম পাশের `Runner` ফোল্ডারে রাইট-ক্লিক → **Add Files to "Runner"** দিয়ে `ios/Runner/VideoEnginePlugin.swift` যুক্ত করুন।
2. `ios/Runner/Info.plist`-এ নিচের পারমিশনগুলো যোগ করুন:
   ```xml
   <key>NSPhotoLibraryUsageDescription</key>
   <string>Select videos to edit in CutCraft.</string>
   <key>NSCameraUsageDescription</key>
   <string>Record videos to edit in CutCraft.</string>
   <key>CFBundleDisplayName</key>
   <string>CutCraft</string>
   ```
*(GitHub Actions CI/CD-তে এই ধাপটি স্বয়ংক্রিয়ভাবে `xcodeproj` স্ক্রিপ্টের মাধ্যমে সম্পন্ন হয়।)*

### ধাপ ৪: ভেরিফাই, রান ও ডিবাগ
```bash
# স্ট্যাটিক অ্যানালাইসিস ও টেস্ট
flutter analyze --no-fatal-infos
flutter test

# সংযুক্ত ডিভাইস দেখুন
flutter devices

# যেকোনো প্ল্যাটফর্মে রান করুন
flutter run -d chrome         # Web
flutter run -d macos          # macOS Desktop
flutter run -d windows        # Windows Desktop
flutter run -d linux          # Linux Desktop
flutter run -d <android-id>   # Android ফোন/এমুলেটর
flutter run -d <ios-id>       # iOS সিমুলেটর/iPhone
```

- **Hot Reload / Restart:** `flutter run` চলাকালীন **`r`** (Hot Reload) বা **`R`** (Hot Restart) চাপুন।
- **Android Native Logs:**
  ```bash
  adb logcat | grep -E "CutCraft|VideoEngine|Transformer|AndroidRuntime"
  ```

### ধাপ ৫: ম্যানুয়াল রিলিজ বিল্ড
```bash
# Android APK ও Play Store AAB
flutter build apk --release
flutter build appbundle --release

# iOS (Xcode archive করার আগে)
flutter build ios --release --no-codesign

# Web
flutter build web --release

# Desktop
flutter build macos --release
flutter build windows --release
flutter build linux --release
```

### ধাপ ৬: স্বয়ংক্রিয় GitHub Actions CI/CD ও GitHub Pages ডিপ্লয়মেন্ট
`.github/workflows/multiplatform-release.yml` প্রতিটি `main`/`master` পুশ বা `v*` ট্যাগে স্বয়ংক্রিয়ভাবে:
1. `analyze_and_test` চালায়।
2. `pubspec.yaml` থেকে ভার্সন পড়ে **৬টি প্ল্যাটফর্ম** (Web, Android APK/AAB, iOS, macOS, Windows, Linux) প্যারালালি বিল্ড করে।
3. **Best-Effort GitHub Release** (`v<version>`, `latest`) পাবলিশ করে (`AutoUpdateService` এখান থেকেই আপডেট চেক করে)।
4. **GitHub Pages**-এ লাইভ ওয়েব অ্যাপ ডিপ্লয় করে (`<base href="/CutCraftStudio/">`, `.nojekyll`, `404.html` সহ)।

**ঐচ্ছিক Android Signing Secrets** (Repo → **Settings → Secrets and variables → Actions**):
- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_PASSWORD`
- `ANDROID_KEY_ALIAS`

---

## ৩. Version History (ধাপে ধাপে আপডেট তালিকা)

| Version | Date | Key Changes |
| :--- | :--- | :--- |
| **1.2.73+79** | 2026-12-22 | **Real Fix for Filter Preview (`T1`) & Live Voice Changer Pitch/Speed:** Fixed main `T1` canvas to use `_buildColorFilter(activeAdj)` instead of `activeAdj.toColorMatrix()`, upgraded `keep_red`/`keep_green`/`keep_blue` to true luminance-preserving selective color matrices (+ Chrome tint fallbacks), and wired all `AudioEffectType` voice presets (`male`, `female`, `baby`, `helium`, `monster`, `alien`, `robot`, `cave`) + `pitchSemitones` (`2^(st/12)`) into `_resolveEffectiveSpeed` for instant audible feedback. |
| **1.2.72+78** | 2026-12-22 | **Stability & Memory-Leak Cleanup Pass:** Fixed all 4 leaked `TextEditingController` instances in `lib/screens/editor/editor_sheets_overlays.dart` (converted `_showAddTextDialog` to `_AddTextOverlayDialog` `StatefulWidget` with `onSubmitted`, and added animation-safe `.whenComplete()` delayed disposal on Edit Text & Media sheets). Verified zero HIGH issues across all 61 Dart files. |
| **1.2.71+77** | 2026-12-22 | **Audio FX Live Preview, Pen Polygon & Circle Masks (0–100%), & Sepia/Selective Color Tones:** Added inline Play/Pause/-2s/+2s preview bar inside `_showAudioFxSheet`; added `MaskShape.circle`, `MaskShape.polygon` with interactive `_PenPolygonPad`, and 0–100% strength/opacity; fixed `mono`/`bw` filter match and added `sepia`, `cyberpunk`, `fade`, `keep_red`, `keep_green`, `keep_blue` presets. |
| **1.2.70+76** | 2026-12-22 | **Voice Preset Dialog Fix (`TextEditingController` disposed error):** Moved the custom voice preset input controller into `_SaveVoicePresetDialog` (`StatefulWidget`) so `dispose()` runs strictly after the dialog exit animation completes. |
| **1.2.69+75** | 2026-12-22 | **Chrome Compile Fix (`AudioEffectType` exhaustive switch):** Added all 8 new voice changer enum cases (`male`, `female`, `baby`, `helium`, `robot`, `alien`, `monster`, `cave`) to both `switch` blocks in `lib/screens/editor/editor_playback_sync.dart`. |
| **1.2.68+74** | 2026-12-22 | **Complete Documentation Overhaul:** Rewrote `README.md` (end-to-end setup guide, deduplicated full version history, Developed By), rebuilt `DEVELOPER_GUIDE.md` (complete 129-file map, dependencies, and modification guide), and created comprehensive **`USER_MANUAL.md`**. |
| **1.2.67+73** | 2026-12-22 | **Clownfish-Style Offline Voice Changer Presets:** Added `lib/services/voice_changer_service.dart` (10 built-in presets: `Original`, `Male Pitch`, `Female Pitch`, `Baby Voice`, `Helium`, `Robot`, `Alien`, `Monster`, `Cave`, `Radio`), `pitchSemitones` (`-12st..+12st`) & `modulationMix` (`0–100%`) in `AudioDspConfig`, and saveable/deletable **Custom Voice Presets** (`SharedPreferences`) inside Audio FX sheet. |
| **1.2.66+72** | 2026-12-22 | **On-Demand Offline Whisper Integration in Smart Cut:** Added `WhisperService` (`whisper_service.dart`, `_io.dart`, `_web.dart`) with quantized `whisper.cpp` GGML downloads (`tiny ~32MB`, `base ~60MB`, `small ~190MB`), custom word/filler chips, `transcribeWhisper` channel hook, and JSON/SRT/VTT parsing straight into `CutReviewPanel`. |
| **1.2.65+71** | 2026-12-22 | **Keyframed Blur / Pixelate / Hide Mask:** Zero-dependency `MaskOverlay` / `MaskKeyframe` models, `MaskOverlayLayer` (`BackdropFilter` Blur, Mosaic Pixelate, solid Hide Box with drag & resize handles), `MaskEditorSheet`, and `Mask` toolbar button. |
| **1.2.64+70** | 2026-12-22 | **Expanded Export Range (`144p → 4K`):** Added `144p` (`256×144`, `350 kbps` video / `48 kbps` audio) to `ExportPreset.all` and updated UI labels across Home, Editor, ExportSheet, and `pubspec.yaml`. |
| **1.2.63+69** | 2026-12-22 | **Unified `CutReviewPanel`:** Shared widget (`lib/widgets/cut_review_panel.dart`) powering both `SilenceDetectorDialog` and `SmartCutDialog` with Filmora-style mirrored waveform, `Preview (Without Cuts)`, per-item **`Hear`** audition, and inline `Start/End ±0.1s`, `+ Add`, `×` editing. |
| **1.2.62+68** | 2026-12-22 | **Chrome Compile Fix:** Fixed stray `@override` in `home_actions.dart` and passed required `clipIndex` to `mapSourceToTimeline(...)` in `silence_detector_dialog.dart`. |
| **1.2.61+67** | 2026-12-22 | **Removed Extra Scrubber Slider:** Freed vertical space by removing the bottom slider and enabled direct mouse/touch/trackpad/stylus dragging directly on the timeline via `ScrollConfiguration(dragDevices: ...)`. |
| **1.2.60+66** | 2026-12-22 | **Skip-Silence Video Preview & Editable Silence List:** Docked `SilenceDetectorDialog` below the main HD preview (avoiding duplicate Web `HtmlElementView`), added live waveform playhead, manual `±0.1s` nudge, `+ Add` / remove false positives, and offline Sound/Noise Smart Cut. |
| **1.2.59+65** | 2026-12-22 | **Filmora-Exact Audio Waveform:** Upgraded `_CapCutWaveformPainter` and `_MiniWaveformPainter` to dense mirrored filled silhouettes with teal-emerald gradient, bright RMS core, `0dB` guide lines, amber/red peak coloring, white gain line, and computed `dB` badge. |
| **1.2.58+64** | 2026-12-22 | **Modular Codebase Refactor:** Split `editor_screen.dart` (3,355 → 393 lines) and `home_screen.dart` (523 → 383 lines) into clean Dart `part`/`part of` modules under `lib/screens/editor/` and `lib/screens/home/`. |
| **1.2.57+63** | 2026-12-22 | **Chrome Compile Fix (`EditorTheme.bgDark`):** Replaced 5 invalid `EditorTheme.background` references with `EditorTheme.bgDark`. |
| **1.2.56+62** | 2026-12-22 | **Auto Smart Cut:** Added `Smart Cut` toolbar button & `SmartCutDialog` detecting loud spikes/coughs, claps/clicks/bumps, and low hum offline from audio waveforms. |
| **1.2.55+61** | 2026-12-22 | **Auto Silence Detector & Cut:** Added `Silence` toolbar button & `SilenceDetectorDialog` with live Threshold, Min Silence & Padding sliders and 1-tap undoable ripple delete. |
| **1.2.54+60** | 2026-12-22 | **2s Jump Controls & Double-Tap Guard:** Restored `-2s`/`+2s` preview skip buttons; added `_openingProjectId` lock, per-card spinner, and full-screen blocking overlay on `HomeScreen`. |
| **1.2.53+59** | 2026-12-22 | **Full Preview Transport Controls:** Added `First`, `-5s`, `-1f (-33ms)`, `Play/Pause`, `+1f (+33ms)`, `+5s`, and `Last` wrapped in `FittedBox`. |
| **1.2.52+58** | 2026-12-22 | **Strict Periodic & On-Exit Auto-Save:** 10s periodic timer, `WidgetsBindingObserver` lifecycle save, `PopScope` back-button save, `dispose()` save, and AppBar green save indicator. |
| **1.2.51+57** | 2026-12-22 | **Timeline Freeze Fix & 60fps Scrubbing:** Removed stray `_timelineVerticalScrollCtrl.dispose()` in `_seekTo`, dropped blurry scrub overlay, and throttled scroll-driven `onSeek` updates to `50ms`. |
| **1.2.50+56** | 2026-12-22 | **InShot-Style Center-Fixed Playhead:** Vertical playhead stays centered while multi-track timeline glides underneath during playback and live-scrubbing. |
| **1.2.49+55** | 2026-12-22 | **Global Background Export Progress Bar:** Persistent `BackgroundExportBar` across both `EditorScreen` and `HomeScreen` with live percentage and View/Open button. |
| **1.2.48+54** | 2026-12-22 | **Web Infinite Loading Fix:** Added `flutter-first-frame` listener + `MutationObserver` in `web/index.html` to auto-remove `#loading-indicator`. |
| **1.2.47+53** | 2026-12-22 | **App Renamed to `CutCraft`:** Shortened launcher/title display name across Android, iOS, Web, macOS, Windows, and Linux. |
| **1.2.46+52** | 2026-12-22 | **Mobile Timeline Scrolling Fix:** Added visible vertical `Scrollbar` with dedicated `ScrollController` and smooth horizontal/vertical pan across tracks. |
| **1.2.45+51** | 2026-12-22 | **Keep Screen Awake & Background Render WakeLock:** Added `KeepAwakeService` (Android/iOS/macOS/Web), partial `PowerManager.WakeLock`, and **Run in Background** button in `ExportSheet`. |
| **1.2.44+50** | 2026-12-22 | **Mobile SafeArea, Pinned Toolbar & Desktop File Pickers:** Moved toolbar above timeline inside `SafeArea`; replaced unsupported desktop pickers with native OS dialogs (`osascript`, PowerShell, `zenity`/`kdialog`). |
| **1.2.43+49** | 2026-12-22 | **GitHub Pages Live Web Deploy Fix:** Restored `deploy_web_pages` with `<base href="/<repo>/">`, `.nojekyll`, `404.html`, and branded Web loading spinner. |
| **1.2.41+47** | 2026-12-22 | **Best-Effort Multi-Platform Release & Lint Safeguard:** Published all passing platform builds even if one fails; disabled `lintVital` on Android subprojects. |
| **1.2.40+46** | 2026-12-22 | **Java 21 CI Fix:** Upgraded `build_android` JDK to Java 21 to prevent Android Lint `List.removeLast()` crash while keeping `JVM_17` bytecode. |
| **1.2.38+44 – 1.2.39+45** | 2026-12-22 | **Migrated Web Audio Mixing to `dart:js_interop`:** Replaced deprecated `dart:js_util` with typed `extension type` bindings and fixed zero-warning `flutter analyze`. |
| **1.2.34+40 – 1.2.37+43** | 2026-12-22 | **CI/CD Hardening:** Fixed Android `key.properties` bash script, auto-registered `VideoEnginePlugin.swift` in Xcode target, and wired `imshibaji/CutCraftStudio` for Auto-Update. |
| **1.2.33+39** | 2026-12-21 | **Major NLE Upgrade:** 100% full-screen layer coverage, separate per-layer rows (`T1–T7`), drag-to-swap track headers, overlay audio detach/attach, simultaneous all-track split, razor-thin cut seams, timeline markers, `15%–400%` zoom & unbounded pan, `sourceStartMs` continuation, strict track locks, custom launch icons, `AutoUpdateService`, `AudioPickerService`, `ExportDeliveryService`, and real multi-track `WebCompositorService` (MP4/WebM + Web Audio mixing). |
| **1.2.14+20 – 1.2.17+23** | 2026-12-21 | **Unified T1–T7 Tracks & Audio Mixer:** Combined video filmstrips + waveforms, image import, track Lock/FX/Eye headers, `HH:MM:SS:FF` hover tooltips, and `Duck BGM 25%` mixer. |
| **1.2.9+15 – 1.2.13+19** | 2026-12-21 | **Pro Audio DSP, Media Library, Chroma Key & Keyframes:** Added 5-band EQ, Reverb, Echo, Compressor, Noise Gate, Chroma Key transparency, Keyframe animation (`sampleAt`), live overlay preview, and single-line scrollable toolbar. |
| **1.2.0+6 – 1.2.8+14** | 2026-12-21 | **Pro Multi-Track Timeline & Per-Clip FX:** Time ruler, video thumbnails, PCM waveform extraction (Media3/AVAssetReader), real Web frame extraction, gap-skipping playback, per-clip filters/gradients/transitions, speed (`0.25x–4.0x`), denoise, and keyboard shortcuts. |
| **1.0.0+1 – 1.1.0+5** | 2026-12-21 | **Initial Multi-Platform Foundation:** Flutter + Android Media3 `1.9.2` + iOS AVFoundation scaffold, Android v2 embedding, Material 3 `CardThemeData`, conditional `dart:io` imports, responsive Studio layout, and GitHub Actions CI/CD. |

---

## ৪. Developed By

- **Creator & Lead Architect:** **Shibaji Debnath**
- **GitHub Profile:** [github.com/imshibaji](https://github.com/imshibaji)
- **Project Repository:** [github.com/imshibaji/CutCraftStudio](https://github.com/imshibaji/CutCraftStudio)
- **Tech Stack:** Flutter, Dart, Jetpack Media3 (`1.9.2`), AVFoundation / VideoToolbox, HTML5 Canvas + `MediaRecorder` + Web Audio API (`dart:js_interop`), GitHub Actions CI/CD.

---

## ৫. Troubleshooting (সাধারণ সমস্যা ও সমাধান)
- **Web-এ নতুন আপডেট দেখাচ্ছে না:** ব্রাউজারে হার্ড রিফ্রেশ (`Ctrl+Shift+R` / `Cmd+Shift+R`) দিন।
- **Android Build-এ JDK/Lint এরর:** লোকাল বা CI মেশিনে **JDK 21** ব্যবহার করুন।
- **iOS Build-এ `VideoEnginePlugin` খুঁজে পাচ্ছে না:** Xcode-এ `ios/Runner/VideoEnginePlugin.swift` ফাইলটি `Runner` টার্গেটে যুক্ত আছে কিনা চেক করুন।
- **প্রজেক্ট ডেভেলপমেন্ট ও কোড আপডেট গাইড:** **`DEVELOPER_GUIDE.md`** দেখুন।
- **অ্যাপ ব্যবহারের বিস্তারিত নিয়ম:** **`USER_MANUAL.md`** দেখুন।
