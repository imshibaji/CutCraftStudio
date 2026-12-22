bool get supportsLocalModelDownload => false;

Future<String?> getModelPath(String filename) async => null;

Future<bool> isModelDownloaded(String filename) async => false;

Future<String?> downloadModel({
  required String url,
  required String filename,
  required void Function(double progress) onProgress,
}) async {
  return 'Direct GGML download is for Mobile/Desktop. On Web, paste Whisper JSON/SRT/VTT below to cut custom words immediately.';
}
