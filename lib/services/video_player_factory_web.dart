import 'package:video_player/video_player.dart';

VideoPlayerController? createPlatformVideoControllerImpl(String path) {
  if (path.startsWith('blob:') ||
      path.startsWith('http://') ||
      path.startsWith('https://')) {
    return VideoPlayerController.networkUrl(Uri.parse(path));
  }
  return null;
}
