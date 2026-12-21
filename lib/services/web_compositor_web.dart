// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:math' as math;
import 'dart:typed_data';

import '../models/export_preset.dart';
import '../models/timeline_models.dart';
import 'web_compositor_service.dart';

String _cssFilter(ColorAdjustments adj) {
  final bright = (1.0 + adj.brightness * 0.6).clamp(0.2, 2.2);
  final cont = (1.0 + adj.contrast * 0.6).clamp(0.2, 2.5);
  final sat = (1.0 + adj.saturation * 0.7).clamp(0.0, 2.8);
  final parts = <String>[
    'brightness(${(bright * 100).round()}%)',
    'contrast(${(cont * 100).round()}%)',
    'saturate(${(sat * 100).round()}%)',
  ];
  switch (adj.filterPreset.toLowerCase()) {
    case 'bw':
      parts.add('grayscale(100%)');
    case 'vintage':
      parts.add('sepia(65%)');
    case 'warm':
      parts.add('sepia(25%)');
      parts.add('hue-rotate(-10deg)');
    case 'cool':
      parts.add('hue-rotate(15deg)');
    case 'vivid':
      parts.add('saturate(145%)');
    case 'cinema':
      parts.add('contrast(112%)');
      parts.add('saturate(90%)');
    case 'dramatic':
      parts.add('contrast(125%)');
      parts.add('saturate(80%)');
    default:
      break;
  }
  return parts.join(' ');
}

Future<html.VideoElement?> _loadVideo(String src) async {
  if (src.isEmpty) return null;
  final v = html.VideoElement()
    ..src = src
    ..crossOrigin = 'anonymous'
    ..muted = true
    ..setAttribute('playsinline', 'true')
    ..preload = 'auto';
  try {
    await v.onLoadedMetadata.first.timeout(const Duration(seconds: 6));
    return v;
  } catch (_) {
    return null;
  }
}

Future<html.ImageElement?> _loadImage(String src, Uint8List? bytes) async {
  final img = html.ImageElement()..crossOrigin = 'anonymous';
  if (bytes != null && bytes.isNotEmpty) {
    final b64 = base64Encode(bytes);
    img.src = 'data:image/png;base64,$b64';
  } else if (src.isNotEmpty) {
    img.src = src;
  } else {
    return null;
  }
  try {
    await img.onLoad.first.timeout(const Duration(seconds: 5));
    return img;
  } catch (_) {
    return null;
  }
}

Future<void> _seekVideo(html.VideoElement v, int ms) async {
  final target = (ms / 1000.0).clamp(0.0, math.max(0.0, v.duration.isFinite ? v.duration - 0.02 : 0.0));
  if ((v.currentTime - target).abs() < 0.04) return;
  final done = v.onSeeked.first.timeout(const Duration(milliseconds: 450));
  v.currentTime = target;
  try {
    await done;
  } catch (_) {}
}

void _drawCover(
  html.CanvasRenderingContext2D ctx,
  html.CanvasImageSource src,
  double srcW,
  double srcH,
  double dx,
  double dy,
  double dw,
  double dh,
) {
  if (srcW <= 0 || srcH <= 0 || dw <= 0 || dh <= 0) return;
  final srcRatio = srcW / srcH;
  final dstRatio = dw / dh;
  double sx = 0, sy = 0, sw = srcW, sh = srcH;
  if (srcRatio > dstRatio) {
    sw = srcH * dstRatio;
    sx = (srcW - sw) / 2;
  } else {
    sh = srcW / dstRatio;
    sy = (srcH - sh) / 2;
  }
  ctx.drawImageScaledFromSource(src, sx, sy, sw, sh, dx, dy, dw, dh);
}

void _drawContain(
  html.CanvasRenderingContext2D ctx,
  html.CanvasImageSource src,
  double srcW,
  double srcH,
  double dx,
  double dy,
  double dw,
  double dh,
) {
  if (srcW <= 0 || srcH <= 0 || dw <= 0 || dh <= 0) return;
  final scale = math.min(dw / srcW, dh / srcH);
  final rw = srcW * scale;
  final rh = srcH * scale;
  final rx = dx + (dw - rw) / 2;
  final ry = dy + (dh - rh) / 2;
  ctx.drawImageScaled(src, rx, ry, rw, rh);
}

Future<WebCompositeResult> renderCompositeVideoImpl({
  required VideoProject project,
  required ExportConfig config,
  required Map<String, Uint8List> imageBytesByPath,
  required void Function(double progress) onProgress,
  bool Function()? isCancelled,
}) async {
  final totalMs = math.max(500, project.totalDurationMs);
  final width = config.preset.width > 0 ? config.preset.width : 1280;
  final height = config.preset.height > 0 ? config.preset.height : 720;
  final fps = config.fps.clamp(15, 60);
  // Keep browser frame-stepping responsive & fast while preserving full multi-track fidelity
  final frameStepMs = math.max(33, (1000 / math.min(fps, 24)).round());

  final canvas = html.CanvasElement(width: width, height: height);
  final ctx = canvas.context2D;

  // 1. Pre-load T1 clips & T2+ overlays (videos & images)
  final mainVideos = <String, html.VideoElement>{};
  for (final clip in project.clips) {
    if (!mainVideos.containsKey(clip.sourcePath)) {
      final v = await _loadVideo(clip.sourcePath);
      if (v != null) mainVideos[clip.sourcePath] = v;
    }
  }

  final ovVideos = <String, html.VideoElement>{};
  final ovImages = <String, html.ImageElement>{};
  for (final item in project.overlayTracks) {
    if (item.type == OverlayTrackType.video && !ovVideos.containsKey(item.id)) {
      final v = await _loadVideo(item.sourcePath);
      if (v != null) ovVideos[item.id] = v;
    } else if (item.type == OverlayTrackType.image && !ovImages.containsKey(item.id)) {
      final im = await _loadImage(item.sourcePath, imageBytesByPath[item.sourcePath]);
      if (im != null) ovImages[item.id] = im;
    }
  }

  // 2. Start MediaRecorder on canvas stream
  final stream = canvas.captureStream(fps);
  String mimeType = 'video/webm;codecs=vp9';
  if (!html.MediaRecorder.isTypeSupported(mimeType)) {
    mimeType = 'video/webm;codecs=vp8';
  }
  if (!html.MediaRecorder.isTypeSupported(mimeType)) {
    mimeType = 'video/webm';
  }
  final recorder = html.MediaRecorder(stream, {'mimeType': mimeType});
  final chunks = <html.Blob>[];
  final stopCompleter = Completer<void>();

  recorder.addEventListener('dataavailable', (event) {
    final blobEvent = event as html.BlobEvent;
    if (blobEvent.data != null && blobEvent.data!.size > 0) {
      chunks.add(blobEvent.data!);
    }
  });
  recorder.addEventListener('stop', (_) {
    if (!stopCompleter.isCompleted) stopCompleter.complete();
  });

  recorder.start();

  // Sort overlays ascending by trackIndex so higher tracks render cleanly on top
  final visualOverlays = project.overlayTracks
      .where((t) => t.type == OverlayTrackType.video || t.type == OverlayTrackType.image)
      .toList()
    ..sort((a, b) => a.trackIndex.compareTo(b.trackIndex));

  // Precompute T1 clip timeline spans
  final mainSpans = <({VideoClip clip, int startMs, int endMs})>[];
  int cursor = 0;
  for (final c in project.clips) {
    final end = cursor + c.effectiveDurationMs;
    mainSpans.add((clip: c, startMs: cursor, endMs: end));
    cursor = end;
  }

  // 3. Render every frame across the full multi-track timeline
  for (int t = 0; t <= totalMs; t += frameStepMs) {
    if (isCancelled?.call() ?? false) {
      try {
        recorder.stop();
      } catch (_) {}
      return const WebCompositeResult(
        downloadUrl: '',
        fileName: '',
        success: false,
        errorMessage: 'Export cancelled',
      );
    }

    ctx.save();
    ctx.filter = 'none';
    ctx.globalAlpha = 1.0;
    ctx.fillStyle = '#000000';
    ctx.fillRect(0, 0, width, height);

    // 3a. Base T1 Clip
    for (final span in mainSpans) {
      if (t >= span.startMs && t < span.endMs) {
        final v = mainVideos[span.clip.sourcePath];
        if (v != null) {
          final offsetMs = ((t - span.startMs) * span.clip.speed).round();
          await _seekVideo(v, span.clip.trimStartMs + offsetMs);
          ctx.save();
          ctx.filter = _cssFilter(span.clip.adjustments);
          if (span.clip.transitionIn == TransitionType.fade &&
              span.clip.transitionDurationMs > 0) {
            final local = t - span.startMs;
            if (local < span.clip.transitionDurationMs) {
              ctx.globalAlpha = (local / span.clip.transitionDurationMs).clamp(0.0, 1.0);
            }
          }
          _drawCover(
            ctx,
            v,
            v.videoWidth.toDouble(),
            v.videoHeight.toDouble(),
            0,
            0,
            width.toDouble(),
            height.toDouble(),
          );
          ctx.restore();
        }
        break;
      }
    }

    // 3b. Every active T2+ Overlay Video & Image (with scale, pan, opacity, filters, transitions, sourceStartMs!)
    for (final item in visualOverlays) {
      if (t < item.startTimeMs || t > item.endTimeMs) continue;
      final pose = item.sampleAt(t);
      final scale = pose.scale.clamp(0.15, 4.0);
      final dw = width * scale;
      final dh = height * scale;
      final dx = (width * pose.x) - (dw / 2);
      final dy = (height * pose.y) - (dh / 2);

      double alpha = pose.opacity.clamp(0.0, 1.0);
      if (item.transitionIn == TransitionType.fade && item.transitionDurationMs > 0) {
        final local = t - item.startTimeMs;
        if (local < item.transitionDurationMs) {
          alpha *= (local / item.transitionDurationMs).clamp(0.0, 1.0);
        }
      }

      ctx.save();
      ctx.globalAlpha = alpha;
      ctx.filter = _cssFilter(item.adjustments);

      if (item.type == OverlayTrackType.video) {
        final ov = ovVideos[item.id];
        if (ov != null) {
          final srcMs = item.sourceStartMs + ((t - item.startTimeMs) * item.speed).round();
          await _seekVideo(ov, srcMs);
          _drawCover(ctx, ov, ov.videoWidth.toDouble(), ov.videoHeight.toDouble(), dx, dy, dw, dh);
        }
      } else {
        final im = ovImages[item.id];
        if (im != null) {
          _drawContain(ctx, im, im.naturalWidth.toDouble(), im.naturalHeight.toDouble(), dx, dy, dw, dh);
        }
      }
      ctx.restore();
    }

    // 3c. Every active Text Overlay
    for (final ov in project.overlays) {
      if (t < ov.startTimeMs || t > ov.endTimeMs) continue;
      ctx.save();
      ctx.filter = 'none';
      ctx.globalAlpha = 1.0;
      final fontSize = (ov.fontSize * (height / 720.0)).round().clamp(14, 140);
      ctx.font = 'bold ${fontSize}px sans-serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      final tx = width * ov.xRatio;
      final ty = height * ov.yRatio;
      final hex = (ov.colorValue & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
      ctx.fillStyle = 'rgba(0,0,0,0.65)';
      ctx.fillText(ov.text, tx + 2, ty + 2);
      ctx.fillStyle = '#$hex';
      ctx.fillText(ov.text, tx, ty);
      ctx.restore();
    }

    ctx.restore();
    onProgress((t / totalMs).clamp(0.0, 0.99));
    // Yield briefly so MediaRecorder encodes each rendered frame smoothly
    await Future<void>.delayed(Duration(milliseconds: frameStepMs));
  }

  recorder.stop();
  await stopCompleter.future.timeout(const Duration(seconds: 5), onTimeout: () {});
  onProgress(1.0);

  final blob = html.Blob(chunks, mimeType);
  final downloadUrl = html.Url.createObjectUrlFromBlob(blob);
  final fileName = 'cutcraft_${config.preset.id}_${fps}fps.webm';

  // Auto-trigger browser download
  final anchor = html.AnchorElement(href: downloadUrl)
    ..setAttribute('download', fileName)
    ..style.display = 'none';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();

  return WebCompositeResult(
    downloadUrl: downloadUrl,
    fileName: fileName,
    success: true,
  );
}
