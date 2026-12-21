import 'audio_picker_io.dart'
    if (dart.library.html) 'audio_picker_web.dart' as impl;

class PickedAudioFile {
  const PickedAudioFile({
    required this.name,
    required this.path,
    this.durationMs = 8000,
  });

  final String name;
  final String path;
  final int durationMs;
}

class AudioPickerService {
  const AudioPickerService._();

  /// Opens a real audio file picker on Web (mp3, wav, m4a, aac, ogg, flac).
  /// Returns null on unsupported platforms or if the user cancels.
  static Future<PickedAudioFile?> pickAudioFile() => impl.pickAudioFileImpl();
}
