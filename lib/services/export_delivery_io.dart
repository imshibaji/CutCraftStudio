import 'dart:io';

import 'package:flutter/services.dart';

import '../config/app_meta.dart';

const MethodChannel _engineChannel = MethodChannel(AppMeta.methodChannelName);

Future<bool> triggerWebDownloadImpl({
  required String sourceUrl,
  required String fileName,
}) async {
  return false;
}

Future<String?> saveToGalleryImpl(String filePath) async {
  if (filePath.isEmpty || filePath.startsWith('simulated/')) return null;
  if (Platform.isAndroid) {
    try {
      final res = await _engineChannel.invokeMethod<String>(
        'saveToGallery',
        {'path': filePath},
      );
      if (res != null && res.isNotEmpty && !res.startsWith('ERROR:')) {
        return res;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
  return null;
}

Future<String?> openExportLocationImpl(String filePath) async {
  try {
    if (filePath.isEmpty) return 'No export path available.';
    final file = File(filePath);
    final dirPath = file.parent.path;
    if (Platform.isMacOS) {
      await Process.start('open', ['-R', filePath], mode: ProcessStartMode.detached);
      return null;
    } else if (Platform.isWindows) {
      await Process.start('explorer', ['/select,', filePath], mode: ProcessStartMode.detached);
      return null;
    } else if (Platform.isLinux) {
      await Process.start('xdg-open', [Directory(dirPath).existsSync() ? dirPath : filePath],
          mode: ProcessStartMode.detached);
      return null;
    }
    return 'Saved at $filePath';
  } catch (e) {
    return 'Could not open folder: $e';
  }
}
