// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:js_interop';

import '../models/export_preset.dart';
import '../models/timeline_models.dart';
import 'web_compositor_service.dart';

/// ColorAdjustments uses: brightness neutral=0.0 (-0.5..0.5), contrast neutral=1.0 (0.5..1.5),
/// saturation neutral=1.0 (0.0..2.0). Never add 1.0 to contrast or saturation!
String _cssFilter(ColorAdjustments adj) {
  final isNeutral = adj.filterPreset.toLowerCase() == 'none' &&
      adj.brightness.abs() < 0.01 &&
      (adj.contrast - 1.0).abs() < 0.01 &&
      (adj.saturation - 1.0).abs() < 0.01;
  if (isNeutral) return 'none';

  final bright = (1.0 + adj.brightness).clamp(0.4, 1.8);
  final cont = adj.contrast.clamp(0.4, 1.8);
  final sat = adj.saturation.clamp(0.0, 2.2);
  final parts = <String>[
    'brightness(${(bright * 100).round()}%)',
    'contrast(${(cont * 100).round()}%)',
    'saturate(${(sat * 100).round()}%)',
  ];
  switch (adj.filterPreset.toLowerCase()) {
    case 'bw':
      parts.add('grayscale(100%)');
    case 'vintage':
      parts.add('sepia(55%)');
    case 'warm':
      parts.add('sepia(22%)');
      parts.add('hue-rotate(-8deg)');
    case 'cool':
      parts.add('hue-rotate(12deg)');
    case 'vivid':
      parts.add('saturate(130%)');
    case 'cinema':
      parts.add('contrast(108%)');
      parts.add('saturate(92%)');
    case 'dramatic':
      parts.add('contrast(118%)');
      parts.add('saturate(85%)');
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
    ..muted = false
    ..volume = 1.0
    ..setAttribute('playsinline', 'true')
    ..preload = 'auto';
  try {
    await v.onLoadedMetadata.first.timeout(const Duration(seconds: 5));
    return v;
  } catch (_) {
    return null;
  }
}

Future<html.AudioElement?> _loadAudio(String src) async {
  if (src.isEmpty) return null;
  final a = html.AudioElement(src)
    ..crossOrigin = 'anonymous'
    ..muted = false
    ..volume = 1.0
    ..preload = 'auto';
  try {
    await a.onLoadedMetadata.first.timeout(const Duration(seconds: 4));
    return a;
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
    await img.onLoad.first.timeout(const Duration(seconds: 4));
    return img;
  } catch (_) {
    return null;
  }
}

void _syncMediaPlayState(
  html.MediaElement m,
  int targetMs,
  double playbackSpeed, {
  bool forceSeek = false,
}) {
  final dur = m.duration;
  final maxSec = dur.isFinite ? math.max(0.0, dur - 0.03) : targetMs / 1000.0;
  final targetSec = (targetMs / 1000.0).clamp(0.0, maxSec);
  final desiredRate = playbackSpeed.clamp(0.25, 4.0);
  if ((m.playbackRate - desiredRate).abs() > 0.02) {
    m.playbackRate = desiredRate;
  }
  if (forceSeek || (m.currentTime - targetSec).abs() > 0.35) {
    try {
      m.currentTime = targetSec;
    } catch (_) {}
  }
  if (m.paused) {
    m.play().catchError((_) {});
  }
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

double _resolveMainClipAudioGain(VideoClip clip, VideoProject project, int playheadMs) {
  if (!clip.isAudioDetached) {
    return clip.isMuted ? 0.0 : clip.volume.clamp(0.0, 1.0);
  }
  for (final t in project.overlayTracks) {
    if (t.detachedFromClipId == clip.id &&
        playheadMs >= t.startTimeMs &&
        playheadMs <= t.endTimeMs) {
      return t.isMuted ? 0.0 : t.volume.clamp(0.0, 1.0);
    }
  }
  return 0.0;
}

double _resolveOverlayAudioGain(OverlayTrackItem item, VideoProject project, int playheadMs) {
  if (!item.isAudioDetached) {
    return item.isMuted ? 0.0 : item.volume.clamp(0.0, 1.0);
  }
  for (final t in project.overlayTracks) {
    if (t.detachedFromClipId == item.id &&
        playheadMs >= t.startTimeMs &&
        playheadMs <= t.endTimeMs) {
      return t.isMuted ? 0.0 : t.volume.clamp(0.0, 1.0);
    }
  }
  return 0.0;
}



@JS('AudioContext')
extension type _JSAudioContext._(JSObject _) implements JSObject {
  external factory _JSAudioContext();
  external JSPromise<JSAny?> resume();
  external JSPromise<JSAny?> close();
  external _JSMediaStreamDestination createMediaStreamDestination();
  external _JSAudioNode createMediaElementSource(JSAny mediaElement);
  external _JSGainNode createGain();
}

extension type _JSAudioNode._(JSObject _) implements JSObject {
  external _JSAudioNode connect(JSObject destination);
}

extension type _JSGainNode._(JSObject _) implements _JSAudioNode {
  external _JSAudioParam get gain;
}

extension type _JSAudioParam._(JSObject _) implements JSObject {
  external double get value;
  external set value(double v);
}

extension type _JSMediaStream._(JSObject _) implements JSObject {
  external JSArray<JSObject> getAudioTracks();
  external void addTrack(JSObject track);
}

extension type _JSMediaStreamDestination._(JSObject _) implements JSObject {
  external _JSMediaStream get stream;
}

void _setGain(_JSAudioParam? gainParam, double value) {
  if (gainParam == null) return;
  try {
    gainParam.value = value;
  } catch (_) {}
}

Future<WebCompositeResult> renderCompositeVideoImpl({
  required VideoProject project,
  required ExportConfig config,
  required Map<String, Uint8List> imageBytesByPath,
  required void Function(double progress) onProgress,
  bool Function()? isCancelled,
  String? customFileName,
}) async {
  final totalMs = math.max(500, project.totalDurationMs);
  final fastMode = config.fps <= 30;
  final targetFps = fastMode ? math.min(config.fps, 24) : config.fps.clamp(24, 60);
  final rawW = config.preset.width > 0 ? config.preset.width : 1280;
  final rawH = config.preset.height > 0 ? config.preset.height : 720;
  final scaleCap = (fastMode && rawW > 1280) ? (1280 / rawW) : 1.0;
  final width = ((rawW * scaleCap).round() ~/ 2) * 2;
  final height = ((rawH * scaleCap).round() ~/ 2) * 2;

  final canvas = html.CanvasElement(width: width, height: height);
  final ctx = canvas.context2D;

  // 1. Pre-load T1 clips, T2+ overlay videos/images, and standalone audio tracks in parallel
  final uniqueMainPaths = project.clips.map((c) => c.sourcePath).toSet().toList();
  final mainVideos = <String, html.VideoElement>{};
  await Future.wait(uniqueMainPaths.map((p) async {
    final v = await _loadVideo(p);
    if (v != null) mainVideos[p] = v;
  }));

  final ovVideos = <String, html.VideoElement>{};
  final ovImages = <String, html.ImageElement>{};
  final bgAudios = <String, html.AudioElement>{};
  await Future.wait(project.overlayTracks.map((item) async {
    if (item.type == OverlayTrackType.video) {
      final v = await _loadVideo(item.sourcePath);
      if (v != null) ovVideos[item.id] = v;
    } else if (item.type == OverlayTrackType.image) {
      final im = await _loadImage(item.sourcePath, imageBytesByPath[item.sourcePath]);
      if (im != null) ovImages[item.id] = im;
    } else if (item.type == OverlayTrackType.audio &&
        item.detachedFromClipId == null &&
        item.sourcePath.isNotEmpty) {
      final a = await _loadAudio(item.sourcePath);
      if (a != null) bgAudios[item.id] = a;
    }
  }));

  // 2. Build unified Video + Mixed Audio MediaStream via Web Audio API!
  final stream = canvas.captureStream(targetFps);
  _JSAudioContext? audioCtx;
  final mainGains = <String, _JSAudioParam>{};
  final ovGains = <String, _JSAudioParam>{};
  final bgGains = <String, _JSAudioParam>{};

  try {
    final ac = _JSAudioContext();
    audioCtx = ac;
    await ac.resume().toDart;
    final dest = ac.createMediaStreamDestination();

    _JSAudioParam connectElement(html.MediaElement element) {
      final srcNode = ac.createMediaElementSource(element as JSAny);
      final gainNode = ac.createGain();
      final gainParam = gainNode.gain;
      gainParam.value = 0.0;
      srcNode.connect(gainNode);
      gainNode.connect(dest);
      return gainParam;
    }

    for (final entry in mainVideos.entries) {
      mainGains[entry.key] = connectElement(entry.value);
    }
    for (final entry in ovVideos.entries) {
      ovGains[entry.key] = connectElement(entry.value);
    }
    for (final entry in bgAudios.entries) {
      bgGains[entry.key] = connectElement(entry.value);
    }
    final targetStream = (stream as JSAny) as _JSMediaStream;
    final audioTracks = dest.stream.getAudioTracks().toDart;
    for (final track in audioTracks) {
      targetStream.addTrack(track);
    }
  } catch (_) {
    // Proceed with video-only if browser blocks Web Audio in this context
  }

  // 3. Prefer native MP4 (H.264/AAC) when supported; otherwise VP8/Opus WebM with audio
  const candidates = <({String mime, String ext})>[
    (mime: 'video/mp4;codecs=avc1.42E01E,mp4a.40.2', ext: 'mp4'),
    (mime: 'video/mp4', ext: 'mp4'),
    (mime: 'video/webm;codecs=vp9,opus', ext: 'webm'),
    (mime: 'video/webm;codecs=vp8,opus', ext: 'webm'),
    (mime: 'video/webm', ext: 'webm'),
  ];
  String mimeType = 'video/webm';
  String ext = 'webm';
  for (final cand in candidates) {
    if (html.MediaRecorder.isTypeSupported(cand.mime)) {
      mimeType = cand.mime;
      ext = cand.ext;
      break;
    }
  }

  final targetVideoBps = config.effectiveVideoBitrateBps.clamp(250000, 12000000);
  final targetAudioBps = config.effectiveAudioBitrateBps.clamp(48000, 192000);
  final recorder = html.MediaRecorder(stream, {
    'mimeType': mimeType,
    'videoBitsPerSecond': targetVideoBps,
    'audioBitsPerSecond': targetAudioBps,
  });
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

  final visualOverlays = project.overlayTracks
      .where((t) => t.type == OverlayTrackType.video || t.type == OverlayTrackType.image)
      .toList()
    ..sort((a, b) => a.trackIndex.compareTo(b.trackIndex));

  final standaloneAudios = project.overlayTracks
      .where((t) => t.type == OverlayTrackType.audio && t.detachedFromClipId == null)
      .toList();

  final mainSpans = <({VideoClip clip, int startMs, int endMs})>[];
  int cursor = 0;
  for (final c in project.clips) {
    final end = cursor + c.effectiveDurationMs;
    mainSpans.add((clip: c, startMs: cursor, endMs: end));
    cursor = end;
  }

  // 4. Continuous real-time playback capture with synchronized multi-track audio!
  recorder.start(250);
  final sw = Stopwatch()..start();
  final frameIntervalMs = (1000 / targetFps).round().clamp(16, 67);
  String? lastMainClipId;
  final activeOvIds = <String>{};
  final activeBgIds = <String>{};

  while (sw.elapsedMilliseconds <= totalMs) {
    if (isCancelled?.call() ?? false) {
      for (final v in mainVideos.values) {
        v.pause();
      }
      for (final v in ovVideos.values) {
        v.pause();
      }
      for (final a in bgAudios.values) {
        a.pause();
      }
      try {
        recorder.stop();
      } catch (_) {}
      if (audioCtx != null) {
        try {
          await audioCtx.close().toDart;
        } catch (_) {}
      }
      return const WebCompositeResult(
        downloadUrl: '',
        fileName: '',
        success: false,
        errorMessage: 'Export cancelled',
      );
    }

    final t = sw.elapsedMilliseconds;
    ctx.save();
    ctx.filter = 'none';
    ctx.globalAlpha = 1.0;
    ctx.fillStyle = '#000000';
    ctx.fillRect(0, 0, width, height);

    // Silence all main gains by default; activate only the active clip
    for (final g in mainGains.values) {
      _setGain(g, 0.0);
    }

    // 4a. Base T1 Clip
    for (final span in mainSpans) {
      if (t >= span.startMs && t < span.endMs) {
        final v = mainVideos[span.clip.sourcePath];
        if (v != null) {
          final isNewClip = lastMainClipId != span.clip.id;
          lastMainClipId = span.clip.id;
          final targetMs = span.clip.trimStartMs + ((t - span.startMs) * span.clip.speed).round();
          _syncMediaPlayState(v, targetMs, span.clip.speed, forceSeek: isNewClip);
          _setGain(mainGains[span.clip.sourcePath], _resolveMainClipAudioGain(span.clip, project, t));

          ctx.save();
          final filterStr = _cssFilter(span.clip.adjustments);
          if (filterStr != 'none') ctx.filter = filterStr;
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

    // 4b. Active T2+ Overlay Videos & Images
    final nowActiveOv = <String>{};
    for (final item in visualOverlays) {
      if (t < item.startTimeMs || t > item.endTimeMs) continue;
      nowActiveOv.add(item.id);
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
      final ovFilter = _cssFilter(item.adjustments);
      if (ovFilter != 'none') ctx.filter = ovFilter;

      if (item.type == OverlayTrackType.video) {
        final ov = ovVideos[item.id];
        if (ov != null) {
          final isEntering = !activeOvIds.contains(item.id);
          final srcMs = item.sourceStartMs + ((t - item.startTimeMs) * item.speed).round();
          _syncMediaPlayState(ov, srcMs, item.speed, forceSeek: isEntering);
          _setGain(ovGains[item.id], _resolveOverlayAudioGain(item, project, t));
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

    for (final oldId in activeOvIds) {
      if (!nowActiveOv.contains(oldId)) {
        ovVideos[oldId]?.pause();
        _setGain(ovGains[oldId], 0.0);
      }
    }
    activeOvIds
      ..clear()
      ..addAll(nowActiveOv);

    // 4c. Standalone imported Audio / BGM tracks
    final nowActiveBg = <String>{};
    for (final item in standaloneAudios) {
      if (t < item.startTimeMs || t > item.endTimeMs) continue;
      final a = bgAudios[item.id];
      if (a == null) continue;
      nowActiveBg.add(item.id);
      final isEntering = !activeBgIds.contains(item.id);
      final srcMs = item.sourceStartMs + ((t - item.startTimeMs) * item.speed).round();
      _syncMediaPlayState(a, srcMs, item.speed, forceSeek: isEntering);
      _setGain(bgGains[item.id], item.isMuted ? 0.0 : item.volume.clamp(0.0, 1.0));
    }
    for (final oldId in activeBgIds) {
      if (!nowActiveBg.contains(oldId)) {
        bgAudios[oldId]?.pause();
        _setGain(bgGains[oldId], 0.0);
      }
    }
    activeBgIds
      ..clear()
      ..addAll(nowActiveBg);

    // 4d. Active Text Overlays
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
    await Future<void>.delayed(Duration(milliseconds: frameIntervalMs));
  }

  for (final v in mainVideos.values) {
    v.pause();
  }
  for (final v in ovVideos.values) {
    v.pause();
  }
  for (final a in bgAudios.values) {
    a.pause();
  }
  recorder.stop();
  await stopCompleter.future.timeout(const Duration(seconds: 4), onTimeout: () {});
  if (audioCtx != null) {
    try {
      await audioCtx.close().toDart;
    } catch (_) {}
  }
  onProgress(1.0);

  final blob = html.Blob(chunks, mimeType);
  final downloadUrl = html.Url.createObjectUrlFromBlob(blob);
  final rawName = (customFileName ?? '').trim().replaceAll(RegExp(r'[^A-Za-z0-9_\- ]'), '_');
  final seq = (DateTime.now().millisecondsSinceEpoch % 10000000).toString().padLeft(7, '0');
  final baseName = rawName.isNotEmpty ? rawName : 'VDP_$seq';
  final fileName = '$baseName.$ext';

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
