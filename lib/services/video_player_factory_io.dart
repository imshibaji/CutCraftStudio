import 'dart:io';

import 'package:video_player/video_player.dart';

VideoPlayerController? createPlatformVideoControllerImpl(String path) {
  if (path.startsWith('http://') || path.startsWith('https://')) {
    return VideoPlayerController.networkUrl(Uri.parse(path));
  }
  final file = File(path);
  if (!file.existsSync()) return null;
  return VideoPlayerController.file(file);
}
