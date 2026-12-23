enum VideoCodec {
  h264('H.264 (AVC)', 'video/avc', 'Most compatible'),
  h265('H.265 (HEVC)', 'video/hevc', 'Smaller file size for 2K/4K');

  const VideoCodec(this.label, this.mimeType, this.subtitle);
  final String label;
  final String mimeType;
  final String subtitle;
}

enum ExportQualityProfile {
  compact('Smallest', 'Max compression (~52% smaller)', 0.48, 96000),
  balanced('Balanced', 'Best size/quality (~35% smaller)', 0.65, 128000),
  high('High', 'Maximum master detail', 1.0, 192000);

  const ExportQualityProfile(
    this.label,
    this.subtitle,
    this.videoBitrateMultiplier,
    this.targetAudioBitrateBps,
  );

  final String label;
  final String subtitle;
  final double videoBitrateMultiplier;
  final int targetAudioBitrateBps;
}

class ExportPreset {
  const ExportPreset({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.width,
    required this.height,
    required this.videoBitrateBps30fps,
    required this.audioBitrateBps,
    required this.description,
  });

  final String id;
  final String label;
  final String shortLabel;
  final int width;
  final int height;
  final int videoBitrateBps30fps;
  final int audioBitrateBps;
  final String description;

  /// Returns adjusted video bitrate based on FPS, codec efficiency & quality profile.
  int effectiveVideoBitrateBps({
    required int fps,
    required VideoCodec codec,
    ExportQualityProfile quality = ExportQualityProfile.balanced,
    bool optimizeFileSize = true,
  }) {
    final double fpsMultiplier = fps >= 60 ? 1.5 : (fps <= 24 ? 0.85 : 1.0);
    final double codecMultiplier = codec == VideoCodec.h265 ? 0.65 : 1.0;
    final double qMult =
        optimizeFileSize ? quality.videoBitrateMultiplier : 1.0;
    final int minFloor = height <= 240 ? 180000 : (height <= 480 ? 450000 : 850000);
    final int raw =
        (videoBitrateBps30fps * fpsMultiplier * codecMultiplier * qMult).round();
    return raw < minFloor ? minFloor : raw;
  }

  /// Returns optimized audio bitrate without noticeable speech/music degradation.
  int effectiveAudioBitrateBps({
    ExportQualityProfile quality = ExportQualityProfile.balanced,
    bool optimizeFileSize = true,
  }) {
    if (!optimizeFileSize) return audioBitrateBps;
    return audioBitrateBps < quality.targetAudioBitrateBps
        ? audioBitrateBps
        : quality.targetAudioBitrateBps;
  }

  /// Estimates output file size in megabytes for a given duration.
  double estimateFileSizeMb({
    required Duration duration,
    required int fps,
    required VideoCodec codec,
    ExportQualityProfile quality = ExportQualityProfile.balanced,
    bool optimizeFileSize = true,
  }) {
    final double seconds = duration.inMilliseconds / 1000.0;
    if (seconds <= 0) return 0;
    final int totalBps = effectiveVideoBitrateBps(
          fps: fps,
          codec: codec,
          quality: quality,
          optimizeFileSize: optimizeFileSize,
        ) +
        effectiveAudioBitrateBps(
          quality: quality,
          optimizeFileSize: optimizeFileSize,
        );
    final double bytes = (totalBps * seconds) / 8.0;
    return bytes / (1024 * 1024);
  }

  static const List<ExportPreset> all = [
    ExportPreset(
      id: '144p',
      label: '144p',
      shortLabel: '144p',
      width: 256,
      height: 144,
      videoBitrateBps30fps: 350000,
      audioBitrateBps: 48000,
      description: 'Smallest size / ultra-fast share',
    ),
    ExportPreset(
      id: '240p',
      label: '240p',
      shortLabel: '240p',
      width: 426,
      height: 240,
      videoBitrateBps30fps: 700000,
      audioBitrateBps: 64000,
      description: 'Ultra light / low bandwidth',
    ),
    ExportPreset(
      id: '360p',
      label: '360p',
      shortLabel: '360p',
      width: 640,
      height: 360,
      videoBitrateBps30fps: 1200000,
      audioBitrateBps: 96000,
      description: 'Fast messaging preview',
    ),
    ExportPreset(
      id: '480p',
      label: '480p (SD)',
      shortLabel: '480p',
      width: 854,
      height: 480,
      videoBitrateBps30fps: 2500000,
      audioBitrateBps: 128000,
      description: 'Standard definition',
    ),
    ExportPreset(
      id: '720p',
      label: '720p (HD)',
      shortLabel: '720p',
      width: 1280,
      height: 720,
      videoBitrateBps30fps: 6000000,
      audioBitrateBps: 128000,
      description: 'Fast social media upload',
    ),
    ExportPreset(
      id: '1080p',
      label: '1080p (Full HD)',
      shortLabel: '1080p',
      width: 1920,
      height: 1080,
      videoBitrateBps30fps: 12000000,
      audioBitrateBps: 192000,
      description: 'Recommended for Reels & YouTube',
    ),
    ExportPreset(
      id: '1440p',
      label: '2K (1440p)',
      shortLabel: '2K',
      width: 2560,
      height: 1440,
      videoBitrateBps30fps: 24000000,
      audioBitrateBps: 192000,
      description: 'Crisp tablet & YouTube quality',
    ),
    ExportPreset(
      id: '2160p',
      label: '4K (UHD)',
      shortLabel: '4K',
      width: 3840,
      height: 2160,
      videoBitrateBps30fps: 45000000,
      audioBitrateBps: 256000,
      description: 'Maximum cinematic detail',
    ),
  ];

  static ExportPreset get defaultPreset =>
      all.firstWhere((p) => p.id == '1080p');
}

class ExportConfig {
  const ExportConfig({
    required this.preset,
    this.fps = 30,
    this.codec = VideoCodec.h264,
    this.quality = ExportQualityProfile.balanced,
    this.optimizeFileSize = true,
  });

  final ExportPreset preset;
  final int fps;
  final VideoCodec codec;
  final ExportQualityProfile quality;
  final bool optimizeFileSize;

  int get effectiveVideoBitrateBps => preset.effectiveVideoBitrateBps(
        fps: fps,
        codec: codec,
        quality: quality,
        optimizeFileSize: optimizeFileSize,
      );

  int get effectiveAudioBitrateBps => preset.effectiveAudioBitrateBps(
        quality: quality,
        optimizeFileSize: optimizeFileSize,
      );

  Map<String, dynamic> toMap() {
    return {
      'presetId': preset.id,
      'width': preset.width,
      'height': preset.height,
      'fps': fps,
      'codec': codec.mimeType,
      'quality': quality.name,
      'optimizeFileSize': optimizeFileSize,
      'videoBitrateBps': effectiveVideoBitrateBps,
      'audioBitrateBps': effectiveAudioBitrateBps,
    };
  }
}
