import 'package:cutcraft_video_editor/models/export_preset.dart';
import 'package:cutcraft_video_editor/models/timeline_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ExportPreset 144p-4K calculations', () {
    test('contains all presets from 144p to 4K', () {
      final ids = ExportPreset.all.map((p) => p.id).toList();
      expect(ids, ['144p', '240p', '360p', '480p', '720p', '1080p', '1440p', '2160p']);
    });

    test('HEVC reduces estimated bitrate compared to H.264', () {
      final preset4k = ExportPreset.all.firstWhere((p) => p.id == '2160p');
      final h264Size = preset4k.estimateFileSizeMb(
        duration: const Duration(seconds: 60),
        fps: 30,
        codec: VideoCodec.h264,
      );
      final h265Size = preset4k.estimateFileSizeMb(
        duration: const Duration(seconds: 60),
        fps: 30,
        codec: VideoCodec.h265,
      );
      expect(h265Size, lessThan(h264Size));
    });

    test('60 FPS increases estimated bitrate compared to 30 FPS', () {
      final preset1080 = ExportPreset.defaultPreset;
      final fps30 = preset1080.effectiveVideoBitrateBps(
        fps: 30,
        codec: VideoCodec.h264,
      );
      final fps60 = preset1080.effectiveVideoBitrateBps(
        fps: 60,
        codec: VideoCodec.h264,
      );
      expect(fps60, greaterThan(fps30));
    });
  });

  group('Timeline serialization & duration', () {
    test('round-trips VideoProject JSON cleanly', () {
      const project = VideoProject(
        id: 'p1',
        name: 'Test Edit',
        clips: [
          VideoClip(
            id: 'c1',
            sourcePath: '/tmp/sample.mp4',
            sourceDurationMs: 20000,
            trimStartMs: 2000,
            trimEndMs: 12000,
            speed: 2.0,
          ),
        ],
        overlays: [
          TextOverlay(
            id: 't1',
            text: 'Hello',
            startTimeMs: 0,
            endTimeMs: 3000,
          ),
        ],
        adjustments: ColorAdjustments(filterPreset: 'cinema', contrast: 1.2),
        aspectRatio: CanvasAspectRatio.ratio9x16,
        updatedAtIso: '2026-12-21T00:00:00.000Z',
      );

      final restored = VideoProject.fromJson(project.toJson());
      expect(restored.name, 'Test Edit');
      expect(restored.totalDurationMs, 5000);
      expect(restored.overlays.first.text, 'Hello');
      expect(restored.aspectRatio, CanvasAspectRatio.ratio9x16);
    });
  });
}
