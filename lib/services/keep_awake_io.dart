import 'dart:io';

import 'video_engine_channel.dart';

Process? _caffeinateProc;

Future<void> setKeepAwakeImpl(bool enabled) async {
  try {
    if (Platform.isAndroid || Platform.isIOS) {
      await VideoEngineChannel.setKeepAwake(enabled);
      return;
    }
    if (Platform.isMacOS) {
      if (enabled) {
        if (_caffeinateProc == null) {
          _caffeinateProc = await Process.start('caffeinate', ['-d', '-i']);
        }
      } else {
        _caffeinateProc?.kill();
        _caffeinateProc = null;
      }
    }
  } catch (_) {}
}
