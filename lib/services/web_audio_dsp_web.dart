import 'dart:js_interop';

@JS('cutcraftAudioDsp')
external _JSAudioDsp? get _audioDsp;

extension type _JSAudioDsp._(JSObject _) implements JSObject {
  external void apply(JSAny cfg);
}

void applyWebAudioDspImpl({
  required double pitchSemitones,
  required double eq60Hz,
  required double eq230Hz,
  required double eq910Hz,
  required double eq3600Hz,
  required double eq14000Hz,
  required double reverbMix,
  required double reverbRoomSize,
  required double reverbDamping,
  required double echoMix,
  required int echoDelayMs,
  required double echoFeedback,
  required double compressorThresholdDb,
  required double compressorRatio,
  required double modulationMix,
}) {
  try {
    final bridge = _audioDsp;
    if (bridge == null) return;
    final map = <String, Object>{
      'pitchSemitones': pitchSemitones,
      'eq60Hz': eq60Hz,
      'eq230Hz': eq230Hz,
      'eq910Hz': eq910Hz,
      'eq3600Hz': eq3600Hz,
      'eq14000Hz': eq14000Hz,
      'reverbMix': reverbMix,
      'reverbRoomSize': reverbRoomSize,
      'reverbDamping': reverbDamping,
      'echoMix': echoMix,
      'echoDelayMs': echoDelayMs,
      'echoFeedback': echoFeedback,
      'compressorThresholdDb': compressorThresholdDb,
      'compressorRatio': compressorRatio,
      'modulationMix': modulationMix,
    };
    final jsObj = map.jsify();
    if (jsObj != null) {
      bridge.apply(jsObj);
    }
  } catch (_) {}
}
