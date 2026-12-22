import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config/app_meta.dart';
import '../models/device_capabilities.dart';
import '../models/export_preset.dart';
import '../models/timeline_models.dart';
import 'platform_video_helper.dart';
import 'video_frame_extractor.dart';

class ExportProgressEvent {
  const ExportProgressEvent({
    required this.progress,
    required this.status,
    this.outputPath,
    this.errorMessage,
  });

  final double progress; // 0.0 to 1.0
  final String status; // 'running', 'completed', 'cancelled', 'error'
  final String? outputPath;
  final String? errorMessage;

  factory ExportProgressEvent.fromMap(Map<dynamic, dynamic> map) {
    return ExportProgressEvent(
      progress: ((map['progress'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
      status: (map['status'] as String?) ?? 'running',
      outputPath: map['outputPath'] as String?,
      errorMessage: map['errorMessage'] as String?,
    );
  }
}

class VideoEngineChannel {
  static const MethodChannel _method =
      MethodChannel(AppMeta.methodChannelName);
  static Future<void> setKeepAwake(bool enabled) async {
    if (kIsWeb || !PlatformVideoHelper.isMobile) return;
    try {
      await _method.invokeMethod<void>('setKeepAwake', {'enabled': enabled});
    } catch (_) {}
  }

  static const EventChannel _progress =
      EventChannel(AppMeta.exportProgressChannelName);

  /// Queries hardware encoder capabilities from Android/iOS native engines.
  Future<DeviceCapabilities> getDeviceCapabilities() async {
    if (kIsWeb || !PlatformVideoHelper.isMobile) {
      return DeviceCapabilities.fallback(
        label: '${PlatformVideoHelper.platformLabel} (Preview Mode)',
      );
    }
    try {
      final result = await _method
          .invokeMethod<Map<dynamic, dynamic>>('getDeviceCapabilities');
      if (result != null) {
        return DeviceCapabilities.fromMap(result);
      }
    } on MissingPluginException {
      return DeviceCapabilities.fallback(
        label: '${PlatformVideoHelper.platformLabel} (Preview Mode)',
      );
    } on PlatformException {
      return DeviceCapabilities.fallback(
        label: '${PlatformVideoHelper.platformLabel} (Preview Mode)',
      );
    }
    return DeviceCapabilities.fallback(
      label: '${PlatformVideoHelper.platformLabel} (Preview Mode)',
    );
  }

  /// Reads video metadata using native MediaMetadataRetriever / AVAsset.
  /// Note: On Web/Desktop, EditorScreen also syncs the exact duration from
  /// VideoPlayerController.value.duration right after initialize().
  Future<MediaMetadata> getMediaMetadata(String path) async {
    if (!kIsWeb && PlatformVideoHelper.isMobile) {
      try {
        final result = await _method.invokeMethod<Map<dynamic, dynamic>>(
          'getMediaMetadata',
          {'path': path},
        );
        if (result != null) {
          return MediaMetadata.fromMap(path, result);
        }
      } on MissingPluginException {
        // Fall through to metadata defaults until VideoPlayerController loads.
      } on PlatformException {
        // Fall through to metadata defaults until VideoPlayerController loads.
      }
    }
    return MediaMetadata(
      path: path,
      width: 1080,
      height: 1920,
      durationMs: 0, // Synced immediately from actual video player duration.
    );
  }

  /// Generates real JPEG thumbnail bytes on Android, iOS, AND Web browsers.
  Future<List<Uint8List>> generateThumbnails({
    required String path,
    int count = 16,
    int width = 160,
    int height = 90,
  }) async {
    if (kIsWeb) {
      return extractWebVideoFrames(
        path: path,
        count: count,
        width: width,
        height: height,
      );
    }
    if (!PlatformVideoHelper.isMobile) {
      return const [];
    }
    try {
      final result = await _method.invokeMethod<List<dynamic>>(
        'generateThumbnails',
        {
          'path': path,
          'count': count,
          'width': width,
          'height': height,
        },
      );
      if (result != null) {
        return result.whereType<Uint8List>().toList();
      }
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
    return const [];
  }

  /// Extracts normalized audio waveform peak buckets (0.04 .. 1.0).
  /// Uses 120 dense bars for CapCut-style transient clarity.
  Future<List<double>> extractAudioWaveform({
    required String path,
    int sampleCount = 120,
  }) async {
    if (!kIsWeb && PlatformVideoHelper.isMobile) {
      try {
        final result = await _method.invokeMethod<List<dynamic>>(
          'extractAudioWaveform',
          {
            'path': path,
            'sampleCount': sampleCount,
          },
        );
        if (result != null && result.isNotEmpty) {
          return result
              .whereType<num>()
              .map((n) => n.toDouble().clamp(0.04, 1.0))
              .toList();
        }
      } on MissingPluginException {
        // Fall through to deterministic preview waveform.
      } on PlatformException {
        // Fall through to deterministic preview waveform.
      }
    }
    return buildFallbackWaveform(path, sampleCount: sampleCount);
  }

  /// Generates a realistic deterministic waveform preview envelope with clear
  /// loud peaks and silent dips when native PCM extraction is unavailable.
  static List<double> buildFallbackWaveform(
    String seedText, {
    int sampleCount = 120,
  }) {
    final seed =
        seedText.codeUnits.fold<int>(17, (a, b) => (a * 31 + b) & 0xFFFF);
    final rng = math.Random(seed);
    return List<double>.generate(sampleCount, (i) {
      final t = i / math.max(1, sampleCount - 1);
      final phrase = 0.25 + 0.70 * (0.5 + 0.5 * math.sin(t * math.pi * 10.0));
      final pauseDip = (i % 19 == 0 || i % 19 == 1) ? 0.22 : 1.0;
      final detail = 0.20 + rng.nextDouble() * 0.80;
      return (phrase * pauseDip * detail).clamp(0.05, 0.98);
    });
  }

  Stream<ExportProgressEvent> get exportProgressStream {
    if (kIsWeb || !PlatformVideoHelper.isMobile) {
      return const Stream.empty();
    }
    return _progress.receiveBroadcastStream().map((event) {
      if (event is Map) {
        return ExportProgressEvent.fromMap(event);
      }
      return const ExportProgressEvent(progress: 0, status: 'running');
    });
  }

  Future<String> exportVideo({
    required VideoProject project,
    required ExportConfig config,
    String? customFileName,
  }) async {
    final outputPath = await PlatformVideoHelper.createExportOutputPath(
      config.preset.id,
      customFileName: customFileName,
    );

    if (kIsWeb || !PlatformVideoHelper.isMobile) {
      return outputPath;
    }

    final payload = {
      'project': project.toJson(),
      'exportConfig': config.toMap(),
      'outputPath': outputPath,
    };

    try {
      final result = await _method.invokeMethod<String>('exportVideo', payload);
      return result ?? outputPath;
    } on MissingPluginException {
      return outputPath;
    }
  }

  Future<void> cancelExport() async {
    if (kIsWeb || !PlatformVideoHelper.isMobile) {
      return;
    }
    try {
      await _method.invokeMethod<void>('cancelExport');
    } on MissingPluginException {
      // No-op in preview mode.
    }
  }
}
