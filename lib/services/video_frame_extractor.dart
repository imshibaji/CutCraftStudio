import 'dart:typed_data';

import 'video_frame_extractor_stub.dart'
    if (dart.library.html) 'video_frame_extractor_web.dart';

/// Extracts real JPEG video frame bytes in browsers via HTML5 <video> + <canvas>.
/// On non-Web platforms this returns an empty list (Android/iOS use native engine).
Future<List<Uint8List>> extractWebVideoFrames({
  required String path,
  int count = 12,
  int width = 160,
  int height = 90,
}) =>
    extractWebVideoFramesImpl(
      path: path,
      count: count,
      width: width,
      height: height,
    );
