import 'dart:io';

import 'package:path_provider/path_provider.dart';

bool get supportsLocalModelDownload => true;

Future<Directory> _modelsDir() async {
  final base = await getApplicationSupportDirectory();
  final dir = Directory('${base.path}${Platform.pathSeparator}whisper_models');
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  return dir;
}

Future<String?> getModelPath(String filename) async {
  final dir = await _modelsDir();
  return '${dir.path}${Platform.pathSeparator}$filename';
}

Future<bool> isModelDownloaded(String filename) async {
  final path = await getModelPath(filename);
  if (path == null) return false;
  final file = File(path);
  return await file.exists() && await file.length() > 1024 * 1024;
}

Future<String?> downloadModel({
  required String url,
  required String filename,
  required void Function(double progress) onProgress,
}) async {
  final path = await getModelPath(filename);
  if (path == null) return 'Could not resolve local model storage.';
  final tempFile = File('$path.part');
  final client = HttpClient();
  try {
    final req = await client.getUrl(Uri.parse(url));
    final res = await req.close();
    if (res.statusCode < 200 || res.statusCode >= 300) {
      return 'Download failed (HTTP ${res.statusCode})';
    }
    final total = res.contentLength;
    int received = 0;
    final sink = tempFile.openWrite();
    await for (final chunk in res) {
      sink.add(chunk);
      received += chunk.length;
      if (total > 0) {
        onProgress((received / total).clamp(0.0, 1.0));
      }
    }
    await sink.flush();
    await sink.close();
    await tempFile.rename(path);
    onProgress(1.0);
    return null;
  } catch (e) {
    if (await tempFile.exists()) {
      await tempFile.delete();
    }
    return 'Download error: $e';
  } finally {
    client.close(force: true);
  }
}
