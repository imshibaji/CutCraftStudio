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

String _sanitizeName(String? raw) {
  final trimmed = (raw ?? '').trim().replaceAll(RegExp(r'\.(mp4|mov|webm)$', caseSensitive: false), '');
  final cleaned = trimmed.replaceAll(RegExp(r'[^A-Za-z0-9_\- ]'), '_').trim();
  if (cleaned.isNotEmpty) return cleaned;
  final seq = (DateTime.now().millisecondsSinceEpoch % 10000000).toString().padLeft(7, '0');
  return 'VDP_$seq';
}

Future<String> createExportOutputPathImpl(
  String presetId, {
  String? customFileName,
}) async {
  final dir = await getApplicationDocumentsDirectory();
  final exportsDir = Directory('${dir.path}/exports');
  if (!exportsDir.existsSync()) {
    exportsDir.createSync(recursive: true);
  }
  final base = _sanitizeName(customFileName);
  return '${exportsDir.path}/$base.mp4';
}

bool localFileExistsImpl(String path) => File(path).existsSync();
