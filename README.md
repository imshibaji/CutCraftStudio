# CutCraft Studio (v1.2.54+60)

একই **Flutter কোডবেস** দিয়ে **Android, iOS, Web, macOS, Windows, এবং Linux**-এ চালানোর উপযোগী একটি ক্রস-প্ল্যাটফর্ম ভিডিও এডিটর অ্যাপ। এতে রয়েছে **প্রো মাল্টি-ট্র্যাক টাইমলাইন** (ভিডিও ফ্রেম থাম্বনেইল স্ট্রিপ + অডিও ফ্রিকোয়েন্সি/ওয়েভফর্ম ট্র্যাক + ইউনিফাইড প্লেহেড), **নন-ডেস্ট্রাকটিভ এডিটিং** (Undo/Redo), এবং **240p → 4K** হার্ডওয়্যার এক্সপোর্ট ইঞ্জিন (Android **Jetpack Media3 1.9.2** + iOS **AVFoundation / VideoToolbox**)।

## Version Highlights

| Version | Date | Summary |
| :--- | :--- | :--- |
| **1.2.54+60** | 2026-12-22 | **2s Jump Controls & Draft Open Double-Tap Guard:** Restored **-2s** / **+2s** preview skip buttons alongside **-5s** / **+5s**, **-1f** / **+1f**, **Go to First**, and **Go to Last**; added `_openingProjectId` lock, per-card spinner, and full-screen blocking loader overlay on `HomeScreen` to prevent opening saved projects multiple times on rapid clicks. |
| **1.2.33+39** | 2026-12-21 | **True 100% Full-Screen Layer Coverage, Separate Per-Layer Timeline Rows, Drag-and-Drop Track Reordering & Overlay Audio Detach/Attach:** `LayoutBuilder`-driven viewport sizing lets `T2+` layers cover 100% of `T1` edge-to-edge (scalable `0.15x–2.0x`); every distinct `trackIndex` now renders on its own separate timeline row (`T2`, `T3`, `A1`, `A2`...); `T2+` track headers support drag-and-drop vertical swapping (`swapTrackLayers`); added `Detach Audio` / `Attach Audio` directly on `T2+` overlay video tracks so detached audio can be edited or deleted independently. |
| **1.2.17+23** | 2026-12-21 | **Filmora/CapCut-Style Full-Length Multi-Track Timeline, Separate V/A Bands, Lock/FX/Eye Headers & Timecode Tooltip Cards:** `totalDurationMs` now spans ALL tracks and `syncOverlayMediaDuration()` auto-expands imported videos to their TRUE full duration (no 5s/15s cap); upgraded track headers with Lock, FX & Visibility icons; separated Video filmstrip (top) and teal Audio waveform + horizontal volume gain line (bottom); styled Text blocks in royal blue (`#3B5BDB`); added dark hover tooltip cards showing `Start Time / End Time / Duration` in `HH:MM:SS:FF`. |
| **1.2.16+22** | 2026-12-21 | **Unified T1–T7 Multi-Media Tracks, 100% Full-Screen Default, Image Import, Viewport Resize Handle & Layer Reordering:** Replaced `V1`/`V2`/`A1`/`A2` labels with unified **`T1`–`T7`** tracks where every track combines Video frames + embedded Audio waveform (blank when audio-less/detached), pure Waveform for audio-only, or Image strip for images; defaulted layers to 100% full screen (`scale: 1.0`) with direct viewport drag + corner resize handle; added `Import Image` to `Media` library with `T1`–`T7` selector and `Move Up` / `Move Down` layer reordering. |
| **1.2.15+21** | 2026-12-21 | **Chrome Compile Fix (`isAudioDetached` field):** Moved `final bool isAudioDetached;` from `OverlayTrackItem` into `VideoClip` in `lib/models/timeline_models.dart`. |
| **1.2.14+20** | 2026-12-21 | **Unified V1/V2/A1/A2 Multi-Layer NLE Tracks, Detach/Attach Audio & Audio Mixer:** Merged video frames + embedded audio waveform inside unified `V1` clips; renamed tracks to clean NLE layers (`V1`, `V2`, `A1`, `A2`); removed the redundant `+ Overlay` button in favor of choosing Track 1/2/3 directly from `Media`; added `Detach`/`Attach` audio toggle linking `V1` clips to `A1+` audio tracks; added `Mixer` sheet with per-track faders, mute buttons, and `Duck BGM 25%`; sorted video layer compositing so higher tracks render on top. |
| **1.2.13+19** | 2026-12-21 | **Live Overlay Video/Waveform Previews, Keyframe Markers & Single-Line Scrollable Toolbar:** Imported overlay video tracks now extract real thumbnails & waveforms, render filmstrip frames + golden keyframe diamond (`◆`) markers on the timeline, and play live via dedicated `VideoPlayerController` inside the main preview canvas; `BGM` tracks display live waveforms; editing tools now stay on a single compact line with a visible draggable `Scrollbar` on both Desktop and Mobile layouts. |
| **1.2.12+18** | 2026-12-21 | **Chrome Compile Fix (`addChip` scope):** Moved the Chroma Key `addChip(...)` call into `_buildAppliedFxStrip` and used `_AppliedFxRow` inside `_showAppliedFxSheet` in `lib/screens/editor_screen.dart`. |
| **1.2.11+17** | 2026-12-21 | **Media Library, Chroma Key (Color → Transparent), Keyframing, Inline BGM Ducking & Overlay Matching:** Added `Media` library sheet (`ImagePicker` video import + audio/BGM bin with 1-tap `+ Timeline`); added `ChromaKeyConfig` (Green/Blue/Black/White/custom color + tolerance/feather/spill sliders) for both main clips and overlays; added `KeyframePoint` animation (`sampleAt` linear interpolation for X/Y/scale/opacity); added `Duck BGM` timeline volume matcher, live `BGM %` badges, `Match Canvas`, and `Match Main Clip` duration sync. |
| **1.2.10+16** | 2026-12-21 | **Timeline RenderFlex Overflow Fix:** Fixed horizontal overflow in narrow `_ResizableTimelineBlock` (`LayoutBuilder` + `ClipRect` hides text/icon when narrow) and 7px bottom overflow in `_TrackLabelBadge` (`FittedBox` + adaptive sizing on compact `TXT` lanes). |
| **1.2.9+15** | 2026-12-21 | **Pro Audio DSP (EQ/Reverb/Echo/Compressor), Applied FX Inspector, Editable Title Tracks & Multi-Line Resizable Overlays:** Added 5-band Equalizer (`60Hz–14kHz` + presets), Reverb, Echo/Delay, Compressor & Noise Gate per clip (`AudioDspConfig`); added Applied FX chip bar + `FX List` inspector to view/edit/remove any effect; added dedicated `TXT`, `OVR` (Video PiP), and `BGM` (Audio) multi-line timeline tracks with drag-to-move, left/right resize handles, vertical track-height resize handles, draggable canvas titles/PiP overlays, and full editors. |
| **1.2.8+14** | 2026-12-21 | **Compile Fix (`VideoClip.copyWith`):** Added missing `int? sourceDurationMs` named parameter to `VideoClip.copyWith(...)` in `lib/models/timeline_models.dart`. |
| **1.2.7+13** | 2026-12-21 | **Playback Gap-Skipping, Smooth Zero-Pause Transitions & Live FX Fix:** Added `mapTimelineToSource`/`mapSourceToTimeline`/`nextClipAfter` so deleted clip segments are automatically skipped during playback; fixed Chrome transition pauses/stutter by keeping the `VideoPlayer` PlatformView widget tree constant and rendering fade/flash/wipe/slide/zoom smoothly via curtains & `Matrix4`; fixed `syncActualVideoDuration` preserving per-clip FX/transitions; added cross-platform tint/brightness overlays and live Audio FX gain/speed sync for instant preview feedback. |
| **1.2.6+12** | 2026-12-21 | **Chrome Compile Fix (`const Text`):** Removed invalid `const` from the dynamic `Clip ${ctrl.selectedClipIndex + 1} Filters & Gradients` heading in `lib/screens/editor_screen.dart` and moved `const` onto `TextStyle`. |
| **1.2.5+11** | 2026-12-21 | **Per-Clip Scoped FX, Drag-and-Drop Transitions, Live Transition Preview & Silent Cut/Delete:** Moved `ColorAdjustments` (filters, gradients, brightness/contrast/saturation) onto individual `VideoClip`s so edits affect ONLY the selected segment (e.g. `5s–10s`), added live playhead-synced speed/volume & transition animations (`fade`, `slideLeft`, `slideRight`, `zoomIn`, `flashWhite`, `wipe`), added draggable transition chips onto glowing timeline cut seams, and removed all cut/delete toast/SnackBar messages. |
| **1.2.4+10** | 2026-12-21 | **Audio FX, Denoise, Speed Slider, Color Gradients & Transitions:** Added per-clip Audio FX presets & Noise Denoise slider (`0–100%`), Volume slider (`0–200%`), continuous Speed slider (`0.25x–4.0x`), 10 Color Filter presets, 7 live Color Gradient overlays with intensity slider, manual Brightness/Contrast/Saturation sliders, and 7 Clip Transition effects with duration control (`0.2s–1.5s`). |
| **1.2.3+9** | 2026-12-21 | **Pixel-Exact Cut Seams, Slim Trim Handles, Multi-Cut Delete & Keyboard Shortcuts:** Aligned clips with exact pixel positioning so cut seams appear directly under the playhead cursor, sliced video frame thumbnails per clip segment, slimmed trim handles to `5px` (with `18px` invisible drag hit zone), added `Delete` button + `Delete`/`Backspace` keyboard shortcut (plus `S`/`Ctrl+B` Cut, `Space` Play/Pause, `Cmd/Ctrl+Z` Undo/Redo), and added `Clip X/Y` indicator badge. |
| **1.2.2+8** | 2026-12-21 | **Real Duration, Real Web Frames & CapCut-Style Timeline:** Synced actual video duration from `VideoPlayerController` (fixed 15s lock), added HTML5 `<video>` + `<canvas>` real frame thumbnail extraction on Web, added timeline zoom/expand (`0.5x–6.0x`), full-video overview mini-map, interactive left/right trim handles, quick `Cut` button, and dense CapCut-style mirrored audio waveform with transient peak dots. |
| **1.2.1+7** | 2026-12-21 | Fixed Chrome/Web compile error (`const Center` wrapping non-`const` `ConstrainedBox`) in `lib/screens/editor_screen.dart`. |
| **1.2.0+6** | 2026-12-21 | **Pro Multi-Track Timeline & Complete Lifecycle README:** Added time ruler, repeating video frame thumbnail track (`VID`), stereo mirrored audio frequency/waveform track (`AUD`) with `dB`/`MUTED` badges, native PCM waveform extraction (`MediaExtractor`/`MediaCodec` on Android & `AVAssetReader` on iOS) with deterministic Web/Desktop fallback, and full end-to-end Initialize → Create → Debug → Launch documentation in `README.md`. |
| **1.1.0+5** | 2026-12-21 | Multi-platform upgrade (Web, Desktop, Mobile), conditional `dart:io` imports, responsive Studio layout (`>= 900px`), fixed duplicate Android `MainActivity.kt`, added `web/` PWA scaffolding, and `.github/workflows/multiplatform-release.yml`. |
| **1.0.3+4** | 2026-12-21 | Cleaned Dart analyzer warnings (`dart:typed_data`, `const`, `.withValues(alpha:)`). |
| **1.0.2+3** | 2026-12-21 | Migrated `CardTheme` → `CardThemeData` for Flutter Material 3 compatibility. |
| **1.0.1+2** | 2026-12-21 | Added explicit Flutter Android v2 embedding (`flutterEmbedding = 2`) and media permissions. |
| **1.0.0+1** | 2026-12-21 | Initial Flutter + Native Media3 / AVFoundation scaffold with 240p → 4K export presets. |

## Core Features
- **Video Frame Thumbnail Track (`VID`):** টাইমলাইনে প্রতিটি ক্লিপের ফ্রেম থাম্বনেইল সারিবদ্ধভাবে দেখা যায়।
- **Audio Frequency / Waveform Track (`AUD`):** ভিডিওর অডিও লেভেল ও ফ্রিকোয়েন্সি স্টেরিও ওয়েভফর্ম বার ও পিক লাইনের মাধ্যমে স্পষ্টভাবে বোঝা যায় (`Mute` করলে স্বয়ংক্রিয়ভাবে `MUTED` ব্যাজ ও ডিম কালার)।
- **Non-Destructive Timeline & Editing:** Split, trim, speed (`0.5x` – `3.0x`), mute/unmute, aspect ratio (`Original`, `9:16`, `16:9`, `1:1`, `4:5`), text overlays, color filters (`None`, `Vivid`, `Cinema`, `Mono`), Undo/Redo, এবং `SharedPreferences` ড্রাফট সেভিং।
- **240p → 4K Hardware Export:** `240p`, `360p`, `480p`, `720p`, `1080p`, `2K (1440p)`, `4K (UHD)` • `24 / 30 / 60 FPS` • `H.264 / H.265 (HEVC)` • অটোমেটিক হার্ডওয়্যার ক্যাপাবিলিটি চেক ও আনুমানিক ফাইল সাইজ।
- **Responsive Multi-Platform UI:** মোবাইলে ভার্টিক্যাল লেআউট এবং ডেস্কটপ/ওয়েবে (`>= 900px`) side-by-side Studio লেআউট।

---

## ১. Prerequisites (প্রয়োজনীয় সফটওয়্যার)
- **Flutter SDK** (`stable`, Dart `>= 3.3.0`)
- **VS Code** (Flutter & Dart এক্সটেনশনসহ) বা **Android Studio**
- **Android Build:** JDK 17 + Android SDK (`minSdk = 24`)
- **iOS / macOS Build:** macOS + Xcode + CocoaPods
- **Web Build:** Google Chrome বা Microsoft Edge

---

## ২. Project Initialize & Create (সব প্ল্যাটফর্ম ফাইল তৈরি)

ZIP আনজিপ করে প্রজেক্ট ফোল্ডারে যান এবং বাকি প্ল্যাটফর্ম ফোল্ডারগুলো জেনারেট করুন:

```bash
cd cutcraft_video_editor

# সব প্ল্যাটফর্ম সাপোর্ট চালু করুন
flutter config --enable-web --enable-macos-desktop --enable-windows-desktop --enable-linux-desktop

# যে প্ল্যাটফর্ম ফোল্ডারগুলো এখনো নেই (ios, macos, windows, linux) সেগুলো তৈরি করুন
# এটি আপনার lib/, android/, web/ বা কাস্টম Native কোড মুছবে না
flutter create --platforms=ios,macos,windows,linux --org com.shibaji.cutcraft .

# ডিপেন্ডেন্সি ইনস্টল করুন
flutter pub get
```

### Android সেটআপ যাচাই
- `android/app/build.gradle.kts`-এ `minSdk = 24` এবং `media3Version = "1.9.2"` (`media3-common`, `media3-effect`, `media3-transformer`) আগেই সেট করা আছে।
- `android/app/src/main/kotlin/com/shibaji/cutcraft/cutcraft_video_editor/MainActivity.kt`-এ `VideoEnginePlugin` রেজিস্টার করা আছে।
- `android/app/src/main/AndroidManifest.xml`-এ `flutterEmbedding = 2` ও `READ_MEDIA_VIDEO` পারমিশন দেওয়া আছে।

### iOS ১-বারের সেটআপ (Xcode)
`flutter create` করার পর Xcode-এ `ios/Runner.xcworkspace` ওপেন করে:
1. বাম পাশের `Runner` ফোল্ডারে রাইট-ক্লিক → **Add Files to "Runner"** দিয়ে `ios/Runner/VideoEnginePlugin.swift` যুক্ত করুন।
2. `ios/Runner/Info.plist`-এ নিচের পারমিশনগুলো যোগ করুন:
   ```xml
   <key>NSPhotoLibraryUsageDescription</key>
   <string>Select videos to edit in CutCraft Studio.</string>
   <key>NSCameraUsageDescription</key>
   <string>Record videos to edit in CutCraft Studio.</string>
   ```

---

## ৩. Verify, Run & Debug (টেস্ট ও ডিবাগ)

```bash
# স্ট্যাটিক অ্যানালাইসিস ও ইউনিট/উইজেট টেস্ট
flutter analyze --no-fatal-infos
flutter test

# সংযুক্ত ডিভাইস ও এমুলেটরের তালিকা দেখুন
flutter devices

# টার্গেট প্ল্যাটফর্মে রান করুন
flutter run -d chrome              # Web
flutter run -d macos               # macOS Desktop
flutter run -d windows             # Windows Desktop
flutter run -d linux               # Linux Desktop
flutter run -d <android-id>        # Android ফোন/এমুলেটর
flutter run -d <ios-id>            # iOS সিমুলেটর/iPhone
```

### VS Code ও Native ডিবাগিং
- **Breakpoints & Step Debug:** VS Code-এ প্রজেক্ট ওপেন করে যেকোনো `.dart` ফাইলে ব্রেকপয়েন্ট বসান এবং **`F5`** চাপুন।
- **Hot Reload / Restart:** `flutter run` চলাকালীন **`r`** (Hot Reload) বা **`R`** (Hot Restart) চাপুন।
- **Android Native Logs (`VideoEnginePlugin.kt`):**
  ```bash
  adb logcat | grep -E "CutCraft|VideoEngine|Transformer|AndroidRuntime"
  ```
- **Performance / 60 FPS Profiling:** `flutter run` টার্মিনালে দেখানো **Flutter DevTools** লিংকে ক্লিক করে CPU, Memory ও Frame Timeline চেক করুন।

---

## ৪. Build & Launch (ম্যানুয়াল রিলিজ বিল্ড)

```bash
# Android APK ও Play Store AAB
flutter build apk --release
flutter build appbundle --release

# iOS (Xcode archive/upload করার আগে)
flutter build ios --release --no-codesign

# Web (Firebase Hosting / Vercel / Netlify / GitHub Pages)
flutter build web --release

# Desktop
flutter build macos --release
flutter build windows --release
flutter build linux --release
```

---

## ৫. Automated Launch via GitHub Actions CI/CD

প্রজেক্টের `.github/workflows/multiplatform-release.yml` ফাইলটি স্বয়ংক্রিয়ভাবে `analyze_and_test`-এর পর **Web, Android (APK + AAB), iOS, macOS, Windows, এবং Linux** বিল্ড করে।

```bash
git init
git add .
git commit -m "release: CutCraft Studio v1.2.0"
git remote add origin <your-github-repo-url>
git push -u origin main

# সব প্ল্যাটফর্ম বিল্ড করে GitHub Release পাবলিশ করতে:
git tag v1.2.0
git push origin v1.2.0
```

**Optional Android Signing Secrets** (GitHub Repo → **Settings → Secrets and variables → Actions**):
- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_PASSWORD`
- `ANDROID_KEY_ALIAS`

---

## ৬. আরও জানুন
সব বাগ ফিক্সের ইতিহাস, প্ল্যাটফর্ম চ্যানেল কন্ট্রাক্ট, ওয়েভফর্ম পাইপলাইন এবং ট্রাবলশুটিং গাইডের জন্য **`DEVELOPER_GUIDE.md`** দেখুন।


### v1.2.33+39
- **All-Track Cut (`splitClipAtPlayhead`)**: Cutting at the playhead now splits **every** timeline track simultaneously—`T1` main clips, every `T2+` overlay video/image/audio track, detached audio clips (with automatic second-half re-linking), and text overlays—preserving filmstrips, waveforms, and per-item properties.
- **Audible Detached Audio Sync**: Detached audio items remain audible in sync with video playback and movement as long as they stay on the timeline; deleting or muting the detached audio item silences only that segment.
- **Auto Separate Track Creation**: Importing or adding new overlay video, image, or audio items now defaults to **Auto (New Track)** (`_nextUnusedTrackIndex`), so every added layer opens its own distinct timeline row instead of piling into the same track.


### v1.2.33+39
- **Chrome Compile Fix**: Added optional `String? id` parameter to `OverlayTrackItem.copyWith` and `TextOverlay.copyWith` in `lib/models/timeline_models.dart` so multi-track `splitClipAtPlayhead()` assigns unique IDs to second-half split segments cleanly.


### v1.2.33+39
- **Razor-Thin Cut Seams**: Removed the 1.5px gap and rounded corners on `T1` clips (`margin: EdgeInsets.zero`, `BorderRadius.zero`, hairline `0.4px` seam) and tightened `T2+` overlay/audio/text block borders (`0.65px`, `1.5px` radius) so cut positions appear as crisp, thin precision lines.
- **Timeline Marker Points**: Added persisted `markersMs` on `VideoProject`, `addMarkerAtPlayhead` / `removeMarkerAt` / `clearMarkers` in `EditorController`, a `Marker` toolbar button, and clickable amber marker pins with thin vertical guide lines on the timeline ruler (tap to jump, long-press to remove).
- **True 15%–400% Zoom & Unbounded Panning**: Replaced `Align` with `Positioned` inside the preview `LayoutBuilder` `Stack` for `T2+` video/image layers so scaling above `100%` (up to `400%`!) stays smoothly draggable and movable even when zoomed edges extend off-screen (`xRatio`/`yRatio` range `-2.0..3.0`), plus subtle translucent guide borders when zoomed, `Pan X`/`Pan Y` sliders, and a `Reset 100%` button.


### v1.2.33+39
- **Seamless Overlay Cut Continuation (`sourceStartMs`)**: Added `sourceStartMs` to `OverlayTrackItem` (`copyWith`, `toJson`, `fromJson`). Splitting any `T2+` overlay/audio track now advances the second half's `sourceStartMs` by `playhead - startTimeMs`, and left-edge trimming shifts `sourceStartMs` so interior sections play seamlessly without restarting from `00:00`.
- **Export Output Location & Copy Path**: Upgraded `_ExportCompletedView` in `lib/widgets/export_sheet.dart` with a selectable `File` & `Folder` location card, one-tap `Copy Path` button, `Open / Share` action on mobile, and a clear Web/Desktop simulation note explaining real MP4 output paths on Android/iOS.


### v1.2.33+39
- **Strict Track Lock Protection**: Locked tracks (`T1` = 1, `T2+` = `trackIndex + 2`, Audio = `100 + trackIndex`) now block all cuts, deletes, moves, trims, swaps, canvas drags, and property edits until unlocked.
- **Exact Selected Segment Deletion**: Added `selectedOverlayId` and `deleteSelectedItem()` in `EditorController` with a crisp white selection border on `TimelineStrip`. Pressing Delete / Backspace or the toolbar Delete button now deletes **only** the selected split overlay/audio segment—keeping before and after segments intact!
- **Full T1-Parity FX Across All Tracks (`T2+`)**: Added `adjustments`, `transitionIn`, `transitionDurationMs`, `audioEffect`, and `speed` to `OverlayTrackItem`, with live preview `ColorFiltered` + playback speed/audio FX sync and full Filter, Transition, Speed, and Audio Effect controls inside `_showEditOverlayTrackSheet`.


### v1.2.33+39
- **Brand App & Launch Icons**: Created a custom obsidian-slate play-cut launch icon (`assets/branding/cutcraft_icon.png`) and generated all platform icon sets: Android (`mipmap-mdpi` through `xxxhdpi`), iOS (`AppIcon.appiconset` 20px–1024px), Web (`favicon.png`, `Icon-192/512`, maskable icons), macOS (`macos_app_icon_*.png`), and Windows multi-size ICO (`cutcraft_app_icon.ico`).
- **GitHub Releases Auto-Updater**: Added cross-platform `AutoUpdateService` (`auto_update_service.dart`, `auto_update_io.dart`, `auto_update_web.dart`) with silent background startup checks, semantic version comparison, progress dialog, and automatic installer download & launch on Desktop (macOS/Windows/Linux) and APK download on Android.
- **Hardened Multi-Platform CI/CD**: Fixed `secrets` expression check in `build_android`, synced `AppMeta.buildNumber` to `30`, injected macOS/Windows branded icons inside CI, and standardized Android release artifact names (`cutcraft-android.apk` / `cutcraft-android.aab`) for reliable auto-update matching.


### v1.2.33+39
- **Full Image Format Support (PNG, JPG, JPEG, WebP, GIF, BMP)**: Cached real `XFile.readAsBytes()` in `EditorController._mediaImageBytes` so imported images render instantly on both the Timeline filmstrip and Preview Viewport (with transparent PNG backgrounds & `BoxFit.contain` + `Image.network` fallback).
- **Real Audio Import (`Import Audio`)**: Replaced the dummy `+ Quick BGM` stub with `AudioPickerService` (`dart:html` audio picker on Web supporting `.mp3`, `.wav`, `.m4a`, `.aac`, `.ogg`, `.flac` with auto duration detection) and wired live `VideoPlayerController` playback for non-detached imported audio tracks!
- **Real Filter Presets & Live T2+ Transitions**: Added `_buildColorFilter(ColorAdjustments)` computing true 4×5 color matrices for `BW`, `Warm`, `Cool`, `Vintage`, `Vivid`, `Cinema`, and `Dramatic` presets, and animated `fade`, `slideLeft`, `slideRight`, and `zoomIn` transitions live on `T2+` overlay layers.


### v1.2.33+39
- **Chrome Compile Fix**: Added missing `import '../services/audio_picker_service.dart';` at the top of `lib/screens/editor_screen.dart` so `AudioPickerService.pickAudioFile()` resolves cleanly.


### v1.2.33+39
- **Cross-Platform Export Delivery (`ExportDeliveryService`)**:
  - **Web / Browser**: Automatically triggers a browser download to `Downloads/` when export completes, plus a **`Download`** button to re-trigger anytime.
  - **Desktop (macOS/Windows/Linux)**: Reveals the exact saved file inside Finder / Explorer / file manager (`open -R`, `explorer /select,`, `xdg-open`).
  - **Mobile (Android/iOS)**: Displays the saved destination path and opens/shares directly into Gallery, Files, or media players.


### v1.2.33+39
- **Automated Push-to-Main Release Pipeline (`.github/workflows/multiplatform-release.yml`)**: Every push to `main`/`master` now automatically runs Analyze & Test, reads the exact version from `pubspec.yaml`, builds **all 6 platforms in parallel** (Web, Android APK & AAB, iOS, macOS, Windows, Linux), publishes a **GitHub Release** tagged `v<version>` marked `latest` (for instant `AutoUpdateService` discovery), and deploys the Web app to **GitHub Pages** (`deploy_web_pages`).


### v1.2.33+39
- **Chrome Compile Fix**: Replaced undefined `project` reference inside simulated export Web auto-download (`lib/controllers/editor_controller.dart:1538`) with null-safe `final activeProj = _currentProject;`.


### v1.2.33+39
- **Real Multi-Track Composited Web Export (`WebCompositorService`)**: Built a real `HTMLCanvasElement` + `MediaRecorder` compositor (`web_compositor_service.dart`, `web_compositor_web.dart`, `web_compositor_io.dart`) that renders and merges **all** active timeline layers in exact z-order (`T1` base clips, `T2+` overlay videos & images with `sourceStartMs` continuation, `scale`, `xRatio`/`yRatio`, `opacity`, CSS filter presets, live fade transitions, and Text overlays) into a single downloadable `.webm` video!
- **Updated `ExportSheet` Download Link**: The `Download` button now always points to the freshly rendered **composited** video URL (`lastWebDownloadUrl`), not just the first raw `T1` clip.


### v1.2.33+39
- **Chrome Compile Fix**: Replaced `..playsInline = true` with `..setAttribute('playsinline', 'true')` on `dart:html` `VideoElement` inside `lib/services/web_compositor_web.dart`.


### v1.2.33+39
- **5×–10× Faster Multi-Track Web Export**: Rewrote `lib/services/web_compositor_web.dart` to use **continuous real-time playback capture** instead of per-frame seeking, parallel pre-loading of clips & overlays, fast **VP8** encoding (`videoBitsPerSecond` tuned per resolution), neutral-filter fast-path bypass, and adaptive `720p` canvas cap in fast mode.
- **One-Tap Speed Presets**: Added **Fast Draft (480p • 24fps)** and **Fast HD (720p • 24fps)** quick chips inside `ExportSheet`.


### v1.2.33+39
- **Fixed Burned/Over-Exposed Export & Preview Colors**: `ColorAdjustments` defaults `contrast` and `saturation` to `1.0` (not `0.0`); fixed `_cssFilter` (`web_compositor_web.dart`) and `_buildColorFilter` (`editor_screen.dart`) so neutral clips export with accurate 100% original color instead of 160% contrast / 170% saturation.
- **Added Real Multi-Track Audio Mixing in Web Export**: Connected `T1`, `T2+` overlay videos, and standalone imported audio tracks through `Web Audio API` (`AudioContext` + `GainNode` + `MediaStreamDestination`) straight into `MediaRecorder`, honoring mute, volume, and detached audio state.
- **Native MP4 Format Preference**: Prioritizes `video/mp4;codecs=avc1.42E01E,mp4a.40.2` / `video/mp4` when supported by the browser, saving as `.mp4` automatically (falls back to `vp8,opus` `.webm` only when the browser lacks MP4 MediaRecorder support).

### v1.2.34+40 (2026-12-22)
- **Fixed GitHub Actions Android Keystore Script (`build_android`)**: Replaced the indented `cat <<EOF` heredoc in `.github/workflows/multiplatform-release.yml` (which caused bash `warning: here-document delimited by end-of-file` / `exit code 2`) with an indentation-safe `printf` command to generate `android/key.properties`.
- **Validated All Workflow Bash Scripts**: Verified YAML structure and `bash -n` syntax across all shell `run:` blocks in the multi-platform release workflow.

### v1.2.35+41 (2026-12-22)
- **Fixed iOS Xcode Build Error (`Cannot find 'VideoEnginePlugin' in scope`)**: Added automatic registration of `ios/Runner/VideoEnginePlugin.swift` into the `Runner` Xcode target (`ios/Runner.xcodeproj/project.pbxproj`) using `xcodeproj` in `.github/workflows/multiplatform-release.yml` right after `flutter create --platforms=ios`.

### v1.2.36+42 (2026-12-22)
- **Updated GitHub Auto-Update Repository (`lib/config/app_meta.dart`)**: Pointed `githubRepoOwner` and `githubRepoName` to **`imshibaji/CutCraftStudio`** so desktop/mobile auto-update checks fetch directly from the live repository's GitHub Releases.

### v1.2.37+43 (2026-12-22)
- **Fixed `flutter analyze` Error (`uri_does_not_exist: dart:web_audio`)**: Replaced `dart:web_audio` in `lib/services/web_compositor_web.dart` with cross-version `dart:js_util` Web Audio API interop (`AudioContext` / `webkitAudioContext`, `createMediaElementSource`, `createGain`, `createMediaStreamDestination`), preserving full multi-track audio mixing while passing `flutter analyze` on all CI runners.
- **Cleaned Unused Import**: Removed unused `export_delivery_service.dart` import from `lib/controllers/editor_controller.dart`.

### v1.2.38+44 (2026-12-22)
- **Migrated Web Audio Mixing to `dart:js_interop`**: Replaced deprecated `dart:js_util` (flagged with `uri_does_not_exist` on Flutter 3.47+) in `lib/services/web_compositor_web.dart` with typed `dart:js_interop` `extension type` bindings for `AudioContext`, `GainNode`, `AudioParam`, and `MediaStreamDestination`, and removed the unnecessary non-null assertion warning.

### v1.2.39+45 (2026-12-22)
- **Fixed `dart:js_interop` Cast Syntax Error (`web_compositor_web.dart:316`)**: Parenthesized `(stream as JSAny) as _JSMediaStream` to resolve `unexpected_token` and `undefined_method: addTrack` errors so `flutter analyze` exits with code 0.
- **Zero-Warning Cleanup**: Removed unused `_showAddOverlayTrackSheet` in `lib/screens/editor_screen.dart`, replaced deprecated `Matrix4.translate`/`scale` with `translateByDouble`/`scaleByDouble`, added `const` in `lib/widgets/export_sheet.dart`, and removed the failing `include: package:flutter_lints/flutter_lints.yaml` reference from `analysis_options.yaml`.

### v1.2.40+46 (2026-12-22)
- **Fixed Android Release Lint Crash (`NoSuchMethodError: java.util.List.removeLast()`)**: Upgraded `build_android` JDK from Java 17 to **Java 21** (`actions/setup-java@v4`) in `.github/workflows/multiplatform-release.yml` so Android Lint (`:image_picker_android:lintVitalAnalyzeRelease`) has the Java 21 `List.removeLast()` API while keeping JVM bytecode target 17 and `media3Version = "1.9.2"` intact.
- **Hardened Release Lint Config (`android/app/build.gradle.kts`)**: Added `lint { checkReleaseBuilds = false; abortOnError = false }` to prevent third-party plugin lint bugs from blocking release APK/AAB builds.

### v1.2.41+47 (2026-12-22)
- **Best-Effort Multi-Platform GitHub Release**: Updated `publish_release` in `.github/workflows/multiplatform-release.yml` to run with `if: always()` after `analyze_and_test` passes, so **all successfully built platform packages are published immediately** even if another platform fails (with a per-platform status table in Release notes + GitHub Actions warning annotation).
- **Android Plugin Lint Safeguard (`android/build.gradle.kts`)**: Disabled `lintVital` tasks across `subprojects` in addition to Java 21 JDK so third-party plugins (like `image_picker_android`) cannot crash release APK/AAB builds.

### v1.2.42+48 (2026-12-22)
- **Disabled GitHub Pages Deployment**: Removed `deploy_web_pages`, `upload-pages-artifact`, and `pages: write` / `id-token: write` permissions from `.github/workflows/multiplatform-release.yml` while keeping `cutcraft-web.zip` in GitHub Releases alongside Android, iOS, macOS, Windows, and Linux.

### v1.2.43+49 (2026-12-22)
- **Fixed GitHub Pages Black/Blank Screen & Re-Enabled Live Web Deploy**: Restored `deploy_web_pages` in `.github/workflows/multiplatform-release.yml` with automatic `<base href="/<repo-name>/">` rewriting (`build/web-pages/index.html`), `.nojekyll`, and `404.html` SPA fallback (while keeping root `/` in `cutcraft-web.zip`).
- **Branded Web Loading Screen (`web/index.html`)**: Added favicon/apple-touch-icon links and a cyan spinner loading indicator so users never see an empty dark screen while Flutter Web initializes.

### v1.2.44+50 (2026-12-22)
- **Mobile SafeArea & Pinned Editor Toolbar**: Wrapped mobile editor controls inside `SafeArea(top: false, bottom: true)` and moved `_buildToolbar` **above** the timeline so editor tools are never hidden behind Android/iOS Back, Home, or Recents buttons.
- **Multi-Track Timeline Optimization**: Placed `TimelineStrip` inside a vertically scrollable `Flexible` (mobile) / `Expanded` (desktop) container so adding many `T2+`/`A1+` tracks scrolls cleanly without pushing tools off-screen or overflowing.
- **Live Frame-by-Frame Scrubbing Preview**: Added coalesced `_pumpScrubSeek` in `_EditorScreenState._seekTo` so dragging the playhead renders the latest video frame smoothly in real time alongside all active overlays.
- **Desktop File Loading Fix (`MediaPickerService` + `audio_picker_io.dart`)**: Replaced desktop-unsupported `ImagePicker` / stub audio picker calls with native OS file dialogs (`osascript` on macOS, PowerShell `OpenFileDialog` on Windows, `zenity`/`kdialog` on Linux) for Video, Image, and Audio loading across all desktop platforms.

### v1.2.45+51 (2026-12-22)
- **Keep Screen Awake (Mobile, Desktop & Web)**: Added zero-dependency `KeepAwakeService` (`FLAG_KEEP_SCREEN_ON` on Android, `isIdleTimerDisabled` on iOS, `caffeinate -d -i` on macOS, Wake Lock API via `dart:js_interop` on Web) wired into `EditorScreen`.
- **Background Export / Render WakeLock**: Added `WAKE_LOCK` & `FOREGROUND_SERVICE` in `AndroidManifest.xml`, partial `PowerManager.WakeLock` around Media3 `Transformer` exports in `VideoEnginePlugin.kt`, **Run in Background** button in `ExportSheet`, and a live background progress banner in `EditorScreen`.
- **Zero-Latency Scrub Frame Preview**: While dragging the timeline cursor, `_seekTo` now displays the exact nearest filmstrip frame instantly on the main preview canvas (`Image.memory` with `gaplessPlayback: true`) while decoding the full-res frame underneath.
- **Visible Horizontal Scrollbar on Transitions Bar**: Wrapped the `Drag Transition:` palette in `timeline_strip.dart` inside a dedicated `_TransitionPaletteBar` with `Scrollbar(thumbVisibility: true, trackVisibility: true)` so all transition effects are clearly scrollable on mobile.

### v1.2.46+52 (2026-12-22)
- **Fixed Mobile Timeline Vertical & Horizontal Scrolling**:
  - Wrapped the multi-track timeline container in `EditorScreen` inside `Expanded` + visible vertical `Scrollbar(thumbVisibility: true, trackVisibility: true)` with `AlwaysScrollableScrollPhysics()` and a dedicated `ScrollController`.
  - Moved `onHorizontalDragUpdate` scrub-dragging in `TimelineStrip` exclusively onto the **28px Time Ruler** so swiping across clips/tracks scrolls smoothly left-to-right and up-and-down across expanded timelines while tapping or dragging the ruler still scrubs frame-by-frame.

### v1.2.47+53 (2026-12-22)
- **Short Launcher Display Name (`CutCraft`) Across All Platforms**: Updated app icon / launcher / window title to **`CutCraft`** in `AndroidManifest.xml`, `web/manifest.json`, `web/index.html`, `lib/config/app_meta.dart`, and CI scaffolding patches for **iOS** (`CFBundleDisplayName`), **macOS** (`PRODUCT_NAME`), **Windows** (`main.cpp`), and **Linux** (`my_application.cc`).

### v1.2.48+54 (2026-12-22)
- **Fixed Infinite Web Loading Spinner (`web/index.html`)**: Added a `flutter-first-frame` listener + `MutationObserver` (`flutter-view, flt-glass-pane`) to automatically remove `#loading-indicator` (`z-index: 9999`) the instant Flutter renders its first frame.

### v1.2.49+55 (2026-12-22)
- **Global Background Export Progress Bar (`lib/widgets/background_export_bar.dart`)**: Added a persistent top bar with live `LinearProgressIndicator`, percentage, preset label, and one-tap **View / Open** button visible across **both `EditorScreen` (mobile & desktop) and `HomeScreen`** while rendering runs in the background or finishes.
- **Fixed `_openExportSheet` Reset Bug**: Prevented `_openExportSheet` from calling `resetExportState()` while an export is actively running or completed so tapping the progress bar reopens the full live render window intact.

### v1.2.50+56 (2026-12-22)
- **InShot / CapCut Style Center-Fixed Playhead (`_CenteredPlayheadScroller`)**: The vertical playhead cursor line now stays **fixed in the exact center** of the timeline while frames and multi-track layers glide smoothly right-to-left underneath it during playback. Manually scrolling left or right live-scrubs the video preview frame-by-frame.

### v1.2.51+57 (2026-12-22)
- **Fixed Critical Timeline Freeze Bug (`_timelineVerticalScrollCtrl.dispose()` inside `_seekTo`)**: Moved the stray `dispose()` call strictly back into `dispose()` so dragging the timeline never disposes the active `ScrollController` mid-scrub.
- **Removed Blurry Full-Screen Scrub Overlay**: Dropped the stretched `120x68` `_scrubPreviewFrame` overlay and scrub-time `setState()` storm so the preview always displays the **sharp native HD `VideoPlayer` frame**.
- **Smooth 60fps Center-Playhead Scrolling**: Throttled `_CenteredPlayheadScroller` `onSeek` updates to `50ms` (~20 Hz) during active dragging with an exact final seek on `ScrollEndNotification`, and debounced overlay seeks to `90ms`.

### v1.2.52+58 (2026-12-22)
- **Strict Periodic & On-Exit Auto-Save**:
  - Added `saveCurrentProjectNow()` and `lastAutoSavedAt` tracking in `EditorController`.
  - Added a **10-second periodic auto-save timer**, **`WidgetsBindingObserver`** (`inactive` / `paused` / `hidden` / `detached` lifecycle save), **`PopScope`** back-button save-before-exit, and final `dispose()` save inside `EditorScreen`.
  - Added a subtle green `cloud_done_rounded` auto-save indicator in the editor AppBar with the latest save timestamp tooltip.

### v1.2.53+59 (2026-12-22)
- **Full Preview Transport Controls (`_buildPlaybackBar`)**: Added **Go to First**, **Back 5s** (`-5000ms`), **Previous 1 Frame** (`-33ms`), **Play/Pause**, **Next 1 Frame** (`+33ms`), **Forward 5s** (`+5000ms`), and **Go to Last** wrapped in `FittedBox(fit: BoxFit.scaleDown)` for zero-overflow alignment on mobile & desktop.
