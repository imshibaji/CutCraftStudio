import 'keep_awake_io.dart' if (dart.library.html) 'keep_awake_web.dart';

class KeepAwakeService {
  KeepAwakeService._();

  static Future<void> setEnabled(bool enabled) => setKeepAwakeImpl(enabled);
}
