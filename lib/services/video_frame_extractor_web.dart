// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';

Future<List<Uint8List>> extractWebVideoFramesImpl({
  required String path,
  int count = 12,
  int width = 160,
  int height = 90,
}) async {
  if (count <= 0 ||
      !(path.startsWith('blob:') ||
          path.startsWith('http://') ||
          path.startsWith('https://'))) {
    return const [];
  }

  final video = html.VideoElement()
    ..src = path
    ..crossOrigin = 'anonymous'
    ..muted = true
    ..preload = 'auto';

  final frames = <Uint8List>[];
  try {
    await video.onLoadedMetadata.first.timeout(const Duration(seconds: 6));
    final duration = video.duration.toDouble();
    if (!duration.isFinite || duration <= 0) return const [];

    final canvas = html.CanvasElement(width: width, height: height);
    final ctx = canvas.context2D;

    for (int i = 0; i < count; i++) {
      final targetSec =
          count == 1 ? 0.0 : (i / (count - 1)) * (duration - 0.05).clamp(0.0, duration);
      final seekCompleter = Completer<void>();
      StreamSubscription<html.Event>? sub;
      sub = video.onSeeked.listen((_) {
        sub?.cancel();
        if (!seekCompleter.isCompleted) seekCompleter.complete();
      });
      video.currentTime = targetSec;
      await seekCompleter.future.timeout(
        const Duration(seconds: 3),
        onTimeout: () => sub?.cancel(),
      );

      ctx.drawImageScaled(video, 0, 0, width, height);
      final dataUrl = canvas.toDataUrl('image/jpeg', 0.65);
      final commaIdx = dataUrl.indexOf(',');
      if (commaIdx >= 0) {
        final base64Str = dataUrl.substring(commaIdx + 1);
        frames.add(base64Decode(base64Str));
      }
    }
  } catch (_) {
    // Return whatever frames were captured cleanly.
  } finally {
    video.removeAttribute('src');
    video.load();
  }
  return frames;
}
