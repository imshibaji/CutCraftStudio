# VideoEditsPro Developer Guide (`v1.3.1+113`)

## Architecture Overview
- **State & Project Controller:** `lib/controllers/editor_controller.dart`
- **Core Models:** `lib/models/timeline_models.dart` (`VideoProject`, `VideoClip`, `OverlayTrackItem`, `TextOverlay`, `MaskOverlay`, `AudioDspConfig`, `ColorAdjustments`, `ChromaKeyConfig`)
- **UI Theme:** `lib/theme/editor_theme.dart` (Teal / Emerald dark theme)
- **App Metadata & Auto-Update:** `lib/config/app_meta.dart` (`appName = 'VideoEditsPro'`, `version = '1.3.1'`, `buildNumber = '112'`, `githubRepoOwner = 'imshibaji'`, `githubRepoName = 'VideoEditsPro'`)
- **Timeline Widget:** `lib/widgets/timeline_strip.dart` (`V1`, `V2`/`T2`, `A1`, `A2+`, `TXT`, `_CenteredPlayheadScroller`, `_ResizableTimelineBlock`, `_TrackLabelBadge`)
- **Modular Editor Screens (`part` / `part of`):**
  - `lib/screens/editor_screen.dart`
  - `lib/screens/editor/editor_playback_sync.dart`
  - `lib/screens/editor/editor_toolbar_fx.dart`
  - `lib/screens/editor/editor_sheets_visual.dart`
  - `lib/screens/editor/editor_sheets_audio.dart`
  - `lib/screens/editor/editor_sheets_overlays.dart`
- **Smart Cut Dialog:** `lib/widgets/smart_cut_dialog.dart`
- **Web Real-Time Engines:**
  - `web/audio_dsp.js` + `lib/services/web_audio_dsp_*.dart` (speed-independent dual-tap granular pitch shifter, formant filter, 5-band EQ, ring mod, echo, reverb, compressor, ShadowDOM media scan)
  - `web/speech_transcribe.js` + `lib/services/web_speech_*.dart` (live Web Speech API SRT transcription bridge)
  - `lib/services/web_compositor_web.dart` (HTML5 Canvas + `MediaRecorder` + Web Audio export)

## Verified Feature Matrix
1. Multi-track timeline (`V1`, `V2`/`T2`, `A1`, `A2+`, `TXT`, `TXT2+`) with simultaneous split.
2. Multi-clip insert across all tracks (`start`, `playhead` split-ripple, `end`).
3. Bidirectional `V1 ⇄ V2+`/`T2+` move & flip with `_preserveOverlayDurationIds` protection in `syncOverlayMediaDuration` so cut clips never expand back to full source duration.
4. Per-clip thumbnail slicing (`_sourceThumbnails` & `_overlayThumbnails`) so promoted/demoted segments show exact cut-range frames.
5. Free horizontal drag/trim across `OverlayTrackItem` and `TextOverlay` (`maxTimelineMs = 36000000`, never clamped to `totalDurationMs - dur`).
6. Separate track FX routing: video track `✨` opens `_showFilterSheet`; audio track `✨` opens `_showAudioFxSheet`.
7. Full per-section FX parity on `OverlayTrackItem` (`adjustments`, `audioEffect`, `audioDsp`, `denoiseStrength`).
8. Track lock (`1` for `V1`, `trkIdx + 2` for `V2+`/`T2+`, `99` for `A1`, `100 + trkIdx` for `A2+`), video visibility, and audio speaker mute toggles (`toggleMainAudioMute`, `toggleAudioOverlayTrackMute`).
9. Speed-independent pitch shifting (`_resolveEffectiveSpeed` returns only `baseSpeed`) and live Web Audio DSP updates directly from `EditorController`.
10. Smart Cut offline noise detection + live Web Speech API (`bn-IN`, `en-US`, `en-IN`, `hi-IN`) + JSON/SRT/VTT import.
11. Text Studio with presets, background styles, shadows, strokes, rotation, opacity, and non-overlapping text tracks.
12. Keyframed Blur/Pixelate/Hide Masks, Chroma Key, Transitions, Relink Missing Media, Auto-Save, `144p → 4K` export.
13. GitHub Actions CI/CD (`.github/workflows/multiplatform-release.yml`) releasing `VideoEditsPro-*` artifacts.

## Static & Versioning Rules
- Always bump version sequentially: `1.3.1+113` → `1.3.1+113` → `1.3.2+114` → ... across `pubspec.yaml`, `lib/config/app_meta.dart`, `README.md`, `DEVELOPER_GUIDE.md`, and `USER_MANUAL.md`.
- Run tokenizer-based delimiter balance checks on all edited `.dart` and `.js` files before packing.
- Never place `Flexible`/`Expanded` directly inside a `Wrap`.
- Never alter `com.shibaji.cutcraft.cutcraft_video_editor` or MethodChannel identifiers without a coordinated native migration.
- Always use `@JS('globalName')` (not `@JS('window.globalName')`) for Dart 3 JS interop globals.
