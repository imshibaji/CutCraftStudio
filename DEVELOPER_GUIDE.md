# Developer Guide — VideoEditsPro (`v1.3.9`)

* **App Name:** VideoEditsPro *(formerly CutCraft / CutCraft Studio)*
* **Package / Bundle ID:** `com.shibaji.cutcraft.cutcraft_video_editor`
* **Official Repository:** `https://github.com/imshibaji/VideoEditsPro`
* **Current Version:** `1.3.9+121`
* **Target Platforms:** Android (`minSdk 24`, Media3 `1.9.2`), iOS (`15.0+`), Web (Chrome / Edge), Windows, macOS, Linux
* **Theme Palette:** Studio Teal / Emerald Dark (`#0A1112`, `#101A1C`, `#172528`, `#14B8A6`, `#2DD4BF`, `#10B981`)

For setup, local launching, and multi-platform build commands, see [`README.md`](README.md). For Bengali end-user instructions, see [`USER_MANUAL.md`](USER_MANUAL.md).

---

## 1. Architecture Overview

```text
VideoEditsPro (CutCraftApp • MaterialApp • Studio Teal EditorTheme)
 └── HomeScreen (Recent drafts • Create Pro Video hero • Clear Cache • 15-min AutoUpdateService monitor)
      ├── HomeUpdateDialog (Auto-popup • Resume Download • FileProvider APK Install • Desktop Relaunch • Web Cache Reload)
      └── EditorScreen (Responsive Multi-Track Video Editor • Clear Cache • Save • Undo/Redo • Export)
           ├── EditorPreviewCanvas (RepaintBoundary • Aspect Ratio • 4x5 ColorMatrix • Overlay Layers • Masks)
           ├── EditorPlaybackSync (Throttled Playhead ~25–30 FPS • Cached AudioDspKey • Coalesced Overlay Seeks)
           ├── TimelineStrip (V1/A1 base • T2+ combined • V2+ video/image • A2+ audio • Mute/Lock/FX/Flip/Zoom)
           ├── Native Bridges (MethodChannel com.cutcraft.video_editor/engine • EventChannel .../export_progress)
           │    ├── Android: VideoEnginePlugin.kt (Media3 1.9.2 • DefaultEncoderFactory Bitrate • FileProvider • Cache)
           │    └── iOS:     VideoEnginePlugin.swift (AVFoundation export, metadata, thumbnails, waveform)
           ├── Web Bridges (@JS('globalName') — zero extra pub dependencies)
           │    ├── web/audio_dsp.js (Dual-tap speed-independent pitch shift, 5-band EQ, echo, reverb, ring-mod)
           │    ├── web/speech_transcribe.js (Web Speech API -> timestamped SRT transcript)
           │    ├── web/auto_update.js (GitHub releases/latest fetch + Service Worker cache clear & reload)
           │    └── WebCompositorService (HTML5 Canvas + MediaRecorder VP9/MP4 multi-track export)
           └── Editor Dialogs & Sheets
                ├── ExportSheet (Optional Name / VDP_<number>.mp4 • 144p–4K • Smart Size Optimization • Background Bar)
                ├── SmartCutDialog (Live Web Speech Scan • Whisper JSON/SRT/VTT word cuts)
                ├── SilenceDetectorDialog (Dead-air detection & bulk cut)
                ├── EditorSheetsOverlays (Per-section Video FX & Audio DSP for T2+/V2+/A2+)
                └── EditorSheetsAudio / Visual / MaskEditorSheet
```

---

## 2. Project Structure

| Path | Responsibility |
| :--- | :--- |
| `lib/main.dart` | App entry point, registers `Provider<EditorController>` and Studio Teal `EditorTheme`. |
| `lib/config/app_meta.dart` | `appName`, `version` (`1.3.9`), `buildNumber` (`120`), channel names, GitHub repo (`imshibaji/VideoEditsPro`), `autoUpdateCheckIntervalMinutes` (`15`). |
| `lib/theme/editor_theme.dart` | Dark Teal / Emerald color tokens (`bgDark`, `surface`, `surfaceElevated`, `border`, `accent`, `accentSoft`, `secondary`, `success`, `warning`). |
| `lib/models/timeline_models.dart` | `VideoProject`, `VideoClip`, `OverlayTrackItem`, `TextOverlay`, `ColorAdjustments`, `AudioDspConfig`, `AudioEffectType`. |
| `lib/models/export_preset.dart` | `ExportPreset` (`144p`–`2160p`), `ExportQualityProfile` (`compact` / `balanced` / `high`), `VideoCodec`, `ExportConfig` with Smart Size Optimization bitrate math. |
| `lib/models/device_capabilities.dart` | Device hardware encoder capabilities (`maxHeight`, `HEVC`, `4K60`). |
| `lib/controllers/editor_controller.dart` | Central state: undo/redo, cut/trim/split, track demote/swap (`T1 ↔ T2+`), `_preserveOverlayDurationIds`, throttled `setPlayhead()`, `clearMemoryCaches()`, `resolvedExportBaseName` (`VDP_<number>`), `exportQuality` & `optimizeFileSize`. |
| `lib/screens/home_screen.dart` | Home screen, Hero card (`0xFF0E3A36 → 0xFF101A1C`), **Clear Cache** button, draft list, startup update timer & `dispose()`. |
| `lib/screens/home/home_actions.dart` | Import video, create/open/delete drafts. |
| `lib/screens/home/home_update_dialog.dart` | Periodic GitHub update monitor, scrollable **Update Ready** dialog with progress bar & friendly error box. |
| `lib/screens/editor_screen.dart` | Editor scaffold, AppBar (**Clear Cache**, Save, Undo/Redo, Export), overlay sync state fields (`_overlaySeeking`, `_lastDspSyncKey`). |
| `lib/screens/editor/editor_playback_sync.dart` | Main & overlay `VideoPlayerController` sync, `_resolveEffectiveSpeed` (strictly speed only), cached `AudioDspConfig` key, coalesced overlay seeks, throttled playhead updates. |
| `lib/screens/editor/editor_preview_canvas.dart` | Live aspect-ratio video preview, `ColorFilter.matrix` filters, overlay positioning, masks & text rendering. |
| `lib/screens/editor/editor_sheets_audio.dart` | Base `A1` Audio FX / DSP sheet (pitch, 5-band EQ, echo, reverb, ring-mod, compressor, noise gate). |
| `lib/screens/editor/editor_sheets_overlays.dart` | Per-section Video FX & Audio DSP controls for `T2+`/`V2+`/`A2+` clips + Flip swap button. |
| `lib/screens/editor/editor_sheets_visual.dart` | Video filters, color adjustments, transitions & speed controls. |
| `lib/screens/editor/editor_toolbar_fx.dart` | Bottom/side editing toolbar actions. |
| `lib/screens/editor/editor_widgets.dart` | Shared editor controls and badges. |
| `lib/services/auto_update_{service,io,web}.dart` | Cross-platform GitHub Releases checker, **strict `.apk`-only Android matcher**, 4-attempt HTTP `Range` resume downloader, desktop detached updater scripts, and web cache-clearing reload. |
| `lib/services/cache_manager_{service,io,web}.dart` | Measures & clears Android internal/external cache + `systemTemp` VideoEditsPro/APK files safely. |
| `lib/services/video_engine_channel.dart` | Dart wrapper for `MethodChannel` (`com.cutcraft.video_editor/engine`) and `EventChannel` (`export_progress`). |
| `lib/services/platform_video_helper{,_io,_web,_stub}.dart` | Platform flags & sanitized **`VDP_<number>.mp4`** export output paths. |
| `lib/services/web_compositor_{service,io,web}.dart` | Multi-track HTML5 Canvas + MediaRecorder exporter (prefers `VP9` over `VP8`, honors optimized `effectiveVideoBitrateBps`). |
| `lib/services/web_audio_dsp_{service,web,stub}.dart` | `@JS('cutcraftAudioDsp')` interop bridge. |
| `lib/services/web_speech_{service,web,stub}.dart` | `@JS('cutcraftSpeech')` interop bridge. |
| `lib/services/whisper_service{,_io,_web}.dart` | Whisper JSON/SRT/VTT parsing & filler-word cut detection. |
| `lib/services/project_storage_service.dart` | Draft project JSON persistence via `SharedPreferences`. |
| `lib/services/video_player_factory{,_io,_web,_stub}.dart` | Platform-safe `VideoPlayerController` factory. |
| `lib/services/video_frame_extractor{,_web,_stub}.dart` | Web thumbnail extraction. |
| `lib/services/export_delivery_{service,io,web}.dart` | Open/share/download completed export files. |
| `lib/services/{media,audio}_picker_{service,io,web}.dart` | Cross-platform video/image/audio pickers. |
| `lib/services/keep_awake_{service,io,web}.dart` | Screen wake-lock during exports. |
| `lib/services/voice_changer_service.dart` | Voice preset DSP parameter definitions. |
| `lib/widgets/timeline_strip.dart` | Multi-track timeline (`V1`/`A1`/`T2+`/`V2+`/`A2+`), mute/lock/FX badges, shift/flip buttons, zoom. |
| `lib/widgets/export_sheet.dart` | Optional File Name (`VDP_<number>`), `144p`–`4K` presets, FPS, Codec, **Smart Size Optimization** toggle + `Smallest / Balanced / High`. |
| `lib/widgets/smart_cut_dialog.dart` | Live browser Speech-to-Text (`bn-IN`, `en-US`, `en-IN`, `hi-IN`) + word-removal UI. |
| `lib/widgets/silence_detector_dialog.dart` | Dead-air detection & removal UI. |
| `lib/widgets/cut_review_panel.dart` | Review proposed cuts before applying. |
| `lib/widgets/mask_editor_sheet.dart` / `mask_overlay_layer.dart` | Shape masking editor & live renderer. |
| `lib/widgets/background_export_bar.dart` | Persistent progress bar during background renders. |
| `android/app/src/main/AndroidManifest.xml` | App label `VideoEditsPro`, permissions (`INTERNET`, `REQUEST_INSTALL_PACKAGES`, storage), `FileProvider`. |
| `android/app/src/main/res/xml/file_paths.xml` | `cache-path`, `external-cache-path`, `files-path` for APK installer URI sharing. |
| `android/app/src/main/kotlin/.../MainActivity.kt` | Registers `VideoEnginePlugin` on `FlutterEngine`. |
| `android/app/src/main/kotlin/com/cutcraft/video_editor/VideoEnginePlugin.kt` | Media3 `1.9.2` export (`DefaultEncoderFactory` bitrate target), thumbnails, waveform, `setKeepAwake`, `getCacheDir`, `getCacheSizeBytes`, `clearAppCache`, `installApk`. |
| `ios/Runner/VideoEnginePlugin.swift` | Native iOS AVFoundation export & metadata engine. |
| `web/audio_dsp.js` | Real-time Web Audio API DSP graph (`[VideoEditsPro AudioDSP]`). |
| `web/speech_transcribe.js` | Live browser `SpeechRecognition` → SRT generator. |
| `web/auto_update.js` | Cache-busted GitHub Releases fetch + Service Worker cache clear & reload. |
| `.github/workflows/multiplatform-release.yml` | Builds & publishes `VideoEditsPro` artifacts for Android, iOS, Web, macOS, Windows & Linux. |
| `test/timeline_test.dart` / `test/widget_test.dart` | Unit tests (`144p`–`4K`, HEVC, 60 FPS, JSON serialization) & home screen smoke test. |

---

## 3. Bug-Fixing Command & Code Runbook

### A. Timeline Crash — `Incorrect use of ParentDataWidget` (`Flexible` inside `Wrap`)
* **Root Cause:** Placing `Flexible` or `Expanded` directly inside a `Wrap` header in `lib/widgets/timeline_strip.dart`.
* **Fix:** Never wrap `Wrap` children in `Flexible`/`Expanded`; use direct widgets with fixed/intrinsic widths.

### B. Overlay Horizontal Freeze Near Timeline End
* **Root Cause:** Six overlay shift/trim/move methods clamped positions to `(maxMs - dur).clamp(0, maxMs)`.
* **Fix:** All 6 methods in `lib/controllers/editor_controller.dart` (`shiftOverlayTrack`, `trimOverlayTrack`, `moveOverlayTrackToTrackAndTime`, `shiftTextOverlay`, `trimTextOverlay`, `moveTextOverlayToTrackAndTime`) now use `maxTimelineMs = 36000000` (10 hours).

### C. Cut Clip Expands Back to Full Source Length After Moving to `T2`
* **Root Cause:** `syncOverlayMediaDuration()` ran after `VideoPlayerController.initialize()` and overwrote the trimmed clip duration (e.g. `17.7s` → `164.8s`).
* **Fix:** Guarded by `_preserveOverlayDurationIds`, `sourceStartMs > 0`, `From T1`, and `detachedFromClipId != null` inside `EditorController.syncOverlayMediaDuration`.

### D. Pitch Slider Speeds Up Audio/Video Instead of Changing Voice Frequency
* **Root Cause:** Old code folded `pitchSemitones` into `playbackSpeed`.
* **Fix:** `_resolveEffectiveSpeed()` returns strictly `baseSpeed.clamp(0.25, 4.0)`. True speed-independent pitch shifting runs through `web/audio_dsp.js` dual-tap granular delay-line shifter (`sin²` crossfaded) with formant compensation.

### E. Web Audio DSP / Web Speech / Web Auto-Update Fails Silently in Chrome
* **Root Cause:** `@JS('window.objName')` fails silently under Flutter DDC.
* **Fix:** Always declare `@JS('objName')` directly (e.g. `@JS('cutcraftAudioDsp')`, `@JS('cutcraftSpeech')`, `@JS('videoEditsAutoUpdate')`), and hard-refresh Chrome (`Ctrl+Shift+R` / `Cmd+Shift+R`) after changing any file in `web/`.

### F. Mobile Playback Stutters & Choppy Frame Monitoring
* **Root Cause:** `controller.addListener` fired unthrottled `setPlayhead()` rebuilds dozens of times per second, called `WebAudioDspService.apply()` every tick, and fired overlapping `seekTo()` calls to overlay `VideoPlayerController`s.
* **Fix:**
  * `editor.setPlayhead(timelineMs, throttle: true)` (~25–30 FPS UI cap in `editor_controller.dart`).
  * `_lastDspSyncKey` caches DSP parameters so JS bridge is only called when settings actually change.
  * `_overlaySeeking` + `_lastOverlaySeekAt` coalesces overlay seeks with `550ms` playback drift tolerance.
  * One-tap **Clear Cache** button in both `HomeScreen` and `EditorScreen` clears internal/external cache + RAM thumbnail/waveform caches.

### G. Compile Error — `The getter 'bassDb' / 'midDb' / 'echo' isn't defined for 'AudioDspConfig'`
* **Root Cause:** Mismatched guessed field names inside `_lastDspSyncKey`.
* **Fix:** Always use verified fields from `lib/models/timeline_models.dart`:
  ```dart
  eqPreset, eq60Hz, eq230Hz, eq910Hz, eq3600Hz, eq14000Hz,
  reverbMix, reverbRoomSize, reverbDamping,
  echoMix, echoDelayMs, echoFeedback,
  compressorThresholdDb, compressorRatio,
  noiseGateDb, pitchSemitones, modulationMix
  ```

### H. CI Test Failure — `ExportPreset 240p-4K calculations ... (failed)`
* **Root Cause:** `ExportPreset.all` added `144p` (`144p → 4K`), but `test/timeline_test.dart` still expected `['240p', ..., '2160p']`.
* **Fix:** Updated `test/timeline_test.dart` to `['144p', '240p', '360p', '480p', '720p', '1080p', '1440p', '2160p']`.

### I. Android Export File Size Too Large / Web Exports Bloated
* **Root Cause:** Media3 `Transformer` used bloated device default bitrate, and `web_compositor_web.dart` used hardcoded bitrates and tried `VP8` before `VP9`.
* **Fix:**
  * Added `ExportQualityProfile` (`compact` ~52% smaller, `balanced` ~35% smaller default, `high`) + `optimizeFileSize` in `export_preset.dart`.
  * Wired `DefaultEncoderFactory` + `VideoEncoderSettings.Builder().setBitrate(targetVideoBitrateBps)` in `VideoEnginePlugin.kt`.
  * Switched `web_compositor_web.dart` to prefer `VP9` over `VP8` and obey `config.effectiveVideoBitrateBps` / `config.effectiveAudioBitrateBps`.

### J. Android Studio / Emulator / macOS / Git Local Fixes
```bash
# Clear stuck Android emulator locks
killall -9 qemu-system-aarch64 2>/dev/null || true
adb kill-server && adb start-server
rm -f ~/.android/avd/<YOUR_AVD_NAME>.avd/*.lock

# Reset stale macOS CocoaPods / Xcode DerivedData
flutter clean
rm -rf macos/Pods macos/Podfile.lock ~/Library/Developer/Xcode/DerivedData/Runner-*
flutter pub get && cd macos && pod install && cd ..

# Fix macOS Gatekeeper warning on unsigned build
xattr -cr "/Applications/VideoEditsPro.app"
codesign --force --deep --sign - "/Applications/VideoEditsPro.app"

# Safe push when remote branch diverges
git push --force-with-lease origin main
```

---

## 4. Google Play Store Publishing Guide (Step by Step)

1. **Generate an Upload Keystore (keep secret & backed up forever):**
   ```bash
   keytool -genkey -v -keystore ~/videoeditspro-upload.jks      -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. **Create `android/key.properties` (NEVER commit to Git):**
   ```properties
   storePassword=YOUR_STORE_PASSWORD
   keyPassword=YOUR_KEY_PASSWORD
   keyAlias=upload
   storeFile=../../videoeditspro-upload.jks
   ```
   *(If the `.jks` file is placed in the project root, use `../../` because `android/app/build.gradle.kts` resolves relative to `android/app/`.)*

3. **Wire Release Signing in `android/app/build.gradle.kts`** (see full Kotlin DSL code in Section **5C** below).

4. **CRITICAL Play Store Policy Cleanup:**
   * **Remove `REQUEST_INSTALL_PACKAGES`** from `android/app/src/main/AndroidManifest.xml` for Play Store builds — Google Play **strictly rejects** apps that self-update APKs from GitHub Releases.
   * Let Google Play handle updates for Play Store installs instead of triggering `AutoUpdateService` APK downloads.
   * Declare **Advertising ID = `No`** under *Policy and programs → App content → Advertising ID* (unless you integrate an Ads SDK later).

5. **Build the Signed App Bundle (`.aab`):**
   ```bash
   flutter clean
   flutter pub get
   flutter build appbundle --release
   ```
   Output: `build/app/outputs/bundle/release/app-release.aab`

6. **Verify Signing Before Uploading:**
   ```bash
   keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab | grep -E "Owner:|SHA1:"
   ```
   If it prints `CN=Android Debug`, the bundle is still debug-signed and Play Console will reject it.

7. **Upload to Google Play Console (`https://play.google.com/console`):**
   * Pay one-time **\$25 USD** developer fee (new account) & complete identity verification.
   * **Create App** → Name: `VideoEditsPro`, Type: **App**, Free/Paid.
   * Complete **App Content**: Privacy Policy URL (stating media is edited locally on-device), Data Safety form, Content Rating (IARC), Target Audience, Advertising ID (`No`).
   * Complete **Store Listing**: `512×512` PNG icon, `1024×500` Feature Graphic, 2–8 phone screenshots, Short & Full description.
   * **Closed Testing (required for personal accounts created after Nov 2023):** Recruit at least **12 testers for 14 continuous days** before applying for Production access.
   * **Production Release:** Upload `app-release.aab` → review → **Start rollout to Production**.

---

## 5. Core Engineering Standards

* **Sequential Versioning Rule:** Always bump version consistently across `pubspec.yaml`, `lib/config/app_meta.dart`, `README.md`, `DEVELOPER_GUIDE.md`, and `USER_MANUAL.md` (`1.3.9+121` → `1.3.9+121`...).
* **Preserved Internal IDs:** Keep `com.shibaji.cutcraft.cutcraft_video_editor`, `minSdk = 24`, `media3Version = "1.9.2"`, bytecode `JVM_17`, CI JDK `21`, `MethodChannel('com.cutcraft.video_editor/engine')`, and `EventChannel('com.cutcraft.video_editor/export_progress')`.
* **Export Naming Rule:** Always preserve optional custom filename input with automatic **`VDP_<number>.mp4`** fallback.
* **No Docs Repo-Rename Steps:** Never add GitHub repository rename guides inside repository documentation files.
* **Docs Rule:** Keep architecture, runbooks, signing, and CI guides in main sections, and keep **Version Updates & Release History** at the very end.

---

## 5B. In-App Auto-Update Troubleshooting & Manual Roadmap

| Root Cause | Symptom | Permanent Fix |
| :--- | :--- | :--- |
| **Wrong asset picked (`.aab` instead of `.apk`)** | Downloads `VideoEditsPro-android.aab` and fails to install | `.aab` is strictly for **Google Play Store**. `_pickBestAsset()` in `lib/services/auto_update_io.dart` now matches **`.apk` only** on Android (prefers `arm64`). |
| **GitHub CDN connection drop** | `HttpException: Connection closed while receiving data` | Uses `autoUncompress = false`, `Accept-Encoding: identity`, `idleTimeout: 45s`, **4-attempt auto-retry**, and **HTTP `Range: bytes=<received>-` resume** via `.part` file + final size verification before install. |
| **Dialog overflow from long signed JWT URL** | `Later` and `Update & Restart` buttons pushed off screen / overlapped | `_friendlyError()` strips `uri = ...`, `AlertDialog` sets `scrollable: true`, and error text is capped in `ConstrainedBox(maxHeight: 110)` + `SingleChildScrollView`. |
| **Missing "Install unknown apps" permission** | Installer closes or prompts once on Android 8+ | `VideoEnginePlugin.kt` checks `canRequestPackageInstalls()` and opens `Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES` directly for VideoEditsPro. |
| **Different signing key (`App not installed`)** | Android installer reports package conflict | Always sign every GitHub Release `.apk` with the **same permanent release keystore** (see Section **5C**). Debug keys cannot overwrite release keys. |

### Manual Fallback Steps (If an Older Build Fails to Self-Update)
1. Open `https://github.com/imshibaji/VideoEditsPro/releases/latest`.
2. Download **`VideoEditsPro-android.apk`** (never `.aab`).
3. Tap the downloaded `.apk` → allow **Install unknown apps** if asked → tap **Update / Install**.
4. If Android shows **App not installed** (debug vs. release signature mismatch), uninstall the old copy once and install the new signed `.apk`. All future updates will upgrade seamlessly in place.

---

## 5C. Permanent Android Release Signing (GitHub Actions & Local)

### Which Key & Build Format to Use? (GitHub Release vs. Google Play Store)

| Distribution Channel | Output File | Keystore / Alias | `REQUEST_INSTALL_PACKAGES` | How Users Update |
| :--- | :--- | :--- | :--- | :--- |
| **GitHub Releases** *(Direct / Sideload)* | **`.apk`** (`VideoEditsPro-android.apk`) | Permanent **Release Key** (`videoeditspro-upload.jks` stored in GitHub Secret `android_key_store_base64`) — **must stay identical across all releases** | **Keep ON** (required for in-app APK install) | In-app **Update Ready → Update & Restart** |
| **Google Play Store** *(Closed / Production)* | **`.aab`** (`app-release.aab`) | **Upload Key** (`videoeditspro-upload.jks`, `keyAlias=upload`) — Play App Signing re-signs for end users | **Remove** (Play Store forbids self-updating APKs) | Automatic via **Google Play Store** |

> **Tip:** You can safely use the same `videoeditspro-upload.jks` (`keyAlias=upload`) for both Play Store `.aab` and GitHub `.apk`, or keep separate keystores per channel — just **never change the key** for a channel after its first release.

### Required GitHub Secrets (`Settings → Secrets and variables → Actions`)

| Secret Name | Value |
| :--- | :--- |
| `android_key_store_base64` | Single-line Base64 string of `videoeditspro-upload.jks` *(no line breaks)* |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | Key alias (e.g., `upload`) |
| `ANDROID_KEY_PASSWORD` | Key password |

### Generate Keystore & Base64 Once
```bash
keytool -genkey -v -keystore videoeditspro-upload.jks   -keyalg RSA -keysize 2048 -validity 10000 -alias upload

# macOS / Linux:
base64 -i videoeditspro-upload.jks | tr -d '
' > keystore_base64.txt

# Windows (PowerShell):
[Convert]::ToBase64String([IO.File]::ReadAllBytes("videoeditspro-upload.jks")) | Set-Content -NoNewline keystore_base64.txt
```

### Wire Release Signing in `android/app/build.gradle.kts`
*(Edit `android/app/build.gradle.kts`, **NOT** `android/build.gradle.kts`!)*
```kotlin
import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    // ... existing namespace, compileSdk, defaultConfig ...

    signingConfigs {
        create("release") {
            val storeFilePath = keystoreProperties.getProperty("storeFile")
            if (!storeFilePath.isNullOrBlank()) {
                storeFile = file(storeFilePath)
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}
```

### Common Android Signing Mistakes
1. Editing `android/build.gradle.kts` instead of `android/app/build.gradle.kts` causes silent fallback to the **Android Debug** key.
2. Using `./../` instead of `../../` for a keystore placed in the project root directory.
3. Forgetting to check with `keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab | grep -E "Owner:|SHA1:"`.
4. Committing `*.jks`, `keystore_base64.txt`, or `android/key.properties` to Git (always keep them ignored in `.gitignore`).

---

## 5D. macOS Auto-Update, Gatekeeper & Code Signing Fix

* `lib/services/auto_update_io.dart` extracts macOS updates with **`ditto -xk`** (instead of `unzip`, which corrupts `.framework` symlinks), runs **`xattr -dr com.apple.quarantine`**, and relaunches cleanly via a detached shell script.
* Optional GitHub Secrets for permanent Apple Developer ID signing:

| Optional macOS Secret | Value |
| :--- | :--- |
| `MACOS_CERT_P12_BASE64` | Base64-encoded Apple Developer ID Application `.p12` certificate |
| `MACOS_CERT_PASSWORD` | Password for the `.p12` file |
| `MACOS_SIGN_IDENTITY` | Exact identity string, e.g. `Developer ID Application: Your Name (TEAMID)` |

* Manual quarantine fix if macOS warns *"VideoEditsPro is damaged and can't be opened"*:
  ```bash
  xattr -cr "/Applications/VideoEditsPro.app"
  codesign --force --deep --sign - "/Applications/VideoEditsPro.app"
  ```

---

## 5E. GitHub Push Process, Repository Settings & Release Checklist

### 1. Required GitHub Repository Settings (One-Time Setup)

| Setting Path | Required Value | Why It Matters |
| :--- | :--- | :--- |
| **Visibility** (`Settings → General`) | **Public** *(recommended)* | In-app `AutoUpdateService` checks `releases/latest` without requiring a user token. |
| **Workflow Permissions** (`Settings → Actions → General`) | **Read and write permissions** | Allows CI to create tags, publish GitHub Releases, and upload artifacts. |
| **Android Signing Secrets** (`Settings → Secrets and variables → Actions`) | `android_key_store_base64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | Ensures every Android release APK keeps the same signing key (see Section **5C**). |
| **macOS Signing Secrets** *(optional)* | `MACOS_CERT_P12_BASE64`, `MACOS_CERT_PASSWORD`, `MACOS_SIGN_IDENTITY` | Enables Apple Developer ID signing (see Section **5D**). |

### 2. GitHub Authentication
* **Option A (Recommended):** `gh auth login`
* **Option B:** Personal Access Token (Classic) with **`repo`** and **`workflow`** scopes.

### 3. Pre-Push Local Checklist
* Confirm the same version (e.g. `1.3.9+121`) in `pubspec.yaml`, `lib/config/app_meta.dart`, `README.md`, `DEVELOPER_GUIDE.md`, and `USER_MANUAL.md`.
* Verify **no secrets** (`*.jks`, `keystore_base64.txt`, `android/key.properties`, `*.p12`) are staged.
* Run locally when Flutter is available:
  ```bash
  flutter pub get
  flutter analyze
  flutter test
  ```

### 4. Push & Tag Commands
```bash
git status
git add .
git commit -m "Release v1.3.9: expanded developer guide, signing & Play Store docs"
git push -u origin main

# Trigger tagged GitHub Release build
git tag v1.3.9
git push origin v1.3.9
```

### 5. Post-Push Verification
1. Open the **Actions** tab on GitHub and confirm analysis/tests and platform builds finish cleanly.
2. Verify assets under **Releases** (`https://github.com/imshibaji/VideoEditsPro/releases/latest`): `VideoEditsPro-android.apk`, `VideoEditsPro-android.aab`, `VideoEditsPro-web.zip`, `VideoEditsPro-macos.zip`, `VideoEditsPro-windows.zip`, `VideoEditsPro-linux.tar.gz`, `VideoEditsPro-ios-unsigned.zip`.

---

## 6. Version Updates & Release History

* **`v1.3.9+121` (2026-12-23)**: Rewrote `DEVELOPER_GUIDE.md` in full detail with Architecture Overview, complete file responsibility table, 10-point Bug-Fixing Runbook, step-by-step Google Play Store guide, Section **5B** Auto-Update troubleshooting, Section **5C** permanent Android Release Signing (GitHub `.apk` vs Play Store `.aab` table + Kotlin DSL snippet + verification commands), Section **5D** macOS signing/Gatekeeper, and Section **5E** GitHub Push & Release Checklist.
* **`v1.3.7+119` (2026-12-23)**: Fixed Android auto-update selecting `.aab` instead of `.apk` (`_pickBestAsset()`), added 4-attempt HTTP `Range` resume downloader (`.part` file) for `Connection closed while receiving data`, stripped raw JWT URLs in `_friendlyError()`, and made `HomeUpdateDialog` scrollable with bounded error box.
* **`v1.3.6+118` (2026-12-23)**: Added **Smart Size Optimization** (`ExportQualityProfile`: `compact` / `balanced` / `high`, `optimizeFileSize` toggle in `ExportSheet`), wired Android Media3 `DefaultEncoderFactory` target bitrate in `VideoEnginePlugin.kt`, and updated `web_compositor_web.dart` to prefer `VP9` over `VP8` with dynamic bitrate.
* **`v1.3.5+117` (2026-12-22)**: Fixed CI test failure in `test/timeline_test.dart` to expect `144p`–`4K` presets (`['144p', '240p', '360p', '480p', '720p', '1080p', '1440p', '2160p']`).
* **`v1.3.4+116` (2026-12-22)**: Expanded `README.md` with complete download, setup, local launch, and multi-platform build documentation.
* **`v1.3.3+115` (2026-12-22)**: Fixed `AudioDspConfig` getter mismatch inside `_lastDspSyncKey` in `lib/screens/editor/editor_playback_sync.dart`.
* **`v1.3.2+114` (2026-12-22)**: Fixed mobile editing lag with throttled `setPlayhead(throttle: true)`, `_lastDspSyncKey` caching, and `_overlaySeeking` coalescing. Added cross-platform **Clear Cache** button (`CacheManagerService` + native Android `getCacheSizeBytes`/`clearAppCache`). Added optional Export File Name input defaulting to **`VDP_<number>.mp4`**.
* **`v1.3.1+113` (2026-12-22)**: Upgraded cross-platform Auto-Update for `https://github.com/imshibaji/VideoEditsPro` (15-min timer, auto-popup dialog, Android `FileProvider` + `REQUEST_INSTALL_PACKAGES`, detached Desktop updater scripts, Web `auto_update.js` cache-clear reload).
* **`v1.3.0+112` (2026-12-22)**: Complete **VideoEditsPro** rebrand of GitHub Actions workflow & release artifacts, full static audit (`67` Dart + `2` JS files, `0` errors), master Feature List in `README.md`, and step-by-step Bengali `USER_MANUAL.md`.
* **`v1.2.93` – `v1.2.105`**: Multi-clip insertion, `T1 ↔ T2+` shift/flip, `ParentDataWidget` fix, 10-hour overlay movement freedom, `_preserveOverlayDurationIds` cut-duration protection, real speed-independent Web Audio DSP (`web/audio_dsp.js`), instant audio Mute & Lock badges, `V1`/`A1`/`T2+`/`V2+`/`A2+` naming, per-section Video & Audio FX, live Web Speech API SRT scanner (`web/speech_transcribe.js`), and Studio Teal / Emerald dark theme rebrand.
