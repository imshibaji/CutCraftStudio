String getPlatformLabelImpl() => 'Web Browser';

bool isWebImpl() => true;

bool isMobileImpl() => false;

bool supportsFileExportPathImpl() => false;

Future<String> createExportOutputPathImpl(
  String presetId, {
  String? customFileName,
}) async {
  final trimmed = (customFileName ?? '').trim().replaceAll(RegExp(r'[^A-Za-z0-9_\- ]'), '_');
  final seq = (DateTime.now().millisecondsSinceEpoch % 10000000).toString().padLeft(7, '0');
  final base = trimmed.isNotEmpty ? trimmed : 'VDP_$seq';
  return 'web_export/$base.mp4';
}

bool localFileExistsImpl(String path) =>
    path.startsWith('blob:') ||
    path.startsWith('http://') ||
    path.startsWith('https://');
