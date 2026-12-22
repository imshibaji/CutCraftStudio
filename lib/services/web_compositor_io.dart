import 'dart:typed_data';

import '../models/export_preset.dart';
import '../models/timeline_models.dart';
import 'web_compositor_service.dart';

Future<WebCompositeResult> renderCompositeVideoImpl({
  required VideoProject project,
  required ExportConfig config,
  required Map<String, Uint8List> imageBytesByPath,
  required void Function(double progress) onProgress,
  bool Function()? isCancelled,
  String? customFileName,
}) async {
  return const WebCompositeResult(
    downloadUrl: '',
    fileName: '',
    success: false,
    errorMessage: 'Web compositor is only used in browser builds.',
  );
}
