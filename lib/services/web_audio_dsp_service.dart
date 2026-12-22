import '../models/timeline_models.dart';
import 'web_audio_dsp_stub.dart'
    if (dart.library.js_interop) 'web_audio_dsp_web.dart';

/// Applies real-time speed-independent Audio DSP (true pitch shift, 5-band EQ,
/// echo, reverb, ring modulation, compressor) to active live preview media.
class WebAudioDspService {
  static void apply({
    required AudioDspConfig dsp,
    required double effectivePitchSemitones,
  }) {
    applyWebAudioDspImpl(
      pitchSemitones: effectivePitchSemitones,
      eq60Hz: dsp.eq60Hz,
      eq230Hz: dsp.eq230Hz,
      eq910Hz: dsp.eq910Hz,
      eq3600Hz: dsp.eq3600Hz,
      eq14000Hz: dsp.eq14000Hz,
      reverbMix: dsp.reverbMix,
      reverbRoomSize: dsp.reverbRoomSize,
      reverbDamping: dsp.reverbDamping,
      echoMix: dsp.echoMix,
      echoDelayMs: dsp.echoDelayMs,
      echoFeedback: dsp.echoFeedback,
      compressorThresholdDb: dsp.compressorThresholdDb,
      compressorRatio: dsp.compressorRatio,
      modulationMix: dsp.modulationMix,
    );
  }
}
