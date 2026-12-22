import 'dart:typed_data';

import '../models/export_preset.dart';
import '../models/timeline_models.dart';
import 'web_compositor_io.dart'
    if (dart.library.html) 'web_compositor_web.dart' as impl;

class WebCompositeResult {
  const WebCompositeResult({
    required this.downloadUrl,
    required this.fileName,
    required this.success,
    this.errorMessage,
  });

  final String downloadUrl;
  final String fileName;
  final bool success;
  final String? errorMessage;
}

class WebCompositorService {
  const WebCompositorService._();

  /// Composites EVERY active layer on the timeline (T1 clips, T2+ video/image overlays
  /// with exact scale/pan/opacity/filters/transitions/sourceStartMs, and Text overlays)
  /// into a single downloadable video using Canvas + MediaRecorder on Web.
  static Future<WebCompositeResult> renderCompositeVideo({
    required VideoProject project,
    required ExportConfig config,
    required Map<String, Uint8List> imageBytesByPath,
    required void Function(double progress) onProgress,
    bool Function()? isCancelled,
    String? customFileName,
  }) =>
      impl.renderCompositeVideoImpl(
        project: project,
        config: config,
        imageBytesByPath: imageBytesByPath,
        onProgress: onProgress,
        isCancelled: isCancelled,
        customFileName: customFileName,
      );
}
