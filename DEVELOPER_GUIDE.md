# VideoEditsPro — Developer Guide & Manual Troubleshooting Runbook

**Current Version:** `1.3.4+116`  
**Total Tracked Source Files:** `143` (excluding build/cache artifacts)  
**Primary Tech Stack:** Flutter `3.24+` (Provider), Android Media3 `1.9.2` (Kotlin), iOS AVFoundation (Swift), HTML5 Canvas + Web Audio API + Web Speech API (JS interop).

---

## 1. Architecture & Critical Invariants

Do **NOT** modify these identifiers unless migrating every native, Dart, and CI reference simultaneously:

| Constant / Setting | Value | Where Defined |
| :--- | :--- | :--- |
| Android `namespace` & `applicationId` | `com.shibaji.cutcraft.cutcraft_video_editor` | `android/app/build.gradle.kts` |
| Android `minSdk` / `media3Version` | `24` / `1.9.2` | `android/app/build.gradle.kts` |
| Bytecode / CI JDK | `JVM_17` / JDK `21` | `build.gradle.kts` / `.github/workflows/multiplatform-release.yml` |
| MethodChannel | `com.cutcraft.video_editor/engine` | `AppMeta.methodChannelName`, `VideoEnginePlugin.kt/.swift` |
| EventChannel | `com.cutcraft.video_editor/export_progress` | `AppMeta.exportProgressChannelName`, `VideoEnginePlugin.kt/.swift` |
| GitHub Update Repo | `imshibaji/VideoEditsPro` | `lib/config/app_meta.dart` |
| Timeline Max Length | `36000000` ms (10 hours) | `lib/controllers/editor_controller.dart` |
| Theme Palette (Studio Teal) | `#0A1112`, `#101A1C`, `#172528`, `#14B8A6`, `#2DD4BF`, `#10B981` | `lib/theme/editor_theme.dart` |

---

## 2. Full Project Structure & File Responsibility Map

```text
cutcraft_video_editor/
├── pubspec.yaml                               # Flutter dependencies & version (1.3.4+116)
├── analysis_options.yaml                      # Dart lint rules
├── README.md                                  # Feature list, setup, launch & multi-platform builds
├── DEVELOPER_GUIDE.md                         # Architecture, file map, invariants & bug-fix runbook
├── USER_MANUAL.md                             # Step-by-step Bengali user guide
├── .github/workflows/
│   └── multiplatform-release.yml              # CI/CD builds for Android, iOS, Web, macOS, Windows, Linux
│
├── android/app/src/main/
│   ├── AndroidManifest.xml                    # Permissions (INTERNET, REQUEST_INSTALL_PACKAGES, storage) & FileProvider
│   ├── res/xml/file_paths.xml                 # FileProvider paths for APK cache installation
│   └── kotlin/
│       ├── com/shibaji/cutcraft/cutcraft_video_editor/MainActivity.kt
│       │                                      # Registers VideoEnginePlugin with FlutterEngine
│       └── com/cutcraft/video_editor/VideoEnginePlugin.kt
│                                              # Native Media3 1.9.2 export, thumbnails, waveform, keepAwake,
│                                              # getCacheDir, getCacheSizeBytes, clearAppCache, installApk
│
├── ios/Runner/
│   ├── AppDelegate.swift                      # Registers iOS VideoEnginePlugin
│   └── VideoEnginePlugin.swift                # AVFoundation metadata, export, thumbnails, waveform
│
├── web/
│   ├── index.html                             # Loads audio_dsp.js, speech_transcribe.js, auto_update.js & Flutter
│   ├── manifest.json                          # PWA metadata ("VideoEditsPro")
│   ├── audio_dsp.js                           # Real-time Web Audio DSP (pitch shift, 5-band EQ, echo, reverb, ring-mod)
│   ├── speech_transcribe.js                   # Browser Web Speech API -> SRT timestamped transcript
│   └── auto_update.js                         # GitHub releases/latest fetch + Service Worker cache clear & reload
│
├── lib/
│   ├── main.dart                              # App entry point, Provider(EditorController), EditorTheme
│   ├── config/
│   │   └── app_meta.dart                      # App name, version/build, channel IDs, GitHub update config
│   ├── theme/
│   │   └── editor_theme.dart                  # Studio Teal/Emerald dark ThemeData & color tokens
│   ├── models/
│   │   ├── timeline_models.dart               # VideoProject, VideoClip, OverlayTrackItem, TextOverlay,
│   │   │                                      # ColorAdjustments, AudioDspConfig, AudioEffectType
│   │   ├── export_preset.dart                 # 144p -> 4K presets, ExportConfig, VideoCodec
│   │   └── device_capabilities.dart           # Hardware codec / 4K60 / HEVC capability model
│   ├── controllers/
│   │   └── editor_controller.dart             # Central ChangeNotifier state: undo/redo, cuts, trims,
│   │                                          # demote/swap tracks, _preserveOverlayDurationIds,
│   │                                          # throttled setPlayhead(), VDP_<number> export naming,
│   │                                          # clearMemoryCaches(), project persistence
│   ├── screens/
│   │   ├── home_screen.dart                   # Project list, Create Pro Video hero, Clear Cache, Update monitor
│   │   ├── home/
│   │   │   ├── home_actions.dart              # Import video, open/delete draft actions
│   │   │   └── home_update_dialog.dart        # Auto-check timer (15m), Update Ready dialog & progress bar
│   │   ├── editor_screen.dart                 # Editor scaffold, AppBar (Clear Cache, Save, Undo/Redo, Export)
│   │   └── editor/
│   │       ├── editor_playback_sync.dart      # Main & overlay VideoPlayer sync, DSP cache key, coalesced seeks
│   │       ├── editor_preview_canvas.dart     # Aspect-ratio canvas, color matrix filters, overlay layers, masks
│   │       ├── editor_sheets_audio.dart       # Audio FX / DSP bottom sheet (pitch, EQ, echo, reverb, presets)
│   │       ├── editor_sheets_overlays.dart    # Per-section Video & Audio FX sheet for T2+/V2+/A2+ items
│   │       ├── editor_sheets_visual.dart      # Video filters, adjustments, transitions & speed sheets
│   │       ├── editor_toolbar_fx.dart         # Editor action toolbar
│   │       └── editor_widgets.dart            # Reusable editor UI helpers
│   ├── services/
│   │   ├── auto_update_{service,io,web}.dart  # Cross-platform GitHub update checker & installer/relauncher
│   │   ├── cache_manager_{service,io,web}.dart# Cross-platform cache size & safe cache cleanup
│   │   ├── video_engine_channel.dart          # Dart MethodChannel/EventChannel wrapper
│   │   ├── platform_video_helper{,_io,_web,_stub}.dart
│   │   │                                      # Platform flags & VDP_<number>.mp4 export path builder
│   │   ├── web_compositor_{service,io,web}.dart
│   │   │                                      # Multi-track HTML5 Canvas + MediaRecorder exporter
│   │   ├── web_audio_dsp_{service,web,stub}.dart
│   │   │                                      # @JS('cutcraftAudioDsp') bridge
│   │   ├── web_speech_{service,web,stub}.dart # @JS('cutcraftSpeech') bridge
│   │   ├── whisper_service{,_io,_web}.dart    # Whisper / SRT / VTT word-match parsing & cut detection
│   │   ├── video_player_factory{,_io,_web,_stub}.dart
│   │   ├── video_frame_extractor{,_web,_stub}.dart
│   │   ├── export_delivery_{service,io,web}.dart
│   │   ├── media_picker_{service,io,web}.dart
│   │   ├── audio_picker_{service,io,web}.dart
│   │   ├── keep_awake_{service,io,web}.dart
│   │   ├── project_storage_service.dart       # SharedPreferences JSON draft persistence
│   │   └── voice_changer_service.dart         # Voice preset parameter mapping
│   └── widgets/
│       ├── timeline_strip.dart                # Multi-track timeline (V1/A1/T2+/V2+/A2+), mute/lock/FX badges
│       ├── export_sheet.dart                  # Optional File Name (VDP_<number>), resolution, FPS, codec
│       ├── smart_cut_dialog.dart              # Live Web Speech scan + Whisper word removal UI
│       ├── silence_detector_dialog.dart       # Dead-air silence detection & removal
│       ├── cut_review_panel.dart              # Review proposed cut segments
│       ├── mask_editor_sheet.dart             # Interactive mask shape editor
│       ├── mask_overlay_layer.dart            # Real-time mask rendering overlay
│       └── background_export_bar.dart         # Persistent progress bar during background export
└── test/
    ├── timeline_test.dart
    └── widget_test.dart
```

---

## 3. Important Code Patterns & Contracts

### A. Verified `AudioDspConfig` Fields (`lib/models/timeline_models.dart`)
Never guess field names when reading DSP state (e.g., do **not** use `bassDb`, `echo`, or `ringModHz`). Always use the real getters:
```dart
eqPreset, eq60Hz, eq230Hz, eq910Hz, eq3600Hz, eq14000Hz,
reverbMix, reverbRoomSize, reverbDamping,
echoMix, echoDelayMs, echoFeedback,
compressorThresholdDb, compressorRatio,
noiseGateDb, pitchSemitones, modulationMix
```

### B. Dart Web JS Interop Rule
Always bind global window objects directly with `@JS('globalName')` — **never** `@JS('window.globalName')`:
```dart
@JS('cutcraftAudioDsp')       // CORRECT
@JS('videoEditsAutoUpdate')   // CORRECT
// @JS('window.cutcraftAudioDsp')  // WRONG — fails silently under DDC!
```

### C. Throttled Playhead & Coalesced Overlay Seeks
- In `editor_playback_sync.dart`, `controller.addListener` MUST call `editor.setPlayhead(timelineMs, throttle: true)`.
- Overlay video controllers track `_overlaySeeking` + `_lastOverlaySeekAt` so Android MediaCodec decoders never stall on overlapping `seekTo()` calls.

### D. Preserving Cut/Split Overlay Durations
- `_preserveOverlayDurationIds` in `EditorController` prevents `syncOverlayMediaDuration()` from resetting a cut/trimmed/demoted clip back to the full source video duration when its `VideoPlayerController` finishes initializing.

---

## 4. Known Bugs Postmortem & Manual Fix Runbook

| # | Symptom | Root Cause | Manual Fix & File |
| :--- | :--- | :--- | :--- |
| 1 | `Incorrect use of ParentDataWidget` crash in Timeline | `Flexible` / `Expanded` placed directly inside a `Wrap` widget | Remove `Flexible`/`Expanded` inside `Wrap` headers in `lib/widgets/timeline_strip.dart`. |
| 2 | Overlay clips stop moving horizontally near timeline end | Shift/trim/move clamped to `(maxMs - dur)` instead of open canvas | Use `maxTimelineMs = 36000000` across all 6 `shift`/`trim`/`move` methods in `lib/controllers/editor_controller.dart`. |
| 3 | Cut clip (e.g. `17.7s`) expands back to full video length (`164.8s`) after moving to `T2` | `syncOverlayMediaDuration` overwrote trimmed duration after `initialize()` | Guard `syncOverlayMediaDuration` with `_preserveOverlayDurationIds`, `sourceStartMs > 0`, and `detachedFromClipId != null`. |
| 4 | Pitch slider speeds up video/audio instead of changing voice pitch | Old logic folded pitch semitones into `playbackSpeed` | Keep `_resolveEffectiveSpeed` strictly equal to `baseSpeed.clamp(0.25, 4.0)` and apply pitch via `web/audio_dsp.js` dual-tap delay-line shifter. |
| 5 | Web Audio DSP or Web Speech fails silently in Chrome debug mode | `@JS('window.objName')` fails under Flutter DDC | Use `@JS('objName')` in `lib/services/web_*_web.dart` and hard-refresh Chrome (`Ctrl+Shift+R`) after JS file edits. |
| 6 | Mobile playback stutters / frames freeze during scrubbing | Unthrottled `setPlayhead()` rebuilt entire widget tree + unqueued overlay `seekTo()` calls + per-tick DSP calls | Use `setPlayhead(ms, throttle: true)`, `_lastDspSyncKey` caching, and `_overlaySeeking` coalescing in `editor_playback_sync.dart`. |
| 7 | Compile error: `getter 'bassDb' / 'midDb' / 'echo' isn't defined for AudioDspConfig` | Mismatched field names in DSP cache key | Use the verified fields listed in Section 3A above (`eq60Hz`, `echoMix`, `reverbMix`, `modulationMix`, etc.). |
| 8 | Android APK auto-update downloads but fails to launch installer | Missing `REQUEST_INSTALL_PACKAGES` or `FileProvider` authority | Ensure `AndroidManifest.xml` has `<provider android:authorities="${applicationId}.fileprovider">`, `res/xml/file_paths.xml`, and `installApk` in `VideoEnginePlugin.kt`. Users must approve "Install unknown apps" once. |
| 9 | macOS Gatekeeper / Windows SmartScreen warns on downloaded build | Un-signed / un-notarized release binaries from CI | Add Apple Developer signing/notarization or Windows Authenticode secrets in GitHub Actions. Manually on macOS run: `xattr -dr com.apple.quarantine /Applications/VideoEditsPro.app`. |
| 10 | iOS cannot silently self-install updates | Apple iOS OS security forbids apps installing external IPAs | Distribute iOS updates via TestFlight, App Store, or AltStore; `auto_update_io.dart` intentionally directs users to the release page. |
| 11 | Chrome Web Speech returns empty / no mic prompt | Non-HTTPS origin or unsupported browser | Run in Chrome or Edge on `https://` or `http://localhost`, and allow microphone permission. |

---

## 5. Manual Verification Checklist Before Every Release

1. Update version sequentially (`1.3.4+116` → `1.3.5+117`...) in:
   - `pubspec.yaml`
   - `lib/config/app_meta.dart`
   - `README.md`, `DEVELOPER_GUIDE.md`, `USER_MANUAL.md`
2. Run `flutter pub get && flutter analyze && flutter test`.
3. Test Web (`flutter run -d chrome`) with **Clear Cache**, **VDP_<number> export**, **Audio DSP pitch shift**, and **Smart Cut speech scan**.
4. Test Android (`flutter run` / release APK) for smooth scrubbing, **Clear Cache** freed MB toast, and **Auto-Update** `FileProvider` install flow.
5. Tag and push (`git tag vX.Y.Z && git push origin main --tags`) to trigger `.github/workflows/multiplatform-release.yml`.
