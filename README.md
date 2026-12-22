# VideoEditsPro (`v1.3.1+113`)

Cross-platform Flutter video editor (**Android, iOS, Web, macOS, Windows, Linux**) powered by native Media3 `1.9.2` / AVFoundation engines, HTML5 Canvas + Web Audio API live compositing, and a Studio Teal/Emerald dark UI.

## Version Policy
- Current release: **`1.3.1+113`**
- Release sequence: `1.3.1` → `1.3.1` → `1.3.2` → ...

## Complete Feature List

### 1. Multi-Track Timeline (`V1`, `V2`/`T2`, `A1`, `A2+`, `TXT`)
- **Standard NLE Track Naming:** Base video `V1`, base audio `A1`, combined audio+video overlay tracks `T2`, `T3`, `T4`..., video-only/image/detached tracks `V2`, `V3`, `V4`..., additional audio tracks `A2`, `A3`, `A4`..., and non-overlapping text tracks `TXT`, `TXT2`...
- **Simultaneous Multi-Track Cut/Split:** Cut all unlocked tracks at the exact playhead position while preserving detached-audio sync.
- **Multi-Clip Insert Across All Tracks:** Insert imported videos, images, or audio at `Start`, `Middle` (split-ripple insert), or `End` on `V1`, `V2+`/`T2+`, and `A2+`.
- **Bidirectional Track Shift & Flip:** Move cut clips from `V1` up to `V2`, `V3`... (`V2`, `V3`, `V+` chips), return them from `V2+`/`T2+` back into `V1` (`T1 Start`, `Insert in T1`, `T1 End`), and flip/swap clips directly (`Flip V1 ⇄ V2+`).
- **Cut-Duration Protection:** Demoted, split, trimmed, detached, and flipped clips retain their exact cut duration and sliced thumbnail frames.
- **Track Reordering:** Instant `←` / `→` reorder controls on `V1`, neighbor swap on `V2+`/`T2+`/`A2+`, and vertical layer swap via drag-and-drop.
- **Instant Lock & Mute/Visibility Controls:** Lock icon on every video and audio track (`V1`, `V2+`/`T2+`, `A1`, `A2+`), Eye visibility icon on video tracks, and Speaker Mute/Unmute icon on every audio track (`A1`, `A2+`).
- **Smooth Drag & Zoom:** `0.5x–6.0x` timeline zoom, InShot-style center-fixed playhead, horizontal drag inside rows with zero locking, and vertical track switching with a clean floating ghost card.
- **Free Overlay Positioning:** Move and trim overlays/text anywhere horizontally without freezing when a clip matches or exceeds the base track duration.

### 2. Per-Section Video Effects & Color Studio
- **Separate Video FX vs. Audio FX Routing:** Clicking the `✨` icon on any video track opens **Video Effects & Filters**; clicking `✨` on any audio track opens **Audio Effects & DSP**.
- **Per-Clip & Per-Section Parity:** Every cut section on `V1` and `V2+`/`T2+` supports independent filter presets (`None`, `Vivid`, `Warm`, `Cool`, `B&W`, `Vintage`, `Cinematic`, `Keep Red`, `Keep Green`, `Keep Blue`) and `Brightness`, `Contrast`, and `Saturation` controls.
- **Transitions:** Drag-and-drop transitions (`Cross Fade`, `Slide Left`, `Slide Right`, `Zoom In`, `Flash White`, `Wipe`, etc.).
- **Chroma Key (Green Screen):** Per-clip/overlay color keying with tolerance and feather sliders.
- **Keyframed Blur / Pixelate / Hide Masks:** Rounded, circle, and custom polygon masks with intensity sliders and position/size keyframes.
- **Video Speed:** Independent playback speed (`0.25x–4.0x`) completely decoupled from pitch shifting.

### 3. Pro Audio DSP, Pitch Shifter & Voice Changer
- **True Speed-Independent Pitch Shift (`web/audio_dsp.js`):** Real-time dual-tap granular delay-line pitch shifter (`-12.0` to `+12.0` semitones) that makes voices higher/thinner or deeper/thicker **without changing playback speed**, plus formant warmth/clarity shaping.
- **5-Band Parametric EQ:** `60 Hz`, `230 Hz`, `910 Hz`, `3600 Hz`, and `14000 Hz` sliders with presets (`Flat`, `Vocal`, `Bass`, `Podcast`, `Warm`).
- **Audio Effects Suite:** Reverb (`mix`, `room size`, `damping`), Echo (`mix`, `delay`, `feedback`), Compressor (`threshold`, `ratio`), Noise Gate, and Ring Modulation (Robot / Alien).
- **Voice Changer Presets:** `Male`, `Female`, `Baby`, `Chipmunk`, `Helium`, `Monster`, `Robot`, `Alien`, `Cave`, plus custom presets.
- **Per-Section Audio FX Parity:** Cut sections on `T2+`/`A2+` have independent voice presets, pitch shift, echo, reverb, and volume.
- **Live Audio Controls:** Detach/reattach audio between video tracks and audio tracks, mirrored waveform visualization, and BGM volume ducking.

### 4. Smart Cut & Speech-to-Text (`bn-IN`, `en-US`, `en-IN`, `hi-IN`)
- **Offline Sound / Noise Cut:** Waveform spike, clap, hum, and silence detection with preview-without-cuts playback.
- **Live Audio-to-Text Transcription (Web):** Built-in Web Speech API bridge (`web/speech_transcribe.js`) converts playing audio into timestamped SRT transcript text with live interim preview, language selector (`বাংলা`, `EN-US`, `EN-IN`, `हिन्दी`), `Stop & Save`, `Copy Text`, and `Clear`.
- **Custom Word Removal:** Automatic matching against filler/custom words (`um`, `uh`, `ah`, `like`, `actually`, `মানে`, `আসলে`, `হুম`) to generate removable cut segments.
- **Whisper Import/GGML Support:** Paste external Whisper JSON / SRT / VTT timestamps directly, or manage quantized GGML models on native builds.

### 5. Text Studio
- Non-overlapping multi-track text overlays (`TXT`, `TXT2`...).
- Full styling: font family, bold/italic/underline/strikethrough, case transform (`upper`, `lower`, `title`), alignment, rotation, opacity, line height, letter spacing, drop shadow, outline/stroke, and background styles (`solid`, `pill`, `outline`, `glass`).
- One-tap style presets (`Clean`, `Subtitle`, `Neon`, `Impact`, `Cinema`, `Badge`) with live mini-preview.

### 6. Project Reliability, Export & Auto-Update
- **Resolution Export (`144p → 4K`):** Export presets across mobile, desktop, and HTML5 Canvas + `MediaRecorder` + Web Audio web compositing.
- **Auto-Save & Save-Before-Exit:** Periodic 10-second auto-save, lifecycle save, `PopScope` guard, and `Ctrl+S` / `Cmd+S`.
- **Relink Missing Media:** Reconnect moved or missing video/image/audio sources safely without losing timeline edits.
- **Teal / Emerald Dark Theme:** Studio dark palette (`#0A1112`, `#101A1C`, `#14B8A6`, `#2DD4BF`, `#10B981`) with zero red chrome shades.
- **GitHub Releases Auto-Update:** Checks `imshibaji/VideoEditsPro` latest release across Mobile, Desktop, and Web and surfaces download links automatically.

## Tech & Build Overview
- Flutter SDK `>=3.3.0 <4.0.0`, `provider`, `image_picker`, `video_player`, `path_provider`, `shared_preferences`, `uuid`, `share_plus`.
- Android config: `minSdk = 24`, Media3 `1.9.2`, JVM target `17`, CI JDK `21`.
- GitHub Actions workflow: `.github/workflows/multiplatform-release.yml` produces `VideoEditsPro-web.zip`, `VideoEditsPro-android.apk`, `VideoEditsPro-android.aab`, `VideoEditsPro-ios-unsigned.zip`, `VideoEditsPro-macos.zip`, `VideoEditsPro-windows.zip`, and `VideoEditsPro-linux.tar.gz`.
