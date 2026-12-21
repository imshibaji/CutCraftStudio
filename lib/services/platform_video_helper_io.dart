import 'dart:io';

import 'package:path_provider/path_provider.dart';

String getPlatformLabelImpl() {
  if (Platform.isAndroid) return 'Android';
  if (Platform.isIOS) return 'iOS';
  if (Platform.isMacOS) return 'macOS Desktop';
  if (Platform.isWindows) return 'Windows Desktop';
  if (Platform.isLinux) return 'Linux Desktop';
  return Platform.operatingSystem;
}

bool isWebImpl() => false;

bool isMobileImpl() => Platform.isAndroid || Platform.isIOS;

bool supportsFileExportPathImpl() => true;

Future<String> createExportOutputPathImpl(String presetId) async {
  final dir = await getApplicationDocumentsDirectory();
  final exportsDir = Directory('${dir.path}/exports');
  if (!exportsDir.existsSync()) {
    exportsDir.createSync(recursive: true);
  }
  final timestamp = DateTime.now().millisecondsSinceEpoch;
  return '${exportsDir.path}/cutcraft_${presetId}_$timestamp.mp4';
}

bool localFileExistsImpl(String path) => File(path).existsSync();
