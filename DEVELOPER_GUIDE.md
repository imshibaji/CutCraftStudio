# Developer Guide — CutCraft (`v1.2.73+79`)

এই ডকুমেন্টে **CutCraft**-এর সম্পূর্ণ ফাইল স্ট্রাকচার, প্রতিটি ফাইলের দায়িত্ব, আন্তঃফাইল লিংক ও ডেটা ফ্লো, প্ল্যাটফর্ম চ্যানেল কন্ট্রাক্ট, এবং কোথায় কী ধরনের কোড আপডেট করতে হবে তার পূর্ণাঙ্গ গাইড দেওয়া হয়েছে।

---

## ১. Architecture & Data Flow Overview

```text
Flutter UI (lib/screens/, lib/widgets/)
   │  (watches Provider<EditorController>)
   ▼
EditorController (lib/controllers/editor_controller.dart)
   │  ├── Models (lib/models/): VideoProject, VideoClip, OverlayTrackItem,
   │  │                         TextOverlay, MaskOverlay, AudioDspConfig, ExportPreset
   │  ├── Services (lib/services/): Conditional imports (io / web / stub)
   │  │     ├── VideoEngineChannel  ──► MethodChannel / EventChannel
   │  │     ├── WebCompositorService ──► HTML5 Canvas + MediaRecorder + Web Audio
   │  │     ├── WhisperService       ──► Offline GGML model download & transcript parse
   │  │     ├── VoiceChangerService  ──► Built-in + SharedPreferences custom presets
   │  │     ├── ProjectStorageService ──► SharedPreferences JSON auto-save
   │  │     └── Pickers / KeepAwake / ExportDelivery / AutoUpdate
   │  ▼
Platform Native Bridges
   ├── Android: MainActivity.kt ──► VideoEnginePlugin.kt (Jetpack Media3 1.9.2 + PCM Waveform)
   ├── iOS:     AppDelegate.swift ──► VideoEnginePlugin.swift (AVFoundation + AVAssetReader)
   ├── Desktop: macOS / Windows / Linux (Native OS file pickers + caffeinate KeepAwake)
   └── Web:     web/index.html + manifest.json (blob: playback + Canvas/Web Audio export)
```

---

## ২. Complete File Structure & Responsibility Map

### ক. Core Entry, Config & Theme (`lib/`)
| ফাইল | লাইন | কাজ / দায়িত্ব |
| :--- | ---: | :--- |
| `lib/main.dart` | 42 | অ্যাপ এন্ট্রিপয়েন্ট; `MultiProvider` দিয়ে `EditorController` রেজিস্টার করে, মোবাইলে orientation সেট করে এবং `HomeScreen` ওপেন করে। |
| `lib/config/app_meta.dart` | 18 | অ্যাপের নাম (`CutCraft`), ভার্সন (`1.2.73` / `74`), MethodChannel/EventChannel নাম, এবং GitHub repo (`imshibaji/CutCraftStudio`) কনফিগ। |
| `lib/theme/editor_theme.dart` | 58 | ডার্ক থিম ও কালার কনস্ট্যান্ট। **বৈধ মেম্বারগুলো:** `bgDark`, `surface`, `surfaceElevated`, `border`, `accent`, `accentSoft`, `secondary`, `success`, `warning`, `textPrimary`, `textSecondary`, `darkTheme` (`EditorTheme.background` নেই!)। |

### খ. Data Models (`lib/models/`)
| ফাইল | লাইন | কাজ / দায়িত্ব |
| :--- | ---: | :--- |
| `lib/models/timeline_models.dart` | 1,175 | সব কোর মডেল: `CanvasAspectRatio`, `AudioEffectType` (১৫টি), `TransitionType`, `ColorGradientPreset`, `ColorAdjustments`, `AudioDspConfig` (5-band EQ, Reverb, Echo, Compressor, Noise Gate, **`pitchSemitones`**, **`modulationMix`**), `ChromaKeyConfig`, `KeyframePoint`, `MaskEffectType`, `MaskShape`, `MaskKeyframe`, `MaskOverlay`, `VideoClip`, `OverlayTrackItem` (`sourceStartMs`, `isAudioDetached`), `TextOverlay`, `MediaLibraryItem`, `VideoProject` (`markersMs`, `masks`, `totalDurationMs`)। |
| `lib/models/export_preset.dart` | 168 | `144p` (`256×144`, `350 kbps`) থেকে `4K` (`3840×2160`) পর্যন্ত সব এক্সপোর্ট প্রিসেট, FPS (`24/30/60`), কোডেক (`H.264`/`H.265`) এবং ফাইল সাইজ এস্টিমেটর। |
| `lib/models/device_capabilities.dart` | 38 | ডিভাইসের সর্বোচ্চ এক্সপোর্ট রেজোলিউশন, HEVC ও 4K60 সাপোর্ট মডেল। |

### গ. State & Business Logic (`lib/controllers/`)
| ফাইল | লাইন | কাজ / দায়িত্ব |
| :--- | ---: | :--- |
| `lib/controllers/editor_controller.dart` | 2,034 | অ্যাপের কেন্দ্রীয় `ChangeNotifier`। এতে আছে: Undo/Redo হিস্ট্রি, প্রজেক্ট CRUD ও 10s/on-exit Auto-Save (`saveCurrentProjectNow`), ক্লিপ/ওভারলে/টেক্সট/মাস্ক/মার্কার CRUD, `splitClipAtPlayhead()` (অল-ট্র্যাক স্প্লিট), `deleteSelectedItem()`, `detachAudioFromSelectedClip()` / `attachAudioToSelectedClip()`, `swapTrackLayers()`, `mapTimelineToSource()` / `mapSourceToTimeline(clipIndex, sourceMs)`, `detectSilences()` / `removeSilenceSegments()`, `detectSoundPatterns()`, থাম্বনেইল/ওয়েভফর্ম ক্যাশ (`_mediaImageBytes`, `overlayThumbnails`, `overlayWaveforms`), এবং এক্সপোর্ট পাইপলাইন (`startExport`). |

### ঘ. Screens — Modularized with Dart `part` / `part of` (`lib/screens/`)
> **নিয়ম:** `part` ফাইলগুলোর ভেতরে কখনো `import` লিখবেন না; সব `import` শুধু মূল `home_screen.dart` ও `editor_screen.dart`-এ থাকে। `setState` সরাসরি না ডেকে `_updateState(() { ... })` ব্যবহার করুন।

| ফাইল | লাইন | কাজ / দায়িত্ব |
| :--- | ---: | :--- |
| `lib/screens/home_screen.dart` | 383 | প্রজেক্ট হোম স্ক্রিন, নিউ প্রজেক্ট তৈরি, সেভড ড্রাফট লিস্ট, `_openingProjectId` ডাবল-ট্যাপ গার্ড, এবং `BackgroundExportBar`। |
| `lib/screens/home/home_actions.dart` | 44 | `part of` এক্সটেনশন: ভিডিও পিক, প্রজেক্ট ওপেন/ডিলিট অ্যাকশন হেল্পার। |
| `lib/screens/home/home_update_dialog.dart` | 113 | `part of` এক্সটেনশন: `AutoUpdateService` ডাউনলোড প্রোগ্রেস ও আপডেট প্রম্পট ডায়ালগ। |
| `lib/screens/editor_screen.dart` | 393 | এডিটর স্ক্রিনের মূল শেল, স্টেট ফিল্ড, লাইফসাইকেল (`WidgetsBindingObserver`, `PopScope`), 10s Auto-Save টাইমার, এবং সব `part` ইমপোর্ট। |
| `lib/screens/editor/editor_playback_sync.dart` | 397 | প্লে/পজ, `_seekTo`, `_pumpScrubSeek`, গ্যাপ-স্কিপিং, ওভারলে ভিডিও/অডিও কন্ট্রোলার সিঙ্ক ও অডিও/স্পিড প্রয়োগ। |
| `lib/screens/editor/editor_preview_canvas.dart` | 559 | মেইন প্রিভিউ ক্যানভাস (`LayoutBuilder`), `T1` + `T2+` লেয়ার (`15%–400%` জুম/প্যান ও কর্নার রিসাইজ), ট্রানজিশন অ্যানিমেশন, টেক্সট ও `MaskOverlayLayer`। |
| `lib/screens/editor/editor_toolbar_fx.dart` | 259 | সিঙ্গেল-লাইন স্ক্রলেবল এডিটর টুলবার (`Cut`, `Delete`, `Mask`, `Silence`, `Smart Cut`, `Audio FX`, `Mixer`, `Marker`, ইত্যাদি) ও Applied FX চিপ স্ট্রিপ। |
| `lib/screens/editor/editor_sheets_visual.dart` | 575 | ফিল্টার/গ্রেডিয়েন্ট/কালার অ্যাডজাস্টমেন্ট, ট্রানজিশন, স্পিড, ক্রোমা কি এবং Applied FX ইন্সপেক্টর বটম শিট। |
| `lib/screens/editor/editor_sheets_audio.dart` | 645 | **Pro Audio DSP শিট:** Volume, Denoise, Audio FX, **`_VoiceChangerSection`** (১০টি Clownfish-স্টাইল প্রিসেট, Pitch Shift, Robot/Modulation, Custom Preset সেভ/ডিলিট), 5-Band EQ, Reverb, Echo, Compressor, Noise Gate, Multi-Track Mixer ও Silence/Smart Cut ডায়ালগ লঞ্চার। |
| `lib/screens/editor/editor_sheets_overlays.dart` | 632 | `Media` লাইব্রেরি (Video/Image/Audio ইমপোর্ট, `T1–T7` সিলেক্টর), টেক্সট ওভারলে এডিটর, ওভারলে ট্র্যাক এডিটর ও কীফ্রেম প্যানেল। |
| `lib/screens/editor/editor_widgets.dart` | 195 | ছোট পুনঃব্যবহারযোগ্য হেল্পার উইজেট (`_EqBandSlider`, `_MixerChannelRow`, `_AppliedFxRow`, ইত্যাদি)। |

### ঙ. Widgets (`lib/widgets/`)
| ফাইল | লাইন | কাজ / দায়িত্ব |
| :--- | ---: | :--- |
| `lib/widgets/timeline_strip.dart` | 2,261 | মাল্টি-ট্র্যাক টাইমলাইন (`T1–T7`), InShot সেন্টার-ফিক্সড প্লেহেড (`_CenteredPlayheadScroller`, direct mouse+touch drag), Filmora-স্টাইল মিররড ফিল্ড ওয়েভফর্ম (`_CapCutWaveformPainter`, `_MiniWaveformPainter`), টাইম রুলার, মার্কার পিন, ট্রানজিশন ড্র্যাগ-অ্যান্ড-ড্রপ প্যালেট (`_TransitionPaletteBar`), এবং ক্লিপ ট্রিম/রিসাইজ/সোয়াপ। |
| `lib/widgets/cut_review_panel.dart` | 1,039 | `SilenceDetectorDialog` এবং `SmartCutDialog`-এর শেয়ার্ড UI: `CutReviewSegment`, Filmora ওয়েভফর্ম (`_FilmoraReviewWaveformPainter`), `Preview (Without Cuts)`, প্রতি সেগমেন্টে **`Hear`** অডিশন, `Start/End ±0.1s`, `+ Add`, ও `×`। |
| `lib/widgets/silence_detector_dialog.dart` | 171 | অটো সাইলেন্স ডিটেক্টর র্যাপার (`Threshold`, `Min Silence`, `Padding`) → `CutReviewPanel`-এ ডেটা পাঠায়। |
| `lib/widgets/smart_cut_dialog.dart` | 473 | `Sound / Noise` (অফলাইন ওয়েভফর্ম) এবং `Whisper Words` (অফলাইন GGML/JSON/SRT/VTT) টগলসহ স্মার্ট কাট র্যাপার → `CutReviewPanel`-এ ডেটা পাঠায়। |
| `lib/widgets/mask_overlay_layer.dart` | 218 | প্রিভিউ ক্যানভাসে কীফ্রেমড **Blur (`BackdropFilter`)**, **Mosaic Pixelate**, এবং **Hide Box** রেন্ডার করে (ড্র্যাগ ও কর্নার রিসাইজসহ)। |
| `lib/widgets/mask_editor_sheet.dart` | 279 | মাস্কের ধরন, শেপ (`Box`/`Rounded`/`Oval`), শক্তির মাত্রা, রঙ, ডিউরেশন `RangeSlider` ও কীফ্রেম এডিটর। |
| `lib/widgets/export_sheet.dart` | 491 | `144p → 4K` এক্সপোর্ট কনফিগ শিট, Fast Draft/HD চিপস, **Run in Background**, প্রোগ্রেস ভিউ, ফাইল পাথ কপি ও ডাউনলোড/শেয়ার। |
| `lib/widgets/background_export_bar.dart` | 128 | হোম ও এডিটর উভয় স্ক্রিনে দৃশ্যমান গ্লোবাল ব্যাকগ্রাউন্ড এক্সপোর্ট প্রোগ্রেস বার। |

### চ. Services (`lib/services/` — Conditional Imports: `io` / `web` / `stub`)
| সার্ভিস গ্রুপ | ফাইলগুলো | কাজ / দায়িত্ব |
| :--- | :--- | :--- |
| **Video Engine Bridge** | `video_engine_channel.dart` | `MethodChannel` (`getDeviceCapabilities`, `getMediaMetadata`, `generateThumbnails`, `extractAudioWaveform`, `exportVideo`, `cancelExport`, `transcribeWhisper`) ও `EventChannel` (`export_progress`) + ফলব্যাক ওয়েভফর্ম। |
| **Web Compositor** | `web_compositor_service.dart`, `_io.dart`, `_web.dart` (597 lines) | ব্রাউজারে `HTMLCanvasElement` + `MediaRecorder` + Web Audio API (`dart:js_interop`) দিয়ে আসল মাল্টি-ট্র্যাক MP4/WebM এক্সপোর্ট। |
| **Voice Changer** | `voice_changer_service.dart` (221 lines) | ১০টি বিল্ট-ইন Clownfish-স্টাইল প্রিসেট + `SharedPreferences`-এ (`cutcraft_custom_voice_presets_v1`) কাস্টম প্রিসেট সেভ/লোড/ডিলিট। |
| **Offline Whisper** | `whisper_service.dart` (316 lines), `_io.dart`, `_web.dart` | `whisper.cpp` GGML মডেল ডাউনলোড (`tiny ~32MB`, `base ~60MB`, `small ~190MB`), নেটিভ `transcribeWhisper` হুক ও JSON/SRT/VTT পার্সার। |
| **Project Storage** | `project_storage_service.dart` | `SharedPreferences`-এ JSON হিসেবে প্রজেক্ট ড্রাফট সেভ ও লোড। |
| **Media & Audio Pickers** | `media_picker_*.dart`, `audio_picker_*.dart` | মোবাইলে `ImagePicker`, ওয়েবে `dart:html`, ডেস্কটপে নেটিভ ডায়ালগ (`osascript`, PowerShell, `zenity`/`kdialog`)। |
| **Video Player & Frames** | `video_player_factory*.dart`, `video_frame_extractor*.dart`, `platform_video_helper*.dart` | `VideoPlayerController.file` (IO) বনাম `.networkUrl` (Web) ও HTML5 ফ্রেম থাম্বনেইল এক্সট্র্যাকশন। |
| **Keep Awake** | `keep_awake_*.dart` | এডিটিং ও এক্সপোর্টের সময় স্ক্রিন জাগিয়ে রাখা (`FLAG_KEEP_SCREEN_ON`, `isIdleTimerDisabled`, `caffeinate`, Web Wake Lock)। |
| **Export Delivery** | `export_delivery_*.dart` | ওয়েবে অটো-ডাউনলোড, ডেস্কটপে ফোল্ডার রিভিল (`open -R`/`explorer`/`xdg-open`), মোবাইলে শেয়ার/ওপেন। |
| **Auto Update** | `auto_update_*.dart` | GitHub Releases (`imshibaji/CutCraftStudio`) থেকে নতুন ভার্সন চেক ও ডাউনলোড/ইনস্টল। |

### ছ. Native Platforms, Assets, Tests & CI/CD
| পাথ | কাজ / দায়িত্ব |
| :--- | :--- |
| `android/app/src/main/kotlin/com/shibaji/cutcraft/cutcraft_video_editor/MainActivity.kt` | Android এন্ট্রি অ্যাক্টিভিটি (`VideoEnginePlugin` রেজিস্টার করে)। |
| `android/app/src/main/kotlin/com/cutcraft/video_editor/VideoEnginePlugin.kt` (461 lines) | Jetpack Media3 `1.9.2` এক্সপোর্ট, `PowerManager.WakeLock`, থাম্বনেইল ও `MediaExtractor`/`MediaCodec` PCM ওয়েভফর্ম। |
| `android/app/build.gradle.kts`, `android/build.gradle.kts`, `android/settings.gradle.kts` | Gradle কনফিগ (`minSdk = 24`, `media3Version = "1.9.2"`, `lintVital` নিষ্ক্রিয়)। |
| `android/app/src/main/AndroidManifest.xml` | অ্যাপ লেবেল (`CutCraft`), পারমিশন (`READ_MEDIA_VIDEO`, `WAKE_LOCK`, `FOREGROUND_SERVICE`), `flutterEmbedding = 2`। |
| `ios/Runner/AppDelegate.swift`, `ios/Runner/VideoEnginePlugin.swift` (286 lines) | iOS এন্ট্রি ও AVFoundation / VideoToolbox / `AVAssetReader` ওয়েভফর্ম ও এক্সপোর্ট। |
| `web/index.html`, `web/manifest.json`, `web/icons/*` | PWA ম্যানিফেস্ট, ব্র্যান্ডেড লোডিং স্পিনার ও `flutter-first-frame` / `MutationObserver` অটো-হাইড। |
| `assets/branding/*` | Android/iOS/macOS/Windows/Web অ্যাপ আইকন সেট। |
| `test/timeline_test.dart`, `test/widget_test.dart` | ইউনিট ও উইজেট টেস্ট। |
| `.github/workflows/multiplatform-release.yml` (376 lines) | ৬-প্ল্যাটফর্ম বিল্ড, Java 21 Android বিল্ড, iOS Xcode প্লাগইন ইনজেকশন, Best-Effort Release ও GitHub Pages ডিপ্লয়। |

---

## ৩. Platform Channel Contract

- **MethodChannel:** `com.cutcraft.video_editor/engine`
  - `getDeviceCapabilities` → `{ maxSupportedHeight, supportsHevcEncoding, supports60Fps4k, deviceModel }`
  - `getMediaMetadata({ path })` → `{ width, height, durationMs, rotation, bitrateBps }`
  - `generateThumbnails({ path, count, width, height })` → `List<Uint8List>`
  - `extractAudioWaveform({ path, sampleCount })` → `List<double>` (`0.04..1.0`)
  - `exportVideo({ project, exportConfig, outputPath })` → `String`
  - `cancelExport` → `void`
  - `transcribeWhisper({ audioPath, modelPath })` → Whisper timestamped words (future native binary hook)
- **EventChannel:** `com.cutcraft.video_editor/export_progress`
  - Emits `{ progress (0.0..1.0), status ('running'|'completed'|'cancelled'|'error'), outputPath, errorMessage }`

---

## ৪. Where to Edit — Quick Modification Guide

| কী পরিবর্তন করতে চান? | কোন ফাইলে এডিট করবেন? |
| :--- | :--- |
| **নতুন Export Preset যোগ বা বিটরেট পরিবর্তন** | `lib/models/export_preset.dart` (`ExportPreset.all`) |
| **নতুন Voice Changer প্রিসেট যোগ** | `lib/services/voice_changer_service.dart` (`VoiceChangerPreset.builtIn`) এবং প্রয়োজনে `AudioEffectType` (`lib/models/timeline_models.dart`) |
| **Audio DSP / EQ / Reverb / Pitch UI পরিবর্তন** | `lib/screens/editor/editor_sheets_audio.dart` (`_showAudioFxSheet`, `_VoiceChangerSection`) |
| **নতুন Mask ইফেক্ট বা শেপ** | `lib/models/timeline_models.dart` (`MaskEffectType`/`MaskShape`) → `lib/widgets/mask_overlay_layer.dart` → `lib/widgets/mask_editor_sheet.dart` |
| **টাইমলাইন ওয়েভফর্ম বা স্ক্রাবিং আচরণ** | `lib/widgets/timeline_strip.dart` (`_CapCutWaveformPainter`, `_CenteredPlayheadScroller`) |
| **Silence Detector বা Smart Cut UI পরিবর্তন** | `lib/widgets/cut_review_panel.dart` (শেয়ার্ড) এবং `silence_detector_dialog.dart` / `smart_cut_dialog.dart` |
| **Whisper মডেল URL বা কাস্টম ফিলার ওয়ার্ড** | `lib/services/whisper_service.dart` |
| **Web এক্সপোর্ট কোডেক / অডিও মিক্সিং** | `lib/services/web_compositor_web.dart` (`dart:js_interop` স্ট্রাকচার বজায় রাখুন) |
| **Android নেটিভ এক্সপোর্ট / WakeLock** | `android/app/src/main/kotlin/com/cutcraft/video_editor/VideoEnginePlugin.kt` |
| **iOS নেটিভ এক্সপোর্ট** | `ios/Runner/VideoEnginePlugin.swift` |
| **নতুন ভার্সন রিলিজ** | `pubspec.yaml` + `lib/config/app_meta.dart` + `README.md` + `DEVELOPER_GUIDE.md` |

---

## ৫. Known Gotchas & Coding Rules
1. **কখনো `EditorTheme.background` ব্যবহার করবেন না** — সবসময় **`EditorTheme.bgDark`** ব্যবহার করুন।
2. **Duplicate `HtmlElementView` এড়িয়ে চলুন (Web):** একই `VideoPlayerController`-এর জন্য একসাথে দুটি `VideoPlayer(vc)` মাউন্ট করবেন না। এজন্য `SilenceDetectorDialog` ও `SmartCutDialog` মেইন প্রিভিউয়ের নিচে ডক করা থাকে (`barrierColor: Colors.black26`)।
3. **`mapSourceToTimeline` সিগনেচার:** দুটি আর্গুমেন্ট আবশ্যক — `mapSourceToTimeline(int clipIndex, int sourceMs)`।
4. **Web Interop:** `dart:web_audio` বা `dart:js_util` নয়, সবসময় **`dart:js_interop`** ব্যবহার করুন।
5. **ভার্সনিং নিয়ম:** প্রতিটি কোড আপডেটে সিকোয়েনশিয়াল প্যাচ ভার্সন (`1.2.73+79` → `1.2.73+79`) বাড়াতে হবে।
