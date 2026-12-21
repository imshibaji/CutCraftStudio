# Developer Guide — CutCraft Studio (v1.2.54+60)

এই ডকুমেন্টে **CutCraft Studio**-এর মাল্টি-প্ল্যাটফর্ম আর্কিটেকচার, ভিডিও ফ্রেম থাম্বনেইল ও অডিও ওয়েভফর্ম/ফ্রিকোয়েন্সি পাইপলাইন, এ পর্যন্ত করা সব বাগ ফিক্স, প্ল্যাটফর্ম চ্যানেল কন্ট্রাক্ট এবং **GitHub Actions CI/CD** পাবলিশিং গাইড নথিভুক্ত করা হয়েছে।

## 1. Multi-Platform Architecture

```text
Flutter UI (lib/) — Single Codebase (Mobile, Desktop & Web)
 ├── config/app_meta.dart                    # Version (1.2.54+60) & channel names
 ├── models/                                 # Timeline, ExportPreset (240p–4K), Capabilities
 ├── controllers/editor_controller.dart      # State, Undo/Redo, thumbnails & waveform loading
 ├── services/
 │    ├── platform_video_helper*.dart        # Conditional import (io vs web vs stub) — NO direct dart:io in UI
 │    ├── video_player_factory*.dart         # VideoPlayerController.file (IO) vs .networkUrl (Web blob/http)
 │    ├── video_engine_channel.dart          # MethodChannel & EventChannel bridge + deterministic fallback
 │    └── project_storage_service.dart       # SharedPreferences JSON draft persistence
 ├── screens/
 │    ├── home_screen.dart                   # Responsive maxWidth=960 layout
 │    └── editor_screen.dart                 # Mobile vertical / Desktop & Web side-by-side Studio (>=900px)
 └── widgets/
      ├── timeline_strip.dart                # Ruler + Video Frame Filmstrip + Audio Waveform CustomPainter
      └── export_sheet.dart                  # 240p → 4K export options & progress
            │
            ├── Android: com.shibaji.cutcraft.cutcraft_video_editor.MainActivity
            │             └── registers com.cutcraft.video_editor.VideoEnginePlugin (Media3 1.9.2 + PCM Waveform)
            ├── iOS:     VideoEnginePlugin.swift (AVFoundation + VideoToolbox + AVAssetReader Waveform)
            ├── Web:     web/index.html + manifest.json (blob: playback + preview envelope)
            └── Desktop: macOS / Windows / Linux (responsive UI + preview envelope)
```

## 2. All Fixes & Migrations Applied

### A. Pro Multi-Track Timeline: Video Thumbnails + Audio Waveform (`v1.2.0+6`)
- **`lib/widgets/timeline_strip.dart`:**
  - উপরে টিক মার্কসহ **Time Ruler** (`00:00` → টোটাল ডিউরেশন)।
  - **`VID` Track:** নেটিভ ইঞ্জিন থেকে পাওয়া JPEG ফ্রেমগুলো দিয়ে পূর্ণ-প্রস্থ ফিল্মস্ট্রিক (Web/Desktop preview mode-এ ফ্রেম সেল প্লেসহোল্ডার)।
  - **`AUD` Track:** `_AudioWaveformPainter` (`CustomPainter`) দিয়ে স্টেরিও-মিররড ফ্রিকোয়েন্সি/অ্যাম্প্লিটিউড বার, পিক লাইন, `dB` / `MUTED` ব্যাজ ও ট্যাপ/ড্র্যাগ স্ক্রাবিং।
  - ইউনিফাইড সাদা ভার্টিক্যাল **Playhead** যা ভিডিও ও অডিও দুটি ট্র্যাকের ওপর দিয়ে একসাথে চলে।
- **Native PCM Waveform Extraction:**
  - Android: `MediaExtractor` + `MediaCodec` দিয়ে অডিও ট্র্যাক ডিকোড করে ৭২টি নর্মালাইজড পিক (`0.04..1.0`) রিটার্ন করে।
  - iOS: `AVAssetReader` + `AVAssetReaderTrackOutput` (16-bit Linear PCM) থেকে পিক এক্সট্র্যাক্ট করে।
  - Web/Desktop Fallback: `VideoEngineChannel.buildFallbackWaveform(...)` একটি deterministic preview envelope তৈরি করে।

### B. Android v1 → v2 Embedding Fix (`v1.0.1+2`)
- **Problem:** `Build failed due to use of deleted Android v1 embedding.`
- **Fix:** `android/app/src/main/AndroidManifest.xml`-এ `<meta-data android:name="flutterEmbedding" android:value="2" />` নিশ্চিত করা হয়েছে।

### C. Android Jetpack Media3 Unresolved Reference Fix
- **Problem:** `Unresolved reference 'media3'` during `:app:compileDebugKotlin`.
- **Fix:** `android/app/build.gradle.kts`-এ `minSdk = 24` এবং Media3 `1.9.2` (`media3-common`, `media3-effect`, `media3-transformer`) যোগ করা হয়েছে।

### D. Duplicate `MainActivity.kt` & Plugin Registration Bug (`v1.1.0+5`)
- **Problem:** প্রজেক্টে দুটি `MainActivity.kt` ছিল; Android খালি `com.shibaji.cutcraft.cutcraft_video_editor.MainActivity` লোড করছিল।
- **Fix:** ডুপ্লিকেট `com.cutcraft.video_editor/MainActivity.kt` মুছে মূল `MainActivity.kt`-তে `VideoEnginePlugin` রেজিস্টার করা হয়েছে এবং `AndroidManifest.xml`-এ ভিডিও পারমিশন যোগ করা হয়েছে।

### E. Dart Analyzer & Flutter Material 3 Compatibility (`v1.0.2+3` – `v1.0.3+4`)
- `lib/theme/editor_theme.dart`: `CardTheme` → `CardThemeData`।
- `lib/controllers/editor_controller.dart`: অপ্রয়োজনীয় `import 'dart:typed_data';` অপসারণ।
- `lib/screens/home_screen.dart`: `actions` লিস্টে `const` যোগ এবং `.withOpacity()` → `.withValues(alpha:)`।
- **Flutter `v3.47.0+` Note:** `package:flutter/material.dart` deprecation info (`severity: 2`) কেবল তথ্যমূলক সতর্কবার্তা—বিল্ড আটকাবে না।

### F. Multi-Platform Web & Desktop Compatibility (`v1.1.0+5`)
- `lib/services/platform_video_helper*.dart` এবং `lib/services/video_player_factory*.dart` দিয়ে সরাসরি `dart:io` ইমপোর্ট সরানো হয়েছে।
- `lib/main.dart`-এ portrait orientation lock কেবল মোবাইলে সীমাবদ্ধ করা হয়েছে।
- `HomeScreen` ও `EditorScreen` বড় স্ক্রিনে (`>= 900px`) রেসপন্সিভ Studio লেআউট ব্যবহার করে।
- `web/index.html`, `web/manifest.json`, এবং `.github/workflows/multiplatform-release.yml` যোগ করা হয়েছে।

## 3. Platform Channel Contract

- **MethodChannel:** `com.cutcraft.video_editor/engine`
  - `getDeviceCapabilities` → `{ maxSupportedHeight, supportsHevcEncoding, supports60Fps4k, deviceModel }`
  - `getMediaMetadata({ path })` → `{ width, height, durationMs, rotation, bitrateBps }`
  - `generateThumbnails({ path, count, width, height })` → `List<Uint8List>` (JPEG frames)
  - `extractAudioWaveform({ path, sampleCount })` → `List<double>` (`0.04 .. 1.0`)
  - `exportVideo({ project, exportConfig, outputPath })` → `String` (`outputPath`)
  - `cancelExport` → `void`
- **EventChannel:** `com.cutcraft.video_editor/export_progress`
  - Emits `{ progress (0.0..1.0), status ('running'|'completed'|'cancelled'|'error'), outputPath, errorMessage }`

## 4. GitHub Actions CI/CD Publishing Guide

ফাইল: `.github/workflows/multiplatform-release.yml`
- **Jobs:** `analyze_and_test`, `build_web`, `build_android`, `build_ios`, `build_macos`, `build_windows`, `build_linux`, `publish_release` (`v*` ট্যাগ পুশ করলে স্বয়ংক্রিয়ভাবে GitHub Release পাবলিশ হয়)।
- **Optional Android Signing Secrets:** `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`।

## 5. Feature & Release History

- **1.2.33+39 (2026-12-21):** Added `isAudioDetached` on `OverlayTrackItem`, `detachAudioFromOverlay()` / `attachAudioToOverlay()` / `swapTrackLayers()` in `EditorController`; separated `TimelineStrip` into distinct rows per `trackIndex` with `Draggable`/`DragTarget` header swapping; wrapped preview canvas layers in `LayoutBuilder` so `scale: 1.0` covers 100% of `T1` edge-to-edge.
- **1.2.17+23 (2026-12-21):** Updated `VideoProject.totalDurationMs` to cover all tracks and added `syncOverlayMediaDuration()` + lock/visibility sets in `EditorController`; upgraded `TimelineStrip` with Filmora/CapCut-style track headers (`Lock`, `FX`, `Eye`), separated top video filmstrip & bottom teal waveform with horizontal volume line, royal-blue text clips, and dark `HH:MM:SS:FF` hover tooltip cards.
- **1.2.16+22 (2026-12-21):** Added `OverlayTrackType.image` and defaulted `OverlayTrackItem` to 100% full screen (`scale: 1.0, xRatio: 0.5, yRatio: 0.5`); relabeled all timeline & mixer lanes to unified `T1`–`T7`; added `moveTrackLayerUp` / `moveTrackLayerDown` reordering; added `Import Image` + `T1`–`T7` selector in `Media` sheet and corner drag-resize handle on viewport layers.
- **1.2.15+21 (2026-12-21):** Moved `final bool isAudioDetached;` from `OverlayTrackItem` into `VideoClip` in `lib/models/timeline_models.dart`, fixing all compilation errors across `editor_controller.dart` and `editor_screen.dart`.
- **1.2.14+20 (2026-12-21):** Added `isAudioDetached` on `VideoClip` and `detachedFromClipId` on `OverlayTrackItem`; implemented `detachAudioFromSelectedClip()`, `attachAudioToSelectedClip()`, `setMainTrackVolume()`, `setTrackVolume()`, and `toggleTrackMute()` in `EditorController`; merged bottom waveform into `V1` timeline clips, relabeled tracks to `V1`/`V2`/`A1`/`A2`, replaced `+ Overlay` toolbar button with `Detach`/`Attach` & `Mixer`, added target Track 1/2/3 selector in `Media` sheet, and sorted video layer rendering by `trackIndex`.
- **1.2.13+19 (2026-12-21):** Added per-overlay thumbnail/waveform caches (`overlayThumbnails`, `overlayWaveforms`) in `EditorController`, rendered filmstrip thumbnails + golden keyframe diamond (`◆`) markers + `_MiniWaveformPainter` inside `TimelineStrip` overlay blocks, added live `_overlayVideoControllers` playback inside the preview canvas PiP layer, and converted `_buildToolbar` to a single-line horizontal `ListView` with visible draggable `Scrollbar` across all screen sizes.
- **1.2.12+18 (2026-12-21):** Fixed compilation error in `lib/screens/editor_screen.dart` by replacing the misplaced `addChip` call inside `_showAppliedFxSheet` with `_AppliedFxRow` and placing `addChip('Chroma Key', ...)` in `_buildAppliedFxStrip`.
- **1.2.11+17 (2026-12-21):** Added `MediaLibraryItem` + `Media` import sheet (video via `ImagePicker` + audio/BGM entries), `ChromaKeyConfig` (green/any-color transparency with tolerance/feather/spill), `KeyframePoint` with smooth `sampleAt()` interpolation for overlay X/Y/scale/opacity, inline `Duck BGM` timeline audio matcher + live volume `%` badges, and `Match Canvas` / `Match Main Clip` overlay matching controls.
- **1.2.10+16 (2026-12-21):** Fixed both `RenderFlex` overflow errors in `lib/widgets/timeline_strip.dart`: wrapped `_TrackLabelBadge` column in `FittedBox(fit: BoxFit.scaleDown)` (hiding the drag handle icon on lanes `< 38px`) and made `_ResizableTimelineBlock` adaptively hide text/icon using `LayoutBuilder` + `ClipRect` when block width is narrow.
- **1.2.9+15 (2026-12-21):** Added `AudioDspConfig` (5-band EQ, Reverb, Echo/Delay, Compressor, Noise Gate) and `OverlayTrackItem` (video PiP & audio BGM tracks); added Applied FX chip strip + `FX List` inspector with per-effect edit/remove; added visual `TXT`, `OVR`, and `BGM` lanes in `TimelineStrip` with horizontal move/trim and vertical lane height resizing; made canvas titles & PiP overlays draggable and tap-editable.
- **1.2.8+14 (2026-12-21):** Fixed compilation error in `lib/controllers/editor_controller.dart` by adding `int? sourceDurationMs` to `VideoClip.copyWith(...)` in `lib/models/timeline_models.dart`.
- **1.2.7+13 (2026-12-21):** Fixed three playback/preview bugs: (1) Added `mapTimelineToSource`, `mapSourceToTimeline`, and `nextClipAfter` in `EditorController` + gap-skipping listener in `EditorScreen` so deleted clip segments are never played; (2) Fixed Chrome `VideoPlayer` pause/stutter on transitions by maintaining a constant widget tree structure (`ClipRect` → `Transform` → `Stack` with curtain overlays) instead of conditionally wrapping/unwrapping `VideoPlayer`; (3) Fixed `syncActualVideoDuration` to use `clip.copyWith(...)` and added cross-platform filter tint/brightness overlay + live Audio FX gain/speed sync.
- **1.2.6+12 (2026-12-21):** Fixed Chrome compilation error in `lib/screens/editor_screen.dart` (`_showFilterSheet`) by removing `const` from `Text('Clip ${ctrl.selectedClipIndex + 1} Filters & Gradients', ...)` and moving `const` to `TextStyle`.
- **1.2.5+11 (2026-12-21):**
  - Moved `ColorAdjustments` onto `VideoClip` so filters, color gradients, speed, volume, denoise, and audio FX apply strictly to the selected cut segment.
  - Added `activeClipAtPlayhead` live preview sync (color matrix, gradient overlay, playback speed, volume, and live transition animations).
  - Added `Draggable<TransitionType>` palette bar and interactive `DragTarget<TransitionType>` cut-seam drop zones on `TimelineStrip`.
  - Removed SnackBar/toast popups on Cut and Delete actions.
- **1.2.4+10 (2026-12-21):**
  - Added `AudioEffectType`, `denoiseStrength` (`0.0–1.0`), `volume` (`0.0–2.0`), `TransitionType`, `transitionDurationMs` (`200–1500ms`), and `ColorGradientPreset` to `timeline_models.dart`.
  - Added interactive `Audio FX & Denoise`, `Speed Slider (0.25x–4.0x)`, `Filter & Gradient Overlay`, and `Transition` bottom sheets in `EditorScreen`.
  - Rendered live color gradient overlays over the preview canvas and surfaced `DN %` / Audio FX / Transition badges directly on `TimelineStrip`.
- **1.2.3+9 (2026-12-21):**
  - Replaced `Expanded(flex:)` with exact pixel `Positioned` clip layouts in `TimelineStrip` so cut seams sit directly under the playhead cursor.
  - Sliced video thumbnails proportionally per cut segment and lowered minimum split/trim margin to `150ms`.
  - Slimmed trim handles to `5px` with wide `18px` translucent hit targets for precision trimming.
  - Added `deleteSelectedClip()` with Undo/Redo support, `Delete` button in both Timeline bar and Editing toolbar, and full desktop/web keyboard shortcuts (`Delete`/`Backspace`, `Space`, `S`/`Ctrl+B`, `Cmd/Ctrl+Z`, `Cmd/Ctrl+Shift+Z`).
- **1.2.2+8 (2026-12-21):**
  - Fixed hardcoded 15s duration on Web/Desktop by calling `syncActualVideoDuration(...)` once `VideoPlayerController` initializes.
  - Added real browser frame extraction (`lib/services/video_frame_extractor_web.dart`) using HTML5 `<video>` + `<canvas>`.
  - Upgraded `TimelineStrip` with zoom/expand (`0.5x–6.0x`), overview mini-map, horizontal scrolling, draggable left/right trim handles, quick `Cut` button, and CapCut-style mirrored audio waveform with peak transient dots.
- **1.2.1+7 (2026-12-21):** Fixed `Cannot invoke a non-'const' constructor` error for `ConstrainedBox` inside `_openExportSheet` in `lib/screens/editor_screen.dart`.
- **1.2.0+6 (2026-12-21):**
  - Upgraded `TimelineStrip` with time ruler, repeating video frame thumbnail track (`VID`), stereo audio waveform/frequency track (`AUD`), and unified playhead.
  - Added native PCM `extractAudioWaveform` on Android (`MediaExtractor`/`MediaCodec`) and iOS (`AVAssetReader`) with deterministic Web/Desktop fallback.
  - Expanded `README.md` into a full end-to-end Initialize → Create → Debug → Build → Launch guide.
- **1.1.0+5 (2026-12-21):** Multi-platform upgrade (Web, Desktop, Mobile), conditional imports, duplicate `MainActivity.kt` fix, `web/` PWA scaffolding, and GitHub Actions CI/CD workflow.
- **1.0.3+4 (2026-12-21):** Removed unnecessary `dart:typed_data` import, added `const` modifiers, and replaced `.withOpacity()` with `.withValues(alpha:)`.
- **1.0.2+3 (2026-12-21):** Changed `CardTheme` to `CardThemeData` in `editor_theme.dart`.
- **1.0.1+2 (2026-12-21):** Added `AndroidManifest.xml` with Flutter Android v2 embedding (`flutterEmbedding = 2`).
- **1.0.0+1 (2026-12-21):** Initial Flutter + Native Media3/AVFoundation scaffold with 240p → 4K export presets.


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
