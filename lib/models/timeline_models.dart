import 'package:flutter/material.dart';

enum CanvasAspectRatio {
  original('Original', null),
  ratio9x16('9:16', 9 / 16),
  ratio16x9('16:9', 16 / 9),
  ratio1x1('1:1', 1.0),
  ratio4x5('4:5', 4 / 5);

  const CanvasAspectRatio(this.label, this.value);
  final String label;
  final double? value;
}

enum AudioEffectType {
  none('Original'),
  studio('Studio Voice'),
  voiceBoost('Voice Boost'),
  deepBass('Deep Bass'),
  echo('Echo'),
  radio('Radio'),
  chipmunk('Chipmunk'),
  male('Male Pitch'),
  female('Female Pitch'),
  baby('Baby Voice'),
  helium('Helium'),
  robot('Robot'),
  alien('Alien'),
  monster('Monster'),
  cave('Cave');

  const AudioEffectType(this.label);
  final String label;
}

enum TransitionType {
  none('None'),
  fade('Cross Fade'),
  slideLeft('Slide Left'),
  slideRight('Slide Right'),
  zoomIn('Zoom In'),
  flashWhite('Flash White'),
  wipe('Wipe');

  const TransitionType(this.label);
  final String label;
}

enum ColorGradientPreset {
  none('None', []),
  sunset('Sunset', [Color(0xFFFF6B35), Color(0xFFFF2E63)]),
  ocean('Ocean', [Color(0xFF00B4DB), Color(0xFF0052D4)]),
  neon('Neon', [Color(0xFF8E2DE2), Color(0xFFFF4D6D)]),
  golden('Golden', [Color(0xFFF59E0B), Color(0xFF7C2D12)]),
  forest('Forest', [Color(0xFF10B981), Color(0xFF0F766E)]),
  noir('Noir', [Color(0xFF000000), Color(0xFF334155)]);

  const ColorGradientPreset(this.label, this.colors);
  final String label;
  final List<Color> colors;
}

class MediaMetadata {
  const MediaMetadata({
    required this.path,
    required this.width,
    required this.height,
    required this.durationMs,
    this.rotation = 0,
    this.bitrateBps = 0,
  });

  final String path;
  final int width;
  final int height;
  final int durationMs;
  final int rotation;
  final int bitrateBps;

  Duration get duration => Duration(milliseconds: durationMs);

  factory MediaMetadata.fromMap(String path, Map<dynamic, dynamic> map) {
    return MediaMetadata(
      path: path,
      width: (map['width'] as num?)?.toInt() ?? 1080,
      height: (map['height'] as num?)?.toInt() ?? 1920,
      durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
      rotation: (map['rotation'] as num?)?.toInt() ?? 0,
      bitrateBps: (map['bitrateBps'] as num?)?.toInt() ?? 0,
    );
  }
}

class ColorAdjustments {
  const ColorAdjustments({
    this.brightness = 0.0,
    this.contrast = 1.0,
    this.saturation = 1.0,
    this.filterPreset = 'none',
    this.gradientPreset = ColorGradientPreset.none,
    this.gradientOpacity = 0.28,
  });

  final double brightness; // -0.5 to 0.5
  final double contrast; // 0.5 to 1.5
  final double saturation; // 0.0 to 2.0
  final String filterPreset;
  final ColorGradientPreset gradientPreset;
  final double gradientOpacity; // 0.0 to 0.65

  ColorAdjustments copyWith({
    double? brightness,
    double? contrast,
    double? saturation,
    String? filterPreset,
    ColorGradientPreset? gradientPreset,
    double? gradientOpacity,
  }) {
    return ColorAdjustments(
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      filterPreset: filterPreset ?? this.filterPreset,
      gradientPreset: gradientPreset ?? this.gradientPreset,
      gradientOpacity: gradientOpacity ?? this.gradientOpacity,
    );
  }

  /// Generates a 4x5 Flutter ColorFilter matrix for real-time UI preview.
  List<double> toColorMatrix() {
    final double b = brightness * 255.0;
    final double c = contrast;
    final double s = saturation;
    final double t = 128.0 * (1.0 - c);

    const double lumR = 0.2126;
    const double lumG = 0.7152;
    const double lumB = 0.0722;

    final double sr = (1 - s) * lumR;
    final double sg = (1 - s) * lumG;
    final double sb = (1 - s) * lumB;

    return [
      c * (sr + s), c * sg, c * sb, 0, b + t,
      c * sr, c * (sg + s), c * sb, 0, b + t,
      c * sr, c * sg, c * (sb + s), 0, b + t,
      0, 0, 0, 1, 0,
    ];
  }

  Map<String, dynamic> toJson() => {
        'brightness': brightness,
        'contrast': contrast,
        'saturation': saturation,
        'filterPreset': filterPreset,
        'gradientPreset': gradientPreset.name,
        'gradientOpacity': gradientOpacity,
      };

  factory ColorAdjustments.fromJson(Map<String, dynamic> json) {
    final gName = json['gradientPreset'] as String? ?? 'none';
    final gPreset = ColorGradientPreset.values.firstWhere(
      (g) => g.name == gName,
      orElse: () => ColorGradientPreset.none,
    );
    return ColorAdjustments(
      brightness: (json['brightness'] as num?)?.toDouble() ?? 0.0,
      contrast: (json['contrast'] as num?)?.toDouble() ?? 1.0,
      saturation: (json['saturation'] as num?)?.toDouble() ?? 1.0,
      filterPreset: (json['filterPreset'] as String?) ?? 'none',
      gradientPreset: gPreset,
      gradientOpacity: (json['gradientOpacity'] as num?)?.toDouble() ?? 0.28,
    );
  }
}

class AudioDspConfig {
  const AudioDspConfig({
    this.eqPreset = 'flat',
    this.eq60Hz = 0.0,
    this.eq230Hz = 0.0,
    this.eq910Hz = 0.0,
    this.eq3600Hz = 0.0,
    this.eq14000Hz = 0.0,
    this.reverbMix = 0.0,
    this.reverbRoomSize = 0.5,
    this.reverbDamping = 0.4,
    this.echoMix = 0.0,
    this.echoDelayMs = 280,
    this.echoFeedback = 0.3,
    this.compressorThresholdDb = -18.0,
    this.compressorRatio = 1.0,
    this.noiseGateDb = -60.0,
    this.pitchSemitones = 0.0,
    this.modulationMix = 0.0,
  });

  final String eqPreset;
  final double eq60Hz; // -12 to +12 dB
  final double eq230Hz;
  final double eq910Hz;
  final double eq3600Hz;
  final double eq14000Hz;
  final double reverbMix; // 0.0 to 1.0
  final double reverbRoomSize; // 0.0 to 1.0
  final double reverbDamping; // 0.0 to 1.0
  final double echoMix; // 0.0 to 1.0
  final int echoDelayMs; // 50 to 1000 ms
  final double echoFeedback; // 0.0 to 0.8
  final double compressorThresholdDb; // -40 to 0 dB
  final double compressorRatio; // 1.0 to 10.0
  final double noiseGateDb; // -60 to 0 dB
  final double pitchSemitones; // -12.0 to +12.0 (Clownfish-style pitch shift)
  final double modulationMix; // 0.0 to 1.0 (robot / alien ring-mod)

  bool get hasEq =>
      eq60Hz.abs() > 0.2 ||
      eq230Hz.abs() > 0.2 ||
      eq910Hz.abs() > 0.2 ||
      eq3600Hz.abs() > 0.2 ||
      eq14000Hz.abs() > 0.2;

  bool get hasReverb => reverbMix > 0.01;
  bool get hasEcho => echoMix > 0.01;
  bool get hasCompressor => compressorRatio > 1.05;
  bool get hasNoiseGate => noiseGateDb > -59.0;
  bool get hasPitchShift => pitchSemitones.abs() > 0.1;
  bool get hasModulation => modulationMix > 0.01;
  bool get hasAnyDsp =>
      hasEq ||
      hasReverb ||
      hasEcho ||
      hasCompressor ||
      hasNoiseGate ||
      hasPitchShift ||
      hasModulation;

  List<String> activeLabels() {
    final labels = <String>[];
    if (hasPitchShift) {
      final sign = pitchSemitones > 0 ? '+' : '';
      labels.add('Pitch $sign${pitchSemitones.toStringAsFixed(1)}st');
    }
    if (hasModulation) labels.add('Mod ${(modulationMix * 100).round()}%');
    if (hasEq) labels.add('EQ: ${eqPreset.toUpperCase()}');
    if (hasReverb) labels.add('Reverb ${(reverbMix * 100).round()}%');
    if (hasEcho) labels.add('Echo ${echoDelayMs}ms');
    if (hasCompressor) labels.add('Comp ${compressorRatio.toStringAsFixed(1)}:1');
    if (hasNoiseGate) labels.add('Gate ${noiseGateDb.round()}dB');
    return labels;
  }

  AudioDspConfig copyWith({
    String? eqPreset,
    double? eq60Hz,
    double? eq230Hz,
    double? eq910Hz,
    double? eq3600Hz,
    double? eq14000Hz,
    double? reverbMix,
    double? reverbRoomSize,
    double? reverbDamping,
    double? echoMix,
    int? echoDelayMs,
    double? echoFeedback,
    double? compressorThresholdDb,
    double? compressorRatio,
    double? noiseGateDb,
    double? pitchSemitones,
    double? modulationMix,
  }) {
    return AudioDspConfig(
      eqPreset: eqPreset ?? this.eqPreset,
      eq60Hz: eq60Hz ?? this.eq60Hz,
      eq230Hz: eq230Hz ?? this.eq230Hz,
      eq910Hz: eq910Hz ?? this.eq910Hz,
      eq3600Hz: eq3600Hz ?? this.eq3600Hz,
      eq14000Hz: eq14000Hz ?? this.eq14000Hz,
      reverbMix: reverbMix ?? this.reverbMix,
      reverbRoomSize: reverbRoomSize ?? this.reverbRoomSize,
      reverbDamping: reverbDamping ?? this.reverbDamping,
      echoMix: echoMix ?? this.echoMix,
      echoDelayMs: echoDelayMs ?? this.echoDelayMs,
      echoFeedback: echoFeedback ?? this.echoFeedback,
      compressorThresholdDb:
          compressorThresholdDb ?? this.compressorThresholdDb,
      compressorRatio: compressorRatio ?? this.compressorRatio,
      noiseGateDb: noiseGateDb ?? this.noiseGateDb,
      pitchSemitones: pitchSemitones ?? this.pitchSemitones,
      modulationMix: modulationMix ?? this.modulationMix,
    );
  }

  Map<String, dynamic> toJson() => {
        'eqPreset': eqPreset,
        'eq60Hz': eq60Hz,
        'eq230Hz': eq230Hz,
        'eq910Hz': eq910Hz,
        'eq3600Hz': eq3600Hz,
        'eq14000Hz': eq14000Hz,
        'reverbMix': reverbMix,
        'reverbRoomSize': reverbRoomSize,
        'reverbDamping': reverbDamping,
        'echoMix': echoMix,
        'echoDelayMs': echoDelayMs,
        'echoFeedback': echoFeedback,
        'compressorThresholdDb': compressorThresholdDb,
        'compressorRatio': compressorRatio,
        'noiseGateDb': noiseGateDb,
        'pitchSemitones': pitchSemitones,
        'modulationMix': modulationMix,
      };

  factory AudioDspConfig.fromJson(Map<String, dynamic> json) => AudioDspConfig(
        eqPreset: json['eqPreset'] as String? ?? 'flat',
        eq60Hz: (json['eq60Hz'] as num?)?.toDouble() ?? 0.0,
        eq230Hz: (json['eq230Hz'] as num?)?.toDouble() ?? 0.0,
        eq910Hz: (json['eq910Hz'] as num?)?.toDouble() ?? 0.0,
        eq3600Hz: (json['eq3600Hz'] as num?)?.toDouble() ?? 0.0,
        eq14000Hz: (json['eq14000Hz'] as num?)?.toDouble() ?? 0.0,
        reverbMix: (json['reverbMix'] as num?)?.toDouble() ?? 0.0,
        reverbRoomSize: (json['reverbRoomSize'] as num?)?.toDouble() ?? 0.5,
        reverbDamping: (json['reverbDamping'] as num?)?.toDouble() ?? 0.4,
        echoMix: (json['echoMix'] as num?)?.toDouble() ?? 0.0,
        echoDelayMs: (json['echoDelayMs'] as num?)?.toInt() ?? 280,
        echoFeedback: (json['echoFeedback'] as num?)?.toDouble() ?? 0.3,
        compressorThresholdDb:
            (json['compressorThresholdDb'] as num?)?.toDouble() ?? -18.0,
        compressorRatio: (json['compressorRatio'] as num?)?.toDouble() ?? 1.0,
        noiseGateDb: (json['noiseGateDb'] as num?)?.toDouble() ?? -60.0,
        pitchSemitones: (json['pitchSemitones'] as num?)?.toDouble() ?? 0.0,
        modulationMix: (json['modulationMix'] as num?)?.toDouble() ?? 0.0,
      );
}

enum OverlayTrackType {
  video('Video Track'),
  audio('Audio Track'),
  image('Image Track');

  const OverlayTrackType(this.label);
  final String label;
}

class ChromaKeyConfig {
  const ChromaKeyConfig({
    this.enabled = false,
    this.keyColorValue = 0xFF00FF00, // Default Green Screen
    this.tolerance = 0.35,
    this.feather = 0.15,
    this.spillReduction = 0.25,
  });

  final bool enabled;
  final int keyColorValue;
  final double tolerance; // 0.0 to 1.0
  final double feather; // 0.0 to 1.0
  final double spillReduction; // 0.0 to 1.0

  Color get keyColor => Color(keyColorValue);

  ChromaKeyConfig copyWith({
    bool? enabled,
    int? keyColorValue,
    double? tolerance,
    double? feather,
    double? spillReduction,
  }) {
    return ChromaKeyConfig(
      enabled: enabled ?? this.enabled,
      keyColorValue: keyColorValue ?? this.keyColorValue,
      tolerance: tolerance ?? this.tolerance,
      feather: feather ?? this.feather,
      spillReduction: spillReduction ?? this.spillReduction,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'keyColorValue': keyColorValue,
        'tolerance': tolerance,
        'feather': feather,
        'spillReduction': spillReduction,
      };

  factory ChromaKeyConfig.fromJson(Map<String, dynamic> json) =>
      ChromaKeyConfig(
        enabled: (json['enabled'] as bool?) ?? false,
        keyColorValue: (json['keyColorValue'] as num?)?.toInt() ?? 0xFF00FF00,
        tolerance: (json['tolerance'] as num?)?.toDouble() ?? 0.35,
        feather: (json['feather'] as num?)?.toDouble() ?? 0.15,
        spillReduction: (json['spillReduction'] as num?)?.toDouble() ?? 0.25,
      );
}

class KeyframePoint {
  const KeyframePoint({
    required this.timeMs,
    required this.xRatio,
    required this.yRatio,
    required this.scale,
    required this.opacity,
  });

  final int timeMs;
  final double xRatio;
  final double yRatio;
  final double scale;
  final double opacity;

  Map<String, dynamic> toJson() => {
        'timeMs': timeMs,
        'xRatio': xRatio,
        'yRatio': yRatio,
        'scale': scale,
        'opacity': opacity,
      };

  factory KeyframePoint.fromJson(Map<String, dynamic> json) => KeyframePoint(
        timeMs: (json['timeMs'] as num).toInt(),
        xRatio: (json['xRatio'] as num?)?.toDouble() ?? 0.5,
        yRatio: (json['yRatio'] as num?)?.toDouble() ?? 0.5,
        scale: (json['scale'] as num?)?.toDouble() ?? 0.42,
        opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      );
}

class MediaLibraryItem {
  const MediaLibraryItem({
    required this.id,
    required this.name,
    required this.type,
    required this.sourcePath,
    this.durationMs = 5000,
  });

  final String id;
  final String name;
  final OverlayTrackType type;
  final String sourcePath;
  final int durationMs;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'sourcePath': sourcePath,
        'durationMs': durationMs,
      };

  factory MediaLibraryItem.fromJson(Map<String, dynamic> json) {
    final tName = json['type'] as String? ?? 'video';
    return MediaLibraryItem(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Media',
      type: OverlayTrackType.values.firstWhere(
        (e) => e.name == tName,
        orElse: () => OverlayTrackType.video,
      ),
      sourcePath: json['sourcePath'] as String? ?? '',
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 5000,
    );
  }
}

class OverlayTrackItem {
  const OverlayTrackItem({
    required this.id,
    required this.type,
    required this.label,
    required this.startTimeMs,
    required this.endTimeMs,
    this.sourcePath = '',
    this.volume = 1.0,
    this.opacity = 1.0,
    this.scale = 1.0,
    this.xRatio = 0.5,
    this.yRatio = 0.5,
    this.isMuted = false,
    this.trackIndex = 0,
    this.chromaKey = const ChromaKeyConfig(),
    this.keyframes = const [],
    this.detachedFromClipId,
    this.isAudioDetached = false,
    this.sourceStartMs = 0,
    this.adjustments = const ColorAdjustments(),
    this.transitionIn = TransitionType.none,
    this.transitionDurationMs = 500,
    this.audioEffect = AudioEffectType.none,
    this.audioDsp = const AudioDspConfig(),
    this.denoiseStrength = 0.0,
    this.speed = 1.0,
  });

  final String id;
  final OverlayTrackType type;
  final String label;
  final String sourcePath;
  final int startTimeMs;
  final int endTimeMs;
  final int sourceStartMs;
  final ColorAdjustments adjustments;
  final TransitionType transitionIn;
  final int transitionDurationMs;
  final AudioEffectType audioEffect;
  final AudioDspConfig audioDsp;
  final double denoiseStrength;
  final double speed;
  final double volume; // 0.0 to 2.0
  final double opacity; // 0.0 to 1.0
  final double scale; // 0.2 to 2.0 (for PiP video overlays)
  final double xRatio; // 0.0 to 1.0
  final double yRatio; // 0.0 to 1.0
  final bool isMuted;
  final int trackIndex;
  final ChromaKeyConfig chromaKey;
  final List<KeyframePoint> keyframes;
  final String? detachedFromClipId;
  final bool isAudioDetached;

  /// Smoothly interpolates position, scale & opacity across keyframes.
  ({double x, double y, double scale, double opacity}) sampleAt(int timelineMs) {
    if (keyframes.isEmpty) {
      return (x: xRatio, y: yRatio, scale: scale, opacity: opacity);
    }
    final sorted = List<KeyframePoint>.from(keyframes)
      ..sort((a, b) => a.timeMs.compareTo(b.timeMs));
    if (timelineMs <= sorted.first.timeMs) {
      final k = sorted.first;
      return (x: k.xRatio, y: k.yRatio, scale: k.scale, opacity: k.opacity);
    }
    if (timelineMs >= sorted.last.timeMs) {
      final k = sorted.last;
      return (x: k.xRatio, y: k.yRatio, scale: k.scale, opacity: k.opacity);
    }
    for (int i = 0; i < sorted.length - 1; i++) {
      final a = sorted[i];
      final b = sorted[i + 1];
      if (timelineMs >= a.timeMs && timelineMs <= b.timeMs) {
        final span = (b.timeMs - a.timeMs).clamp(1, 999999999);
        final t = ((timelineMs - a.timeMs) / span).clamp(0.0, 1.0);
        return (
          x: a.xRatio + (b.xRatio - a.xRatio) * t,
          y: a.yRatio + (b.yRatio - a.yRatio) * t,
          scale: a.scale + (b.scale - a.scale) * t,
          opacity: a.opacity + (b.opacity - a.opacity) * t,
        );
      }
    }
    return (x: xRatio, y: yRatio, scale: scale, opacity: opacity);
  }

  OverlayTrackItem copyWith({
    String? id,
    String? label,
    String? sourcePath,
    int? startTimeMs,
    int? endTimeMs,
    double? volume,
    double? opacity,
    double? scale,
    double? xRatio,
    double? yRatio,
    bool? isMuted,
    int? trackIndex,
    ChromaKeyConfig? chromaKey,
    List<KeyframePoint>? keyframes,
    String? detachedFromClipId,
    bool? isAudioDetached,
    int? sourceStartMs,
    ColorAdjustments? adjustments,
    TransitionType? transitionIn,
    int? transitionDurationMs,
    AudioEffectType? audioEffect,
    AudioDspConfig? audioDsp,
    double? denoiseStrength,
    double? speed,
  }) {
    return OverlayTrackItem(
      id: id ?? this.id,
      type: type,
      label: label ?? this.label,
      sourcePath: sourcePath ?? this.sourcePath,
      startTimeMs: startTimeMs ?? this.startTimeMs,
      endTimeMs: endTimeMs ?? this.endTimeMs,
      volume: volume ?? this.volume,
      opacity: opacity ?? this.opacity,
      scale: scale ?? this.scale,
      xRatio: xRatio ?? this.xRatio,
      yRatio: yRatio ?? this.yRatio,
      isMuted: isMuted ?? this.isMuted,
      trackIndex: trackIndex ?? this.trackIndex,
      chromaKey: chromaKey ?? this.chromaKey,
      keyframes: keyframes ?? this.keyframes,
      detachedFromClipId: detachedFromClipId ?? this.detachedFromClipId,
      isAudioDetached: isAudioDetached ?? this.isAudioDetached,
      sourceStartMs: sourceStartMs ?? this.sourceStartMs,
      adjustments: adjustments ?? this.adjustments,
      transitionIn: transitionIn ?? this.transitionIn,
      transitionDurationMs: transitionDurationMs ?? this.transitionDurationMs,
      audioEffect: audioEffect ?? this.audioEffect,
      audioDsp: audioDsp ?? this.audioDsp,
      denoiseStrength: denoiseStrength ?? this.denoiseStrength,
      speed: speed ?? this.speed,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'label': label,
        'sourcePath': sourcePath,
        'startTimeMs': startTimeMs,
        'endTimeMs': endTimeMs,
        'volume': volume,
        'opacity': opacity,
        'scale': scale,
        'xRatio': xRatio,
        'yRatio': yRatio,
        'isMuted': isMuted,
        'trackIndex': trackIndex,
        'chromaKey': chromaKey.toJson(),
        'keyframes': keyframes.map((k) => k.toJson()).toList(),
        'detachedFromClipId': detachedFromClipId,
        'isAudioDetached': isAudioDetached,
        'sourceStartMs': sourceStartMs,
        'adjustments': adjustments.toJson(),
        'transitionIn': transitionIn.name,
        'transitionDurationMs': transitionDurationMs,
        'audioEffect': audioEffect.name,
        'audioDsp': audioDsp.toJson(),
        'denoiseStrength': denoiseStrength,
        'speed': speed,
      };

  factory OverlayTrackItem.fromJson(Map<String, dynamic> json) {
    final tName = json['type'] as String? ?? 'video';
    return OverlayTrackItem(
      id: json['id'] as String,
      type: OverlayTrackType.values.firstWhere(
        (e) => e.name == tName,
        orElse: () => OverlayTrackType.video,
      ),
      label: json['label'] as String? ?? 'Overlay',
      sourcePath: json['sourcePath'] as String? ?? '',
      startTimeMs: (json['startTimeMs'] as num).toInt(),
      endTimeMs: (json['endTimeMs'] as num).toInt(),
      volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
      scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
      xRatio: (json['xRatio'] as num?)?.toDouble() ?? 0.5,
      yRatio: (json['yRatio'] as num?)?.toDouble() ?? 0.5,
      isMuted: (json['isMuted'] as bool?) ?? false,
      trackIndex: (json['trackIndex'] as num?)?.toInt() ?? 0,
      chromaKey: json['chromaKey'] is Map<String, dynamic>
          ? ChromaKeyConfig.fromJson(json['chromaKey'] as Map<String, dynamic>)
          : const ChromaKeyConfig(),
      keyframes: (json['keyframes'] as List<dynamic>? ?? [])
          .map((e) => KeyframePoint.fromJson(e as Map<String, dynamic>))
          .toList(),
      detachedFromClipId: json['detachedFromClipId'] as String?,
      isAudioDetached: (json['isAudioDetached'] as bool?) ?? false,
      sourceStartMs: (json['sourceStartMs'] as num?)?.toInt() ?? 0,
      adjustments: json['adjustments'] is Map<String, dynamic>
          ? ColorAdjustments.fromJson(json['adjustments'] as Map<String, dynamic>)
          : const ColorAdjustments(),
      transitionIn: TransitionType.values.firstWhere(
        (e) => e.name == (json['transitionIn'] as String? ?? 'none'),
        orElse: () => TransitionType.none,
      ),
      transitionDurationMs: (json['transitionDurationMs'] as num?)?.toInt() ?? 500,
      audioEffect: AudioEffectType.values.firstWhere(
        (e) => e.name == (json['audioEffect'] as String? ?? 'none'),
        orElse: () => AudioEffectType.none,
      ),
      audioDsp: json['audioDsp'] is Map<String, dynamic>
          ? AudioDspConfig.fromJson(json['audioDsp'] as Map<String, dynamic>)
          : const AudioDspConfig(),
      denoiseStrength: (json['denoiseStrength'] as num?)?.toDouble() ?? 0.0,
      speed: (json['speed'] as num?)?.toDouble() ?? 1.0,
    );
  }
}

class VideoClip {
  const VideoClip({
    required this.id,
    required this.sourcePath,
    required this.sourceDurationMs,
    required this.trimStartMs,
    required this.trimEndMs,
    this.speed = 1.0,
    this.volume = 1.0,
    this.isMuted = false,
    this.audioEffect = AudioEffectType.none,
    this.denoiseStrength = 0.0,
    this.transitionIn = TransitionType.none,
    this.transitionDurationMs = 500,
    this.adjustments = const ColorAdjustments(),
    this.audioDsp = const AudioDspConfig(),
    this.chromaKey = const ChromaKeyConfig(),
    this.isAudioDetached = false,
  });

  final String id;
  final String sourcePath;
  final int sourceDurationMs;
  final int trimStartMs;
  final int trimEndMs;
  final double speed;
  final double volume; // 0.0 to 2.0
  final bool isMuted;
  final AudioEffectType audioEffect;
  final double denoiseStrength; // 0.0 to 1.0
  final TransitionType transitionIn;
  final int transitionDurationMs; // 200 to 1500 ms
  /// Per-clip filter, gradient & color adjustments (affects ONLY this clip!).
  final ColorAdjustments adjustments;
  final AudioDspConfig audioDsp;
  final ChromaKeyConfig chromaKey;
  final bool isAudioDetached;

  int get effectiveDurationMs =>
      ((trimEndMs - trimStartMs).clamp(100, sourceDurationMs) / speed).round();

  VideoClip copyWith({
    String? id,
    String? sourcePath,
    int? sourceDurationMs,
    int? trimStartMs,
    int? trimEndMs,
    double? speed,
    double? volume,
    bool? isMuted,
    AudioEffectType? audioEffect,
    double? denoiseStrength,
    TransitionType? transitionIn,
    int? transitionDurationMs,
    ColorAdjustments? adjustments,
    AudioDspConfig? audioDsp,
    ChromaKeyConfig? chromaKey,
    bool? isAudioDetached,
  }) {
    return VideoClip(
      id: id ?? this.id,
      sourcePath: sourcePath ?? this.sourcePath,
      sourceDurationMs: sourceDurationMs ?? this.sourceDurationMs,
      trimStartMs: trimStartMs ?? this.trimStartMs,
      trimEndMs: trimEndMs ?? this.trimEndMs,
      speed: speed ?? this.speed,
      volume: volume ?? this.volume,
      isMuted: isMuted ?? this.isMuted,
      audioEffect: audioEffect ?? this.audioEffect,
      denoiseStrength: denoiseStrength ?? this.denoiseStrength,
      transitionIn: transitionIn ?? this.transitionIn,
      transitionDurationMs: transitionDurationMs ?? this.transitionDurationMs,
      adjustments: adjustments ?? this.adjustments,
      audioDsp: audioDsp ?? this.audioDsp,
      chromaKey: chromaKey ?? this.chromaKey,
      isAudioDetached: isAudioDetached ?? this.isAudioDetached,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sourcePath': sourcePath,
        'sourceDurationMs': sourceDurationMs,
        'trimStartMs': trimStartMs,
        'trimEndMs': trimEndMs,
        'speed': speed,
        'volume': volume,
        'isMuted': isMuted,
        'audioEffect': audioEffect.name,
        'denoiseStrength': denoiseStrength,
        'transitionIn': transitionIn.name,
        'transitionDurationMs': transitionDurationMs,
        'adjustments': adjustments.toJson(),
        'audioDsp': audioDsp.toJson(),
        'chromaKey': chromaKey.toJson(),
        'isAudioDetached': isAudioDetached,
      };

  factory VideoClip.fromJson(Map<String, dynamic> json) {
    final fxName = json['audioEffect'] as String? ?? 'none';
    final trName = json['transitionIn'] as String? ?? 'none';
    return VideoClip(
      id: json['id'] as String,
      sourcePath: json['sourcePath'] as String,
      sourceDurationMs: (json['sourceDurationMs'] as num).toInt(),
      trimStartMs: (json['trimStartMs'] as num).toInt(),
      trimEndMs: (json['trimEndMs'] as num).toInt(),
      speed: (json['speed'] as num?)?.toDouble() ?? 1.0,
      volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
      isMuted: (json['isMuted'] as bool?) ?? false,
      audioEffect: AudioEffectType.values.firstWhere(
        (e) => e.name == fxName,
        orElse: () => AudioEffectType.none,
      ),
      denoiseStrength: (json['denoiseStrength'] as num?)?.toDouble() ?? 0.0,
      transitionIn: TransitionType.values.firstWhere(
        (e) => e.name == trName,
        orElse: () => TransitionType.none,
      ),
      transitionDurationMs:
          (json['transitionDurationMs'] as num?)?.toInt() ?? 500,
      adjustments: json['adjustments'] is Map<String, dynamic>
          ? ColorAdjustments.fromJson(
              json['adjustments'] as Map<String, dynamic>,
            )
          : const ColorAdjustments(),
      audioDsp: json['audioDsp'] is Map<String, dynamic>
          ? AudioDspConfig.fromJson(json['audioDsp'] as Map<String, dynamic>)
          : const AudioDspConfig(),
      chromaKey: json['chromaKey'] is Map<String, dynamic>
          ? ChromaKeyConfig.fromJson(json['chromaKey'] as Map<String, dynamic>)
          : const ChromaKeyConfig(),
      isAudioDetached: (json['isAudioDetached'] as bool?) ?? false,
    );
  }
}

enum TextBgStyle {
  solid('Solid'),
  pill('Pill'),
  outline('Outline'),
  glass('Glass');

  const TextBgStyle(this.label);
  final String label;
}

enum TextCaseMode {
  none('Normal'),
  upper('UPPER'),
  lower('lower'),
  title('Title');

  const TextCaseMode(this.label);
  final String label;
}

enum TextAlignMode {
  left('Left'),
  center('Center'),
  right('Right');

  const TextAlignMode(this.label);
  final String label;
}

class TextOverlay {
  const TextOverlay({
    required this.id,
    required this.text,
    required this.startTimeMs,
    required this.endTimeMs,
    this.trackIndex = 0,
    this.xRatio = 0.5,
    this.yRatio = 0.8,
    this.fontSize = 24.0,
    this.fontFamily = '',
    this.colorValue = 0xFFFFFFFF,
    this.opacity = 1.0,
    this.rotationDeg = 0.0,
    this.lineHeight = 1.2,
    this.textAlign = TextAlignMode.center,
    this.textCase = TextCaseMode.none,
    this.showBackground = false,
    this.bgStyle = TextBgStyle.pill,
    this.bgColorValue = 0xFF000000,
    this.bgOpacity = 0.65,
    this.bgPaddingX = 14.0,
    this.bgPaddingY = 6.0,
    this.bgBorderRadius = 8.0,
    this.bgBorderWidth = 0.0,
    this.bgBorderColorValue = 0xFFFFFFFF,
    this.isBold = true,
    this.isItalic = false,
    this.isUnderline = false,
    this.isStrikethrough = false,
    this.letterSpacing = 0.0,
    this.shadowBlur = 4.0,
    this.shadowOffsetX = 0.0,
    this.shadowOffsetY = 1.0,
    this.shadowColorValue = 0xFF000000,
    this.strokeWidth = 0.0,
    this.strokeColorValue = 0xFF000000,
  });

  final String id;
  final String text;
  final int startTimeMs;
  final int endTimeMs;
  final int trackIndex;
  final double xRatio;
  final double yRatio;
  final double fontSize;
  final String fontFamily;
  final int colorValue;
  final double opacity;
  final double rotationDeg;
  final double lineHeight;
  final TextAlignMode textAlign;
  final TextCaseMode textCase;
  final bool showBackground;
  final TextBgStyle bgStyle;
  final int bgColorValue;
  final double bgOpacity;
  final double bgPaddingX;
  final double bgPaddingY;
  final double bgBorderRadius;
  final double bgBorderWidth;
  final int bgBorderColorValue;
  final bool isBold;
  final bool isItalic;
  final bool isUnderline;
  final bool isStrikethrough;
  final double letterSpacing;
  final double shadowBlur;
  final double shadowOffsetX;
  final double shadowOffsetY;
  final int shadowColorValue;
  final double strokeWidth;
  final int strokeColorValue;

  Color get color => Color(colorValue);
  Color get bgColor => Color(bgColorValue);
  Color get bgBorderColor => Color(bgBorderColorValue);
  Color get shadowColor => Color(shadowColorValue);
  Color get strokeColor => Color(strokeColorValue);

  String get formattedText {
    switch (textCase) {
      case TextCaseMode.none:
        return text;
      case TextCaseMode.upper:
        return text.toUpperCase();
      case TextCaseMode.lower:
        return text.toLowerCase();
      case TextCaseMode.title:
        return text
            .split(RegExp(r'\s+'))
            .map((w) => w.isEmpty
                ? w
                : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
            .join(' ');
    }
  }

  TextOverlay copyWith({
    String? id,
    String? text,
    int? startTimeMs,
    int? endTimeMs,
    int? trackIndex,
    double? xRatio,
    double? yRatio,
    double? fontSize,
    String? fontFamily,
    int? colorValue,
    double? opacity,
    double? rotationDeg,
    double? lineHeight,
    TextAlignMode? textAlign,
    TextCaseMode? textCase,
    bool? showBackground,
    TextBgStyle? bgStyle,
    int? bgColorValue,
    double? bgOpacity,
    double? bgPaddingX,
    double? bgPaddingY,
    double? bgBorderRadius,
    double? bgBorderWidth,
    int? bgBorderColorValue,
    bool? isBold,
    bool? isItalic,
    bool? isUnderline,
    bool? isStrikethrough,
    double? letterSpacing,
    double? shadowBlur,
    double? shadowOffsetX,
    double? shadowOffsetY,
    int? shadowColorValue,
    double? strokeWidth,
    int? strokeColorValue,
  }) {
    return TextOverlay(
      id: id ?? this.id,
      text: text ?? this.text,
      startTimeMs: startTimeMs ?? this.startTimeMs,
      endTimeMs: endTimeMs ?? this.endTimeMs,
      trackIndex: trackIndex ?? this.trackIndex,
      xRatio: xRatio ?? this.xRatio,
      yRatio: yRatio ?? this.yRatio,
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
      colorValue: colorValue ?? this.colorValue,
      opacity: opacity ?? this.opacity,
      rotationDeg: rotationDeg ?? this.rotationDeg,
      lineHeight: lineHeight ?? this.lineHeight,
      textAlign: textAlign ?? this.textAlign,
      textCase: textCase ?? this.textCase,
      showBackground: showBackground ?? this.showBackground,
      bgStyle: bgStyle ?? this.bgStyle,
      bgColorValue: bgColorValue ?? this.bgColorValue,
      bgOpacity: bgOpacity ?? this.bgOpacity,
      bgPaddingX: bgPaddingX ?? this.bgPaddingX,
      bgPaddingY: bgPaddingY ?? this.bgPaddingY,
      bgBorderRadius: bgBorderRadius ?? this.bgBorderRadius,
      bgBorderWidth: bgBorderWidth ?? this.bgBorderWidth,
      bgBorderColorValue: bgBorderColorValue ?? this.bgBorderColorValue,
      isBold: isBold ?? this.isBold,
      isItalic: isItalic ?? this.isItalic,
      isUnderline: isUnderline ?? this.isUnderline,
      isStrikethrough: isStrikethrough ?? this.isStrikethrough,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      shadowBlur: shadowBlur ?? this.shadowBlur,
      shadowOffsetX: shadowOffsetX ?? this.shadowOffsetX,
      shadowOffsetY: shadowOffsetY ?? this.shadowOffsetY,
      shadowColorValue: shadowColorValue ?? this.shadowColorValue,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      strokeColorValue: strokeColorValue ?? this.strokeColorValue,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'startTimeMs': startTimeMs,
        'endTimeMs': endTimeMs,
        'trackIndex': trackIndex,
        'xRatio': xRatio,
        'yRatio': yRatio,
        'fontSize': fontSize,
        'fontFamily': fontFamily,
        'colorValue': colorValue,
        'opacity': opacity,
        'rotationDeg': rotationDeg,
        'lineHeight': lineHeight,
        'textAlign': textAlign.name,
        'textCase': textCase.name,
        'showBackground': showBackground,
        'bgStyle': bgStyle.name,
        'bgColorValue': bgColorValue,
        'bgOpacity': bgOpacity,
        'bgPaddingX': bgPaddingX,
        'bgPaddingY': bgPaddingY,
        'bgBorderRadius': bgBorderRadius,
        'bgBorderWidth': bgBorderWidth,
        'bgBorderColorValue': bgBorderColorValue,
        'isBold': isBold,
        'isItalic': isItalic,
        'isUnderline': isUnderline,
        'isStrikethrough': isStrikethrough,
        'letterSpacing': letterSpacing,
        'shadowBlur': shadowBlur,
        'shadowOffsetX': shadowOffsetX,
        'shadowOffsetY': shadowOffsetY,
        'shadowColorValue': shadowColorValue,
        'strokeWidth': strokeWidth,
        'strokeColorValue': strokeColorValue,
      };

  factory TextOverlay.fromJson(Map<String, dynamic> json) => TextOverlay(
        id: json['id'] as String,
        text: json['text'] as String,
        startTimeMs: (json['startTimeMs'] as num).toInt(),
        endTimeMs: (json['endTimeMs'] as num).toInt(),
        trackIndex: (json['trackIndex'] as num?)?.toInt() ?? 0,
        xRatio: (json['xRatio'] as num?)?.toDouble() ?? 0.5,
        yRatio: (json['yRatio'] as num?)?.toDouble() ?? 0.8,
        fontSize: (json['fontSize'] as num?)?.toDouble() ?? 24.0,
        fontFamily: json['fontFamily'] as String? ?? '',
        colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFFFFFFFF,
        opacity: (json['opacity'] as num?)?.toDouble() ?? 1.0,
        rotationDeg: (json['rotationDeg'] as num?)?.toDouble() ?? 0.0,
        lineHeight: (json['lineHeight'] as num?)?.toDouble() ?? 1.2,
        textAlign: TextAlignMode.values.firstWhere(
          (e) => e.name == (json['textAlign'] as String?),
          orElse: () => TextAlignMode.center,
        ),
        textCase: TextCaseMode.values.firstWhere(
          (e) => e.name == (json['textCase'] as String?),
          orElse: () => TextCaseMode.none,
        ),
        showBackground: json['showBackground'] as bool? ?? false,
        bgStyle: TextBgStyle.values.firstWhere(
          (e) => e.name == (json['bgStyle'] as String?),
          orElse: () => TextBgStyle.pill,
        ),
        bgColorValue: (json['bgColorValue'] as num?)?.toInt() ?? 0xFF000000,
        bgOpacity: (json['bgOpacity'] as num?)?.toDouble() ?? 0.65,
        bgPaddingX: (json['bgPaddingX'] as num?)?.toDouble() ?? 14.0,
        bgPaddingY: (json['bgPaddingY'] as num?)?.toDouble() ?? 6.0,
        bgBorderRadius: (json['bgBorderRadius'] as num?)?.toDouble() ?? 8.0,
        bgBorderWidth: (json['bgBorderWidth'] as num?)?.toDouble() ?? 0.0,
        bgBorderColorValue: (json['bgBorderColorValue'] as num?)?.toInt() ?? 0xFFFFFFFF,
        isBold: json['isBold'] as bool? ?? true,
        isItalic: json['isItalic'] as bool? ?? false,
        isUnderline: json['isUnderline'] as bool? ?? false,
        isStrikethrough: json['isStrikethrough'] as bool? ?? false,
        letterSpacing: (json['letterSpacing'] as num?)?.toDouble() ?? 0.0,
        shadowBlur: (json['shadowBlur'] as num?)?.toDouble() ?? 4.0,
        shadowOffsetX: (json['shadowOffsetX'] as num?)?.toDouble() ?? 0.0,
        shadowOffsetY: (json['shadowOffsetY'] as num?)?.toDouble() ?? 1.0,
        shadowColorValue: (json['shadowColorValue'] as num?)?.toInt() ?? 0xFF000000,
        strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 0.0,
        strokeColorValue: (json['strokeColorValue'] as num?)?.toInt() ?? 0xFF000000,
      );
}

enum MaskEffectType {
  blur('Blur'),
  pixelate('Pixelate'),
  solid('Hide Box');

  const MaskEffectType(this.label);
  final String label;
}

enum MaskShape {
  rect('Box'),
  rounded('Rounded'),
  oval('Oval'),
  circle('Circle'),
  polygon('Pen Custom');

  const MaskShape(this.label);
  final String label;
}

class MaskKeyframe {
  const MaskKeyframe({
    required this.timeMs,
    required this.xRatio,
    required this.yRatio,
    required this.widthRatio,
    required this.heightRatio,
  });

  final int timeMs;
  final double xRatio;
  final double yRatio;
  final double widthRatio;
  final double heightRatio;

  Map<String, dynamic> toJson() => {
        'timeMs': timeMs,
        'xRatio': xRatio,
        'yRatio': yRatio,
        'widthRatio': widthRatio,
        'heightRatio': heightRatio,
      };

  factory MaskKeyframe.fromJson(Map<String, dynamic> json) => MaskKeyframe(
        timeMs: (json['timeMs'] as num).toInt(),
        xRatio: (json['xRatio'] as num?)?.toDouble() ?? 0.5,
        yRatio: (json['yRatio'] as num?)?.toDouble() ?? 0.5,
        widthRatio: (json['widthRatio'] as num?)?.toDouble() ?? 0.28,
        heightRatio: (json['heightRatio'] as num?)?.toDouble() ?? 0.24,
      );
}

class MaskOverlay {
  const MaskOverlay({
    required this.id,
    required this.startTimeMs,
    required this.endTimeMs,
    this.xRatio = 0.5,
    this.yRatio = 0.5,
    this.widthRatio = 0.28,
    this.heightRatio = 0.24,
    this.effectType = MaskEffectType.blur,
    this.shape = MaskShape.rounded,
    this.intensity = 0.65,
    this.colorValue = 0xFF0B0D12,
    this.keyframes = const [],
    this.polygonPoints = const [],
  });

  final String id;
  final int startTimeMs;
  final int endTimeMs;
  final double xRatio;
  final double yRatio;
  final double widthRatio;
  final double heightRatio;
  final MaskEffectType effectType;
  final MaskShape shape;
  final double intensity; // 0.1 .. 1.0
  final int colorValue;
  final List<MaskKeyframe> keyframes;
  /// Normalized (0..1) vertices inside the mask bounding box for [MaskShape.polygon].
  final List<Offset> polygonPoints;

  MaskKeyframe sampleAt(int playheadMs) {
    if (keyframes.isEmpty) {
      return MaskKeyframe(
        timeMs: playheadMs,
        xRatio: xRatio,
        yRatio: yRatio,
        widthRatio: widthRatio,
        heightRatio: heightRatio,
      );
    }
    final sorted = List<MaskKeyframe>.from(keyframes)
      ..sort((a, b) => a.timeMs.compareTo(b.timeMs));
    if (playheadMs <= sorted.first.timeMs) return sorted.first;
    if (playheadMs >= sorted.last.timeMs) return sorted.last;
    for (int i = 0; i < sorted.length - 1; i++) {
      final a = sorted[i];
      final b = sorted[i + 1];
      if (playheadMs >= a.timeMs && playheadMs <= b.timeMs) {
        final span = b.timeMs - a.timeMs;
        final t = span <= 0 ? 0.0 : (playheadMs - a.timeMs) / span;
        return MaskKeyframe(
          timeMs: playheadMs,
          xRatio: a.xRatio + (b.xRatio - a.xRatio) * t,
          yRatio: a.yRatio + (b.yRatio - a.yRatio) * t,
          widthRatio: a.widthRatio + (b.widthRatio - a.widthRatio) * t,
          heightRatio: a.heightRatio + (b.heightRatio - a.heightRatio) * t,
        );
      }
    }
    return sorted.last;
  }

  MaskOverlay copyWith({
    int? startTimeMs,
    int? endTimeMs,
    double? xRatio,
    double? yRatio,
    double? widthRatio,
    double? heightRatio,
    MaskEffectType? effectType,
    MaskShape? shape,
    double? intensity,
    int? colorValue,
    List<MaskKeyframe>? keyframes,
    List<Offset>? polygonPoints,
  }) =>
      MaskOverlay(
        id: id,
        startTimeMs: startTimeMs ?? this.startTimeMs,
        endTimeMs: endTimeMs ?? this.endTimeMs,
        xRatio: xRatio ?? this.xRatio,
        yRatio: yRatio ?? this.yRatio,
        widthRatio: widthRatio ?? this.widthRatio,
        heightRatio: heightRatio ?? this.heightRatio,
        effectType: effectType ?? this.effectType,
        shape: shape ?? this.shape,
        intensity: intensity ?? this.intensity,
        colorValue: colorValue ?? this.colorValue,
        keyframes: keyframes ?? this.keyframes,
        polygonPoints: polygonPoints ?? this.polygonPoints,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'startTimeMs': startTimeMs,
        'endTimeMs': endTimeMs,
        'xRatio': xRatio,
        'yRatio': yRatio,
        'widthRatio': widthRatio,
        'heightRatio': heightRatio,
        'effectType': effectType.name,
        'shape': shape.name,
        'intensity': intensity,
        'colorValue': colorValue,
        'keyframes': keyframes.map((k) => k.toJson()).toList(),
        'polygonPoints': polygonPoints
            .map((p) => {'x': p.dx, 'y': p.dy})
            .toList(),
      };

  factory MaskOverlay.fromJson(Map<String, dynamic> json) {
    final effName = json['effectType'] as String? ?? 'blur';
    final shpName = json['shape'] as String? ?? 'rounded';
    return MaskOverlay(
      id: json['id'] as String,
      startTimeMs: (json['startTimeMs'] as num).toInt(),
      endTimeMs: (json['endTimeMs'] as num).toInt(),
      xRatio: (json['xRatio'] as num?)?.toDouble() ?? 0.5,
      yRatio: (json['yRatio'] as num?)?.toDouble() ?? 0.5,
      widthRatio: (json['widthRatio'] as num?)?.toDouble() ?? 0.28,
      heightRatio: (json['heightRatio'] as num?)?.toDouble() ?? 0.24,
      effectType: MaskEffectType.values.firstWhere(
        (e) => e.name == effName,
        orElse: () => MaskEffectType.blur,
      ),
      shape: MaskShape.values.firstWhere(
        (e) => e.name == shpName,
        orElse: () => MaskShape.rounded,
      ),
      intensity: (json['intensity'] as num?)?.toDouble() ?? 0.65,
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF0B0D12,
      keyframes: (json['keyframes'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(MaskKeyframe.fromJson)
          .toList(),
      polygonPoints: (json['polygonPoints'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(
            (p) => Offset(
              (p['x'] as num?)?.toDouble() ?? 0.5,
              (p['y'] as num?)?.toDouble() ?? 0.5,
            ),
          )
          .toList(),
    );
  }
}

class VideoProject {
  const VideoProject({
    required this.id,
    required this.name,
    required this.clips,
    required this.overlays,
    this.masks = const [],
    required this.adjustments,
    required this.aspectRatio,
    required this.updatedAtIso,
    this.overlayTracks = const [],
    this.mediaLibrary = const [],
    this.markersMs = const [],
  });

  final String id;
  final String name;
  final List<VideoClip> clips;
  final List<TextOverlay> overlays;
  final List<MaskOverlay> masks;
  final ColorAdjustments adjustments;
  final CanvasAspectRatio aspectRatio;
  final String updatedAtIso;
  final List<OverlayTrackItem> overlayTracks;
  final List<MediaLibraryItem> mediaLibrary;
  final List<int> markersMs;

  int get totalDurationMs {
    int mainEnd = clips.fold(0, (sum, clip) => sum + clip.effectiveDurationMs);
    for (final t in overlayTracks) {
      if (t.endTimeMs > mainEnd) mainEnd = t.endTimeMs;
    }
    for (final o in overlays) {
      if (o.endTimeMs > mainEnd) mainEnd = o.endTimeMs;
    }
    return mainEnd;
  }

  Duration get totalDuration => Duration(milliseconds: totalDurationMs);

  VideoProject copyWith({
    String? name,
    List<VideoClip>? clips,
    List<TextOverlay>? overlays,
    List<MaskOverlay>? masks,
    ColorAdjustments? adjustments,
    CanvasAspectRatio? aspectRatio,
    String? updatedAtIso,
    List<OverlayTrackItem>? overlayTracks,
    List<MediaLibraryItem>? mediaLibrary,
    List<int>? markersMs,
  }) {
    return VideoProject(
      id: id,
      name: name ?? this.name,
      clips: clips ?? this.clips,
      overlays: overlays ?? this.overlays,
      masks: masks ?? this.masks,
      adjustments: adjustments ?? this.adjustments,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      updatedAtIso: updatedAtIso ?? DateTime.now().toIso8601String(),
      overlayTracks: overlayTracks ?? this.overlayTracks,
      mediaLibrary: mediaLibrary ?? this.mediaLibrary,
      markersMs: markersMs ?? this.markersMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'clips': clips.map((c) => c.toJson()).toList(),
        'overlays': overlays.map((o) => o.toJson()).toList(),
        'masks': masks.map((m) => m.toJson()).toList(),
        'adjustments': adjustments.toJson(),
        'aspectRatio': aspectRatio.name,
        'updatedAtIso': updatedAtIso,
        'overlayTracks': overlayTracks.map((t) => t.toJson()).toList(),
        'mediaLibrary': mediaLibrary.map((m) => m.toJson()).toList(),
        'markersMs': markersMs,
      };

  factory VideoProject.fromJson(Map<String, dynamic> json) {
    final ratioName = json['aspectRatio'] as String? ?? 'original';
    final ratio = CanvasAspectRatio.values.firstWhere(
      (r) => r.name == ratioName,
      orElse: () => CanvasAspectRatio.original,
    );
    return VideoProject(
      id: json['id'] as String,
      name: json['name'] as String,
      clips: (json['clips'] as List<dynamic>)
          .map((e) => VideoClip.fromJson(e as Map<String, dynamic>))
          .toList(),
      overlays: (json['overlays'] as List<dynamic>? ?? [])
          .map((e) => TextOverlay.fromJson(e as Map<String, dynamic>))
          .toList(),
      masks: (json['masks'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(MaskOverlay.fromJson)
          .toList(),
      adjustments: ColorAdjustments.fromJson(
        json['adjustments'] as Map<String, dynamic>? ?? {},
      ),
      aspectRatio: ratio,
      updatedAtIso:
          (json['updatedAtIso'] as String?) ?? DateTime.now().toIso8601String(),
      overlayTracks: (json['overlayTracks'] as List<dynamic>? ?? [])
          .map((e) => OverlayTrackItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      mediaLibrary: (json['mediaLibrary'] as List<dynamic>? ?? [])
          .map((e) => MediaLibraryItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      markersMs: (json['markersMs'] as List<dynamic>? ?? [])
          .map((e) => (e as num).toInt())
          .toList(),
    );
  }
}
