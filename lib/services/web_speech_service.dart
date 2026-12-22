import 'web_speech_stub.dart'
    if (dart.library.js_interop) 'web_speech_web.dart';

/// Cross-platform bridge for browser-native real-time speech-to-text scanning
/// into timestamped SRT transcript text (Bengali, English, Hindi, etc.).
class WebSpeechService {
  static bool get isSupported => isWebSpeechSupportedImpl();

  static bool start({
    required String lang,
    required void Function(String srtSoFar, String interim) onUpdate,
    required void Function(String finalSrt, String status) onDone,
  }) {
    return startWebSpeechImpl(
      lang: lang,
      onUpdate: onUpdate,
      onDone: onDone,
    );
  }

  static void stop() => stopWebSpeechImpl();
}
