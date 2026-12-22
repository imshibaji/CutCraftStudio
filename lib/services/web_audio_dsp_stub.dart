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
  // No-op on non-web platforms (native Media3 / AVFoundation engines handle DSP).
}
