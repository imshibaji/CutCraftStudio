import 'dart:io';

Future<bool> triggerWebDownloadImpl({
  required String sourceUrl,
  required String fileName,
}) async {
  return false;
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
