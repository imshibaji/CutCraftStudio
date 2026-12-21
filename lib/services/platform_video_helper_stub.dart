String getPlatformLabelImpl() => 'Unknown Platform';
bool isWebImpl() => false;
bool isMobileImpl() => false;
bool supportsFileExportPathImpl() => false;

Future<String> createExportOutputPathImpl(String presetId) async =>
    'cutcraft_${presetId}_${DateTime.now().millisecondsSinceEpoch}.mp4';

bool localFileExistsImpl(String path) => false;
