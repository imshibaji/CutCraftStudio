String getPlatformLabelImpl() => 'Web Browser';

bool isWebImpl() => true;

bool isMobileImpl() => false;

bool supportsFileExportPathImpl() => false;

Future<String> createExportOutputPathImpl(String presetId) async {
  final timestamp = DateTime.now().millisecondsSinceEpoch;
  return 'web_export/cutcraft_${presetId}_$timestamp.mp4';
}

bool localFileExistsImpl(String path) =>
    path.startsWith('blob:') ||
    path.startsWith('http://') ||
    path.startsWith('https://');
