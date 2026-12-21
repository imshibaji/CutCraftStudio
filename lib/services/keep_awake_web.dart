import 'dart:js_interop';

@JS('navigator.wakeLock')
external _JSWakeLock? get _wakeLock;

extension type _JSWakeLock._(JSObject _) implements JSObject {
  external JSPromise<_JSWakeLockSentinel> request(String type);
}

extension type _JSWakeLockSentinel._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> release();
}

_JSWakeLockSentinel? _activeSentinel;

Future<void> setKeepAwakeImpl(bool enabled) async {
  try {
    final wl = _wakeLock;
    if (wl == null) return;
    if (enabled) {
      _activeSentinel ??= await wl.request('screen').toDart;
    } else {
      final s = _activeSentinel;
      _activeSentinel = null;
      if (s != null) await s.release().toDart;
    }
  } catch (_) {}
}
