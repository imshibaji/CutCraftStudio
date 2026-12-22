import 'dart:js_interop';

@JS('cutcraftSpeech')
external _JSSpeechBridge? get _speechBridge;

extension type _JSSpeechBridge._(JSObject _) implements JSObject {
  external bool isSupported();
  external bool start(
    String lang,
    JSFunction onUpdate,
    JSFunction onDone,
  );
  external void stop();
}

bool isWebSpeechSupportedImpl() {
  try {
    final b = _speechBridge;
    if (b == null) return false;
    return b.isSupported();
  } catch (_) {
    return false;
  }
}

bool startWebSpeechImpl({
  required String lang,
  required void Function(String srtSoFar, String interim) onUpdate,
  required void Function(String finalSrt, String status) onDone,
}) {
  try {
    final b = _speechBridge;
    if (b == null) {
      onDone('', 'Speech engine not loaded. Hard-refresh the browser.');
      return false;
    }
    final jsUpdate = ((JSString srt, JSString interim) {
      onUpdate(srt.toDart, interim.toDart);
    }).toJS;
    final jsDone = ((JSString finalSrt, JSString status) {
      onDone(finalSrt.toDart, status.toDart);
    }).toJS;
    return b.start(lang, jsUpdate, jsDone);
  } catch (e) {
    onDone('', 'Speech scan error: $e');
    return false;
  }
}

void stopWebSpeechImpl() {
  try {
    _speechBridge?.stop();
  } catch (_) {}
}
