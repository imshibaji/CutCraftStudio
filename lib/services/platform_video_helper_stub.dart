String getPlatformLabelImpl() => 'Unknown Platform';
bool isWebImpl() => false;
bool isMobileImpl() => false;
bool supportsFileExportPathImpl() => false;

Future<String> createExportOutputPathImpl(
  String presetId, {
  String? customFileName,
}) async {
  final trimmed = (customFileName ?? '').trim();
  final seq = (DateTime.now().millisecondsSinceEpoch % 10000000).toString().padLeft(7, '0');
  final base = trimmed.isNotEmpty ? trimmed : 'VDP_$seq';
  return '$base.mp4';
}

bool localFileExistsImpl(String path) => false;
