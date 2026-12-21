import 'dart:async';
import '../services/audio_picker_service.dart';
import '../services/keep_awake_service.dart';
import '../services/media_picker_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../controllers/editor_controller.dart';
import '../models/timeline_models.dart';
import '../services/video_player_factory.dart';
import '../theme/editor_theme.dart';
import '../widgets/background_export_bar.dart';
import '../widgets/export_sheet.dart';
import '../widgets/timeline_strip.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> with WidgetsBindingObserver {
  VideoPlayerController? _videoController;
  String? _loadedPath;
  bool _isVideoReady = false;
  int _playingClipIndex = 0;
  int? _selectedTargetTrack;
  bool _isSkippingGap = false;
  bool _isScrubSeeking = false;
  int? _pendingScrubSourceMs;
  Timer? _scrubResetTimer;
  final ScrollController _timelineVerticalScrollCtrl = ScrollController();
  Timer? _autoSaveTimer;
  EditorController? _editorRef;
  bool _isExiting = false;
  DateTime _lastGapSeekAt = DateTime.fromMillisecondsSinceEpoch(0);
  final ScrollController _toolbarScrollCtrl = ScrollController();
  final Map<String, VideoPlayerController> _overlayVideoControllers = {};
  final Set<String> _initializingOverlays = {};

  void _ensureOverlayVideoControllers(VideoProject project) {
    final activeIds = <String>{};
    for (final item in project.overlayTracks) {
      final isPlayableAudio =
          item.type == OverlayTrackType.audio && item.detachedFromClipId == null;
      if ((item.type != OverlayTrackType.video && !isPlayableAudio) ||
          item.sourcePath.isEmpty) continue;
      activeIds.add(item.id);
      if (_overlayVideoControllers.containsKey(item.id) ||
          _initializingOverlays.contains(item.id)) {
        continue;
      }
      _initializingOverlays.add(item.id);
      final ctrl = createPlatformVideoController(item.sourcePath);
      if (ctrl == null) {
        _initializingOverlays.remove(item.id);
        continue;
      }
      ctrl.initialize().then((_) {
        _initializingOverlays.remove(item.id);
        if (!mounted) {
          ctrl.dispose();
          return;
        }
        context.read<EditorController>().syncOverlayMediaDuration(
          item.id,
          ctrl.value.duration.inMilliseconds,
        );
        setState(() {
          _overlayVideoControllers[item.id] = ctrl;
        });
      }).catchError((_) {
        _initializingOverlays.remove(item.id);
        ctrl.dispose();
      });
    }
    // Dispose removed overlay controllers
    final stale = _overlayVideoControllers.keys
        .where((id) => !activeIds.contains(id))
        .toList();
    for (final id in stale) {
      _overlayVideoControllers.remove(id)?.dispose();
    }
  }

  void _syncOverlayPlayback(EditorController editor, {bool forceSeek = false}) {
    final project = editor.currentProject;
    if (project == null) return;
    final playhead = editor.playheadMs;
    final shouldPlay = _videoController?.value.isPlaying ?? false;
    for (final item in project.overlayTracks) {
      final vc = _overlayVideoControllers[item.id];
      if (vc == null || !vc.value.isInitialized) continue;
      final inRange = playhead >= item.startTimeMs && playhead <= item.endTimeMs;
      if (!inRange) {
        if (vc.value.isPlaying) vc.pause();
        continue;
      }
      double targetVol;
      if (item.isAudioDetached) {
        OverlayTrackItem? detached;
        for (final t in project.overlayTracks) {
          if (t.detachedFromClipId == item.id &&
              playhead >= t.startTimeMs &&
              playhead <= t.endTimeMs) {
            detached = t;
            break;
          }
        }
        targetVol = (detached == null || detached.isMuted)
            ? 0.0
            : detached.volume.clamp(0.0, 1.0);
      } else {
        targetVol = item.isMuted ? 0.0 : item.volume.clamp(0.0, 1.0);
      }
      final fxMult = switch (item.audioEffect) {
        AudioEffectType.none => 1.0,
        AudioEffectType.studio => 1.05,
        AudioEffectType.voiceBoost => 1.25,
        AudioEffectType.deepBass => 1.1,
        AudioEffectType.echo => 0.95,
        AudioEffectType.radio => 0.78,
        AudioEffectType.chipmunk => 0.92,
      };
      final effVol = (targetVol * fxMult).clamp(0.0, 1.0);
      if ((vc.value.volume - effVol).abs() > 0.02) {
        vc.setVolume(effVol);
      }
      final effSpeed = (item.audioEffect == AudioEffectType.chipmunk && (item.speed - 1.0).abs() < 0.05)
          ? 1.35
          : item.speed.clamp(0.25, 4.0);
      if ((vc.value.playbackSpeed - effSpeed).abs() > 0.01) {
        vc.setPlaybackSpeed(effSpeed);
      }
      final localMs = (item.sourceStartMs + (playhead - item.startTimeMs))
          .clamp(0, vc.value.duration.inMilliseconds);
      final drift = (vc.value.position.inMilliseconds - localMs).abs();
      if (forceSeek || drift > 350) {
        vc.seekTo(Duration(milliseconds: localMs));
      }
      if (shouldPlay && !vc.value.isPlaying) {
        vc.play();
      } else if (!shouldPlay && vc.value.isPlaying) {
        vc.pause();
      }
    }
  }

  /// Real 4x5 ColorMatrix combining brightness, contrast, saturation, and filterPreset
  /// so BW, Warm, Cool, Vintage, Vivid, Cinema, and Dramatic all render visibly on T1 & T2+.
  ColorFilter _buildColorFilter(ColorAdjustments adj) {
    // contrast & saturation are already centered at 1.0 (NOT 0.0) in ColorAdjustments!
    final c = adj.contrast.clamp(0.4, 1.8);
    final b = adj.brightness * 120.0;
    double sat = adj.saturation.clamp(0.0, 2.2);
    double rMult = 1.0, gMult = 1.0, bMult = 1.0;

    switch (adj.filterPreset.toLowerCase()) {
      case 'bw':
        sat = 0.0;
      case 'warm':
        rMult = 1.15;
        gMult = 1.02;
        bMult = 0.82;
      case 'cool':
        rMult = 0.85;
        gMult = 0.98;
        bMult = 1.18;
      case 'vintage':
        sat = 0.55;
        rMult = 1.18;
        gMult = 1.02;
        bMult = 0.76;
      case 'vivid':
        sat = (sat * 1.45).clamp(0.0, 2.5);
      case 'cinema':
        rMult = 1.08;
        gMult = 0.98;
        bMult = 0.90;
        sat = (sat * 0.9).clamp(0.0, 2.5);
      case 'dramatic':
        sat = (sat * 0.78).clamp(0.0, 2.5);
        rMult = 1.12;
        gMult = 1.08;
        bMult = 1.08;
      default:
        break;
    }

    const lw = 0.2126, gw = 0.7152, bw = 0.0722;
    final inv = 1.0 - sat;
    return ColorFilter.matrix(<double>[
      c * rMult * (inv * lw + sat), c * rMult * (inv * gw), c * rMult * (inv * bw), 0, b,
      c * gMult * (inv * lw), c * gMult * (inv * gw + sat), c * gMult * (inv * bw), 0, b,
      c * bMult * (inv * lw), c * bMult * (inv * gw), c * bMult * (inv * bw + sat), 0, b,
      0, 0, 0, 1, 0,
    ]);
  }

  double _effectiveClipVolume(VideoClip clip) {
    if (clip.isMuted) return 0.0;
    double mult = 1.0;
    switch (clip.audioEffect) {
      case AudioEffectType.none:
        mult = 1.0;
      case AudioEffectType.studio:
        mult = 1.05;
      case AudioEffectType.voiceBoost:
        mult = 1.25;
      case AudioEffectType.deepBass:
        mult = 1.1;
      case AudioEffectType.echo:
        mult = 0.95;
      case AudioEffectType.radio:
        mult = 0.78;
      case AudioEffectType.chipmunk:
        mult = 0.92;
    }
    return (clip.volume * mult).clamp(0.0, 1.0);
  }

  double _effectiveClipSpeed(VideoClip clip) {
    // Give instant audible feedback for chipmunk FX when speed is 1.0x
    if (clip.audioEffect == AudioEffectType.chipmunk && (clip.speed - 1.0).abs() < 0.05) {
      return 1.35;
    }
    return clip.speed.clamp(0.25, 4.0);
  }

  void _syncControllerToClip(
    VideoPlayerController vc,
    VideoClip clip, {
    VideoProject? project,
    int? playheadMs,
  }) {
    final targetSpeed = _effectiveClipSpeed(clip);
    if ((vc.value.playbackSpeed - targetSpeed).abs() > 0.01) {
      vc.setPlaybackSpeed(targetSpeed);
    }
    double targetVol;
    if (clip.isAudioDetached && project != null) {
      final atMs = playheadMs ?? 0;
      OverlayTrackItem? detached;
      for (final t in project.overlayTracks) {
        if (t.detachedFromClipId == clip.id &&
            atMs >= t.startTimeMs &&
            atMs <= t.endTimeMs) {
          detached = t;
          break;
        }
      }
      // Keep audio audible while detached item remains on the timeline; silent only if muted or deleted
      targetVol = (detached == null || detached.isMuted)
          ? 0.0
          : detached.volume.clamp(0.0, 1.0);
    } else {
      targetVol = _effectiveClipVolume(clip);
    }
    if ((vc.value.volume - targetVol).abs() > 0.01) {
      vc.setVolume(targetVol);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final clip = context.read<EditorController>().selectedClip;
    if (clip != null && clip.sourcePath != _loadedPath) {
      _initVideoPlayer(clip.sourcePath);
    }
  }

  Future<void> _initVideoPlayer(String path) async {
    _loadedPath = path;
    final old = _videoController;
    _videoController = null;
    if (old != null) {
      await old.dispose();
    }

    final controller = createPlatformVideoController(path);
    if (controller == null) {
      if (mounted) setState(() => _isVideoReady = false);
      return;
    }

    try {
      await controller.initialize();
      if (mounted) {
        context.read<EditorController>().syncActualVideoDuration(
          controller.value.duration.inMilliseconds,
        );
      }
      controller.addListener(() {
        if (!mounted || _isSkippingGap) return;
        final editor = context.read<EditorController>();
        final project = editor.currentProject;
        if (project == null || project.clips.isEmpty) return;
        if (!controller.value.isPlaying) return;

        // Clamp playing index if clips were deleted
        if (_playingClipIndex >= project.clips.length) {
          _playingClipIndex = project.clips.length - 1;
        }
        final currentClip = project.clips[_playingClipIndex];
        final rawSourceMs = controller.value.position.inMilliseconds;

        // End of current clip -> seamlessly jump over deleted segments!
        if (rawSourceMs >= currentClip.trimEndMs - 50) {
          final next = editor.nextClipAfter(_playingClipIndex);
          if (next == null) {
            // Reached end of remaining timeline
            controller.pause();
            editor.setPlaying(false);
            editor.setPlayhead(project.totalDurationMs);
            return;
          }

          _playingClipIndex = next.nextClipIndex;
          final nextClip = project.clips[next.nextClipIndex];
          _syncControllerToClip(controller, nextClip, project: project, playheadMs: next.nextTimelineMs);
          editor.setPlayhead(next.nextTimelineMs);

          // Only seek the underlying player if there is a REAL deleted gap (>80ms)
          final gapMs = (next.nextSourceMs - rawSourceMs).abs();
          final now = DateTime.now();
          if (gapMs > 80 && now.difference(_lastGapSeekAt).inMilliseconds > 120) {
            _isSkippingGap = true;
            _lastGapSeekAt = now;
            controller.seekTo(Duration(milliseconds: next.nextSourceMs)).whenComplete(() {
              _isSkippingGap = false;
            });
          }
          return;
        }

        // Guard if player started before current clip's trimStartMs
        if (rawSourceMs < currentClip.trimStartMs - 100) {
          final now = DateTime.now();
          if (now.difference(_lastGapSeekAt).inMilliseconds > 120) {
            _isSkippingGap = true;
            _lastGapSeekAt = now;
            controller.seekTo(Duration(milliseconds: currentClip.trimStartMs)).whenComplete(() {
              _isSkippingGap = false;
            });
          }
          return;
        }

        final timelineMs = editor.mapSourceToTimeline(_playingClipIndex, rawSourceMs);
        editor.setPlayhead(timelineMs);
        _syncControllerToClip(controller, currentClip, project: project, playheadMs: timelineMs);
        _syncOverlayPlayback(editor);
      });
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _videoController = controller;
        _isVideoReady = true;
      });
    } catch (_) {
      await controller.dispose();
      if (mounted) setState(() => _isVideoReady = false);
    }
  }

  Future<void> _togglePlayPause(EditorController editor) async {
    final vc = _videoController;
    final project = editor.currentProject;
    if (vc == null || !_isVideoReady || project == null || project.clips.isEmpty) {
      return;
    }
    if (vc.value.isPlaying) {
      await vc.pause();
      editor.setPlaying(false);
      _syncOverlayPlayback(editor);
    } else {
      var targetTimelineMs = editor.playheadMs;
      if (targetTimelineMs >= project.totalDurationMs - 100) {
        targetTimelineMs = 0;
        editor.setPlayhead(0);
      }
      final mapped = editor.mapTimelineToSource(targetTimelineMs);
      if (mapped != null) {
        _playingClipIndex = mapped.index;
        _syncControllerToClip(vc, mapped.clip, project: project, playheadMs: targetTimelineMs);
        final currentSource = vc.value.position.inMilliseconds;
        if ((currentSource - mapped.sourceMs).abs() > 80) {
          _isSkippingGap = true;
          await vc.seekTo(Duration(milliseconds: mapped.sourceMs));
          _isSkippingGap = false;
        }
      }
      await vc.play();
      editor.setPlaying(true);
      _autoSaveTimer?.cancel();
    _editorRef?.saveCurrentProjectNow(refreshList: true);
    WidgetsBinding.instance.removeObserver(this);
    _scrubResetTimer?.cancel();
    _scrubResetTimer = Timer(const Duration(milliseconds: 90), () {
      if (mounted) _syncOverlayPlayback(editor, forceSeek: true);
    });
    }
  }

  void _pumpScrubSeek(VideoPlayerController vc) {
    if (_isScrubSeeking || _pendingScrubSourceMs == null) return;
    final nextMs = _pendingScrubSourceMs!;
    _pendingScrubSourceMs = null;
    _isScrubSeeking = true;
    _isSkippingGap = true;
    vc.seekTo(Duration(milliseconds: nextMs)).whenComplete(() {
      _isScrubSeeking = false;
      _isSkippingGap = false;
      if (mounted && _pendingScrubSourceMs != null && identical(_videoController, vc)) {
        _pumpScrubSeek(vc);
      }
    });
  }

  void _seekTo(EditorController editor, int ms) {
    final project = editor.currentProject;
    if (project == null || project.clips.isEmpty) return;
    final clamped = ms.clamp(0, project.totalDurationMs);
    editor.setPlayhead(clamped);

    final mapped = editor.mapTimelineToSource(clamped);
    final vc = _videoController;
    if (mapped != null) {
      _playingClipIndex = mapped.index;
      if (vc != null && _isVideoReady) {
        _syncControllerToClip(vc, mapped.clip, project: project, playheadMs: clamped);
        _pendingScrubSourceMs = mapped.sourceMs;
        _pumpScrubSeek(vc);
      }
    }
    _syncOverlayPlayback(editor, forceSeek: true);
  }

  void _openExportSheet(EditorController editor) {
    if (editor.exportState != ExportState.exporting &&
        editor.exportState != ExportState.completed) {
      editor.resetExportState();
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: const ExportSheet(),
        ),
      ),
    );
  }

  void _showRatioSheet(EditorController editor) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: EditorTheme.surface,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: CanvasAspectRatio.values.map((ratio) {
              final selected = editor.currentProject?.aspectRatio == ratio;
              return ChoiceChip(
                label: Text(ratio.label),
                selected: selected,
                selectedColor: EditorTheme.accent,
                onSelected: (_) {
                  editor.updateAspectRatio(ratio);
                  Navigator.pop(context);
                },
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  void _showFilterSheet(EditorController editor) {
    const presets = [
      'none', 'vivid', 'cinema', 'mono', 'warm',
      'cool', 'vintage', 'cyberpunk', 'dramatic', 'fade',
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EditorTheme.surface,
      builder: (ctx) => Consumer<EditorController>(
        builder: (_, ctrl, __) {
          final adj = ctrl.selectedClip?.adjustments ?? const ColorAdjustments();
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Clip ${ctrl.selectedClipIndex + 1} Filters & Gradients',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Filter Presets',
                      style: TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: presets.map((name) {
                        return ChoiceChip(
                          label: Text(name.toUpperCase()),
                          selected: adj.filterPreset == name,
                          selectedColor: EditorTheme.accent,
                          onSelected: (_) => ctrl.applyFilterPreset(name),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Color Gradient Overlay',
                      style: TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: ColorGradientPreset.values.map((g) {
                        return ChoiceChip(
                          label: Text(g.label),
                          selected: adj.gradientPreset == g,
                          selectedColor: EditorTheme.secondary,
                          onSelected: (_) => ctrl.updateColorGradient(g),
                        );
                      }).toList(),
                    ),
                    if (adj.gradientPreset != ColorGradientPreset.none) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Gradient Intensity: ${(adj.gradientOpacity * 100).round()}%',
                        style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                      ),
                      Slider(
                        min: 0.05,
                        max: 0.65,
                        value: adj.gradientOpacity.clamp(0.05, 0.65),
                        onChanged: (v) => ctrl.updateColorGradient(adj.gradientPreset, opacity: v),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      'Brightness: ${(adj.brightness * 100).round()}%',
                      style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    Slider(
                      min: -0.5,
                      max: 0.5,
                      value: adj.brightness.clamp(-0.5, 0.5),
                      onChanged: (v) => ctrl.updateColorAdjustments(adj.copyWith(brightness: v)),
                    ),
                    Text(
                      'Contrast: ${(adj.contrast * 100).round()}%',
                      style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    Slider(
                      min: 0.5,
                      max: 1.5,
                      value: adj.contrast.clamp(0.5, 1.5),
                      onChanged: (v) => ctrl.updateColorAdjustments(adj.copyWith(contrast: v)),
                    ),
                    Text(
                      'Saturation: ${(adj.saturation * 100).round()}%',
                      style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    Slider(
                      min: 0.0,
                      max: 2.0,
                      value: adj.saturation.clamp(0.0, 2.0),
                      onChanged: (v) => ctrl.updateColorAdjustments(adj.copyWith(saturation: v)),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showSpeedSheet(EditorController editor) {
    const speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0, 4.0];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: EditorTheme.surface,
      builder: (_) => Consumer<EditorController>(
        builder: (_, ctrl, __) {
          final current = ctrl.selectedClip?.speed ?? 1.0;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Clip Speed: ${current.toStringAsFixed(2)}x',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Slider(
                    min: 0.25,
                    max: 4.0,
                    divisions: 15,
                    value: current.clamp(0.25, 4.0),
                    activeColor: EditorTheme.accent,
                    onChanged: (speed) {
                      ctrl.updateSelectedClipSpeed(speed);
                      _videoController?.setPlaybackSpeed(speed);
                    },
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: speeds.map((speed) {
                      return ChoiceChip(
                        label: Text('${speed}x'),
                        selected: (current - speed).abs() < 0.04,
                        selectedColor: EditorTheme.accent,
                        onSelected: (_) {
                          ctrl.updateSelectedClipSpeed(speed);
                          _videoController?.setPlaybackSpeed(speed);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showAudioFxSheet(EditorController editor) {
    const eqPresets = ['flat', 'vocal', 'bass', 'podcast', 'warm', 'bright'];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EditorTheme.surface,
      builder: (_) => Consumer<EditorController>(
        builder: (_, ctrl, __) {
          final clip = ctrl.selectedClip;
          if (clip == null) return const SizedBox.shrink();
          final dsp = clip.audioDsp;
          void syncIfActive() {
            final vc = _videoController;
            final updated = ctrl.selectedClip;
            if (vc != null &&
                updated != null &&
                ctrl.selectedClipIndex == _playingClipIndex) {
              _syncControllerToClip(vc, updated);
            }
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.78,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Clip ${ctrl.selectedClipIndex + 1} Pro Audio DSP',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () {
                              ctrl.resetSelectedClipAudioFx();
                              ctrl.resetSelectedClipDenoise();
                              ctrl.resetSelectedClipDsp();
                              syncIfActive();
                            },
                            child: const Text('Reset All'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Volume: ${(clip.volume * 100).round()}%',
                        style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                      ),
                      Slider(
                        min: 0.0,
                        max: 2.0,
                        value: clip.isMuted ? 0.0 : clip.volume.clamp(0.0, 2.0),
                        activeColor: EditorTheme.secondary,
                        onChanged: (v) {
                          ctrl.updateSelectedClipVolume(v);
                          syncIfActive();
                        },
                      ),
                      Text(
                        'Noise Denoise: ${(clip.denoiseStrength * 100).round()}%',
                        style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                      ),
                      Slider(
                        min: 0.0,
                        max: 1.0,
                        value: clip.denoiseStrength.clamp(0.0, 1.0),
                        activeColor: EditorTheme.success,
                        onChanged: ctrl.updateSelectedClipDenoise,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Voice / Audio FX Presets',
                        style: TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: AudioEffectType.values.map((fx) {
                          return ChoiceChip(
                            label: Text(fx.label),
                            selected: clip.audioEffect == fx,
                            selectedColor: EditorTheme.secondary,
                            onSelected: (_) {
                              ctrl.updateSelectedClipAudioEffect(fx);
                              syncIfActive();
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        '5-Band Equalizer (EQ)',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: eqPresets.map((p) {
                          return ChoiceChip(
                            label: Text(p.toUpperCase()),
                            selected: dsp.eqPreset == p,
                            selectedColor: EditorTheme.accent,
                            onSelected: (_) => ctrl.applyEqPreset(p),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 8),
                      _EqBandSlider(
                        label: '60Hz',
                        db: dsp.eq60Hz,
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(eqPreset: 'custom', eq60Hz: v),
                        ),
                      ),
                      _EqBandSlider(
                        label: '230Hz',
                        db: dsp.eq230Hz,
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(eqPreset: 'custom', eq230Hz: v),
                        ),
                      ),
                      _EqBandSlider(
                        label: '910Hz',
                        db: dsp.eq910Hz,
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(eqPreset: 'custom', eq910Hz: v),
                        ),
                      ),
                      _EqBandSlider(
                        label: '3.6kHz',
                        db: dsp.eq3600Hz,
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(eqPreset: 'custom', eq3600Hz: v),
                        ),
                      ),
                      _EqBandSlider(
                        label: '14kHz',
                        db: dsp.eq14000Hz,
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(eqPreset: 'custom', eq14000Hz: v),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Reverb',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        'Mix: ${(dsp.reverbMix * 100).round()}%  •  Room: ${(dsp.reverbRoomSize * 100).round()}%  •  Damping: ${(dsp.reverbDamping * 100).round()}%',
                        style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
                      ),
                      Slider(
                        min: 0.0,
                        max: 1.0,
                        value: dsp.reverbMix.clamp(0.0, 1.0),
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(reverbMix: v),
                        ),
                      ),
                      Slider(
                        min: 0.0,
                        max: 1.0,
                        value: dsp.reverbRoomSize.clamp(0.0, 1.0),
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(reverbRoomSize: v),
                        ),
                      ),
                      Slider(
                        min: 0.0,
                        max: 1.0,
                        value: dsp.reverbDamping.clamp(0.0, 1.0),
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(reverbDamping: v),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Echo / Delay',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        'Mix: ${(dsp.echoMix * 100).round()}%  •  Delay: ${dsp.echoDelayMs}ms  •  Feedback: ${(dsp.echoFeedback * 100).round()}%',
                        style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
                      ),
                      Slider(
                        min: 0.0,
                        max: 1.0,
                        value: dsp.echoMix.clamp(0.0, 1.0),
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(echoMix: v),
                        ),
                      ),
                      Slider(
                        min: 50,
                        max: 1000,
                        value: dsp.echoDelayMs.toDouble().clamp(50, 1000),
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(echoDelayMs: v.round()),
                        ),
                      ),
                      Slider(
                        min: 0.0,
                        max: 0.8,
                        value: dsp.echoFeedback.clamp(0.0, 0.8),
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(echoFeedback: v),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Compressor & Noise Gate',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        'Threshold: ${dsp.compressorThresholdDb.round()}dB  •  Ratio: ${dsp.compressorRatio.toStringAsFixed(1)}:1  •  Gate: ${dsp.noiseGateDb.round()}dB',
                        style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
                      ),
                      Slider(
                        min: -40.0,
                        max: 0.0,
                        value: dsp.compressorThresholdDb.clamp(-40.0, 0.0),
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(compressorThresholdDb: v),
                        ),
                      ),
                      Slider(
                        min: 1.0,
                        max: 10.0,
                        value: dsp.compressorRatio.clamp(1.0, 10.0),
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(compressorRatio: v),
                        ),
                      ),
                      Slider(
                        min: -60.0,
                        max: 0.0,
                        value: dsp.noiseGateDb.clamp(-60.0, 0.0),
                        onChanged: (v) => ctrl.updateSelectedClipAudioDsp(
                          dsp.copyWith(noiseGateDb: v),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showTransitionSheet(EditorController editor) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: EditorTheme.surface,
      builder: (_) => Consumer<EditorController>(
        builder: (_, ctrl, __) {
          final clip = ctrl.selectedClip;
          if (clip == null) return const SizedBox.shrink();
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Clip Transition Effect',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: TransitionType.values.map((tr) {
                      return ChoiceChip(
                        label: Text(tr.label),
                        selected: clip.transitionIn == tr,
                        selectedColor: EditorTheme.accent,
                        onSelected: (_) => ctrl.updateSelectedClipTransition(tr),
                      );
                    }).toList(),
                  ),
                  if (clip.transitionIn != TransitionType.none) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Duration: ${(clip.transitionDurationMs / 1000).toStringAsFixed(2)}s',
                      style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    Slider(
                      min: 200,
                      max: 1500,
                      divisions: 13,
                      value: clip.transitionDurationMs.toDouble().clamp(200, 1500),
                      activeColor: EditorTheme.accent,
                      onChanged: (ms) => ctrl.updateSelectedClipTransition(
                        clip.transitionIn,
                        durationMs: ms.round(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showAppliedFxSheet(EditorController editor) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EditorTheme.surface,
      builder: (ctx) => Consumer<EditorController>(
        builder: (_, ctrl, __) {
          final clip = ctrl.selectedClip;
          final project = ctrl.currentProject;
          if (clip == null || project == null) return const SizedBox.shrink();
          final adj = clip.adjustments;
          final dsp = clip.audioDsp;

          final entries = <Widget>[];
          if (adj.filterPreset != 'none' || adj.brightness != 0 || adj.contrast != 1 || adj.saturation != 1) {
            entries.add(_AppliedFxRow(
              icon: Icons.auto_awesome_rounded,
              title: 'Color Filter: ${adj.filterPreset.toUpperCase()}',
              subtitle: 'B ${(adj.brightness * 100).round()}% • C ${(adj.contrast * 100).round()}% • S ${(adj.saturation * 100).round()}%',
              onEdit: () {
                Navigator.pop(ctx);
                _showFilterSheet(ctrl);
              },
              onRemove: ctrl.resetSelectedClipFilter,
            ));
          }
          if (adj.gradientPreset != ColorGradientPreset.none) {
            entries.add(_AppliedFxRow(
              icon: Icons.gradient_rounded,
              title: 'Gradient: ${adj.gradientPreset.label}',
              subtitle: 'Intensity ${(adj.gradientOpacity * 100).round()}%',
              onEdit: () {
                Navigator.pop(ctx);
                _showFilterSheet(ctrl);
              },
              onRemove: ctrl.resetSelectedClipGradient,
            ));
          }
          if ((clip.speed - 1.0).abs() > 0.01) {
            entries.add(_AppliedFxRow(
              icon: Icons.speed_rounded,
              title: 'Speed: ${clip.speed.toStringAsFixed(2)}x',
              subtitle: 'Per-clip playback rate',
              onEdit: () {
                Navigator.pop(ctx);
                _showSpeedSheet(ctrl);
              },
              onRemove: ctrl.resetSelectedClipSpeed,
            ));
          }
          if (clip.audioEffect != AudioEffectType.none) {
            entries.add(_AppliedFxRow(
              icon: Icons.graphic_eq_rounded,
              title: 'Audio FX: ${clip.audioEffect.label}',
              subtitle: 'Volume ${(clip.volume * 100).round()}%',
              onEdit: () {
                Navigator.pop(ctx);
                _showAudioFxSheet(ctrl);
              },
              onRemove: ctrl.resetSelectedClipAudioFx,
            ));
          }
          if (clip.denoiseStrength > 0.01) {
            entries.add(_AppliedFxRow(
              icon: Icons.noise_aware_rounded,
              title: 'Denoise: ${(clip.denoiseStrength * 100).round()}%',
              subtitle: 'Background noise reduction',
              onEdit: () {
                Navigator.pop(ctx);
                _showAudioFxSheet(ctrl);
              },
              onRemove: ctrl.resetSelectedClipDenoise,
            ));
          }
          if (dsp.hasAnyDsp) {
            entries.add(_AppliedFxRow(
              icon: Icons.equalizer_rounded,
              title: 'Pro Audio DSP',
              subtitle: dsp.activeLabels().join(' • '),
              onEdit: () {
                Navigator.pop(ctx);
                _showAudioFxSheet(ctrl);
              },
              onRemove: ctrl.resetSelectedClipDsp,
            ));
          }
          if (clip.chromaKey.enabled) {
            entries.add(_AppliedFxRow(
              icon: Icons.filter_center_focus_rounded,
              title: 'Chroma Key',
              subtitle: 'Tolerance ${(clip.chromaKey.tolerance * 100).round()}% • Feather ${(clip.chromaKey.feather * 100).round()}%',
              onEdit: () {
                Navigator.pop(ctx);
                _showChromaKeySheet(ctrl);
              },
              onRemove: ctrl.resetSelectedClipChromaKey,
            ));
          }
    if (clip.transitionIn != TransitionType.none) {
            entries.add(_AppliedFxRow(
              icon: Icons.compare_arrows_rounded,
              title: 'Transition: ${clip.transitionIn.label}',
              subtitle: 'Duration ${(clip.transitionDurationMs / 1000).toStringAsFixed(2)}s',
              onEdit: () {
                Navigator.pop(ctx);
                _showTransitionSheet(ctrl);
              },
              onRemove: ctrl.resetSelectedClipTransition,
            ));
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.72,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Clip ${ctrl.selectedClipIndex + 1} Applied Effects & Inspector',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      if (entries.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'No effects applied to this clip yet.',
                            style: TextStyle(color: EditorTheme.textSecondary, fontSize: 13),
                          ),
                        )
                      else
                        ...entries,
                      if (project.overlays.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Title / Text Tracks',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        ...project.overlays.map((ov) => _AppliedFxRow(
                          icon: Icons.title_rounded,
                          title: ov.text,
                          subtitle: '${(ov.startTimeMs / 1000).toStringAsFixed(1)}s → ${(ov.endTimeMs / 1000).toStringAsFixed(1)}s',
                          onEdit: () {
                            Navigator.pop(ctx);
                            _showEditTextOverlaySheet(ctrl, ov);
                          },
                          onRemove: () => ctrl.removeTextOverlay(ov.id),
                        )),
                      ],
                      if (project.overlayTracks.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Multi-Line Overlay Tracks',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        ...project.overlayTracks.map((tr) => _AppliedFxRow(
                          icon: tr.type == OverlayTrackType.video
                              ? Icons.layers_rounded
                              : Icons.music_note_rounded,
                          title: tr.label,
                          subtitle: '${tr.type.label} • ${(tr.startTimeMs / 1000).toStringAsFixed(1)}s → ${(tr.endTimeMs / 1000).toStringAsFixed(1)}s',
                          onEdit: () {
                            Navigator.pop(ctx);
                            _showEditOverlayTrackSheet(ctrl, tr);
                          },
                          onRemove: () => ctrl.removeOverlayTrack(tr.id),
                        )),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showEditTextOverlaySheet(EditorController editor, TextOverlay initial) {
    final textCtrl = TextEditingController(text: initial.text);
    const palette = [
      0xFFFFFFFF,
      0xFFFFEB3B,
      0xFFFF5252,
      0xFF00E5FF,
      0xFF69F0AE,
      0xFFFFAB40,
      0xFF000000,
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EditorTheme.surface,
      builder: (ctx) => Consumer<EditorController>(
        builder: (_, ctrl, __) {
          final current = ctrl.currentProject?.overlays.firstWhere(
            (o) => o.id == initial.id,
            orElse: () => initial,
          ) ?? initial;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Edit Title Overlay',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                        onPressed: () {
                          ctrl.removeTextOverlay(current.id);
                          Navigator.pop(ctx);
                        },
                      ),
                    ],
                  ),
                  TextField(
                    controller: textCtrl,
                    decoration: const InputDecoration(labelText: 'Title Text'),
                    onChanged: (v) => ctrl.updateTextOverlay(current.copyWith(text: v)),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Font Size: ${current.fontSize.round()}px  •  ${(current.startTimeMs / 1000).toStringAsFixed(1)}s → ${(current.endTimeMs / 1000).toStringAsFixed(1)}s',
                    style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                  ),
                  Slider(
                    min: 14,
                    max: 56,
                    value: current.fontSize.clamp(14, 56),
                    onChanged: (v) => ctrl.updateTextOverlay(current.copyWith(fontSize: v)),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: palette.map((c) {
                      final selected = current.colorValue == c;
                      return GestureDetector(
                        onTap: () => ctrl.updateTextOverlay(current.copyWith(colorValue: c)),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected ? EditorTheme.accent : EditorTheme.border,
                              width: selected ? 2.5 : 1,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showEditOverlayTrackSheet(EditorController editor, OverlayTrackItem initial) {
    const ckColors = [0xFF00FF00, 0xFF0047FF, 0xFF000000, 0xFFFFFFFF, 0xFF00E5FF, 0xFFFF00E5];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EditorTheme.surface,
      builder: (ctx) => Consumer<EditorController>(
        builder: (_, ctrl, __) {
          final item = ctrl.currentProject?.overlayTracks.firstWhere(
            (t) => t.id == initial.id,
            orElse: () => initial,
          ) ?? initial;
          final ck = item.chromaKey;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.78,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.label,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                            onPressed: () {
                              ctrl.removeOverlayTrack(item.id);
                              Navigator.pop(ctx);
                            },
                          ),
                        ],
                      ),
                      Text(
                        'Timing: ${(item.startTimeMs / 1000).toStringAsFixed(1)}s → ${(item.endTimeMs / 1000).toStringAsFixed(1)}s',
                        style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (item.type == OverlayTrackType.video)
                            ActionChip(
                              avatar: const Icon(Icons.fit_screen_rounded, size: 16),
                              label: const Text('Full 100%'),
                              onPressed: () => ctrl.matchOverlayToCanvas(item.id),
                            ),
                          if (item.type == OverlayTrackType.video)
                            ActionChip(
                              avatar: Icon(
                                item.isAudioDetached
                                    ? Icons.link_rounded
                                    : Icons.link_off_rounded,
                                size: 16,
                              ),
                              label: Text(
                                item.isAudioDetached
                                    ? 'Attach Audio'
                                    : 'Detach Audio',
                              ),
                              onPressed: () {
                                if (item.isAudioDetached) {
                                  ctrl.attachAudioToOverlay(item.id);
                                } else {
                                  ctrl.detachAudioFromOverlay(item.id);
                                }
                              },
                            ),
                          ActionChip(
                            avatar: const Icon(Icons.sync_alt_rounded, size: 16),
                            label: const Text('Match Main Clip'),
                            onPressed: () => ctrl.matchOverlayToSelectedClip(item.id),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.arrow_upward_rounded, size: 15),
                            label: Text('Move Up (T${(item.trackIndex + 3).clamp(2, 21)})'),
                            onPressed: () => ctrl.moveTrackLayerUp(item.id),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.arrow_downward_rounded, size: 15),
                            label: Text('Move Down (T${(item.trackIndex + 1).clamp(2, 21)})'),
                            onPressed: () => ctrl.moveTrackLayerDown(item.id),
                          ),
                          if (item.type == OverlayTrackType.audio)
                            ActionChip(
                              avatar: const Icon(Icons.volume_down_rounded, size: 16),
                              label: const Text('Duck BGM 25%'),
                              onPressed: () => ctrl.matchBackgroundAudioVolume(),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (item.type == OverlayTrackType.video || item.type == OverlayTrackType.image) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Size / Zoom: ${(item.scale * 100).round()}%',
                              style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                            ),
                            ActionChip(
                              label: const Text('Reset 100%', style: TextStyle(fontSize: 11)),
                              onPressed: () => ctrl.updateOverlayTrack(
                                item.copyWith(scale: 1.0, xRatio: 0.5, yRatio: 0.5),
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          min: 0.15,
                          max: 4.0,
                          value: item.scale.clamp(0.15, 4.0),
                          onChanged: (v) => ctrl.updateOverlayTrack(item.copyWith(scale: v)),
                        ),
                        Text(
                          'Pan X: ${(item.xRatio * 100).round()}%  •  Pan Y: ${(item.yRatio * 100).round()}%',
                          style: const TextStyle(fontSize: 11.5, color: EditorTheme.textSecondary),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Slider(
                                min: -1.0,
                                max: 2.0,
                                value: item.xRatio.clamp(-1.0, 2.0),
                                onChanged: (v) => ctrl.updateOverlayTrack(item.copyWith(xRatio: v)),
                              ),
                            ),
                            Expanded(
                              child: Slider(
                                min: -1.0,
                                max: 2.0,
                                value: item.yRatio.clamp(-1.0, 2.0),
                                onChanged: (v) => ctrl.updateOverlayTrack(item.copyWith(yRatio: v)),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'Opacity: ${(item.opacity * 100).round()}%',
                          style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                        ),
                        Slider(
                          min: 0.1,
                          max: 1.0,
                          value: item.opacity.clamp(0.1, 1.0),
                          onChanged: (v) => ctrl.updateOverlayTrack(item.copyWith(opacity: v)),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Keyframing (Animate Position / Scale / Opacity)',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              icon: const Icon(Icons.diamond_outlined, size: 16),
                              label: Text('Add Keyframe (${item.keyframes.length})'),
                              onPressed: () => ctrl.addKeyframeToOverlayAtPlayhead(item.id),
                            ),
                            if (item.keyframes.isNotEmpty)
                              TextButton(
                                onPressed: () => ctrl.clearOverlayKeyframes(item.id),
                                child: const Text('Clear'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Text(
                              'Chroma Key (Color → Transparent)',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                            const Spacer(),
                            Switch(
                              value: ck.enabled,
                              onChanged: (v) => ctrl.updateOverlayChromaKey(
                                item.id,
                                ck.copyWith(enabled: v),
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          children: ckColors.map((c) {
                            final selected = ck.keyColorValue == c;
                            return GestureDetector(
                              onTap: () => ctrl.updateOverlayChromaKey(
                                item.id,
                                ck.copyWith(enabled: true, keyColorValue: c),
                              ),
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: Color(c),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: selected ? EditorTheme.accent : EditorTheme.border,
                                    width: selected ? 2.5 : 1,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        if (ck.enabled) ...[
                          Text(
                            'Tolerance: ${(ck.tolerance * 100).round()}%  •  Feather: ${(ck.feather * 100).round()}%',
                            style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
                          ),
                          Slider(
                            min: 0.05,
                            max: 0.95,
                            value: ck.tolerance.clamp(0.05, 0.95),
                            onChanged: (v) => ctrl.updateOverlayChromaKey(
                              item.id,
                              ck.copyWith(tolerance: v),
                            ),
                          ),
                          Slider(
                            min: 0.0,
                            max: 1.0,
                            value: ck.feather.clamp(0.0, 1.0),
                            onChanged: (v) => ctrl.updateOverlayChromaKey(
                              item.id,
                              ck.copyWith(feather: v),
                            ),
                          ),
                        ],
                      ],
                      Text(
                        'Volume: ${(item.volume * 100).round()}%',
                        style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                      ),
                      Slider(
                        min: 0.0,
                        max: 2.0,
                        value: item.isMuted ? 0.0 : item.volume.clamp(0.0, 2.0),
                        onChanged: (v) => ctrl.updateOverlayTrack(
                          item.copyWith(volume: v, isMuted: v <= 0.01),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppliedFxStrip(EditorController editor) {
    final clip = editor.selectedClip;
    if (clip == null) return const SizedBox.shrink();
    final adj = clip.adjustments;
    final dsp = clip.audioDsp;

    final chips = <Widget>[];
    void addChip(String label, Color color, VoidCallback onTap, VoidCallback onRemove) {
      chips.add(Padding(
        padding: const EdgeInsets.only(right: 6),
        child: InputChip(
          label: Text(label, style: const TextStyle(fontSize: 10.5)),
          backgroundColor: color.withValues(alpha: 0.18),
          side: BorderSide(color: color.withValues(alpha: 0.65)),
          visualDensity: VisualDensity.compact,
          onPressed: onTap,
          onDeleted: onRemove,
        ),
      ));
    }

    if (adj.filterPreset != 'none') {
      addChip('Filter: ${adj.filterPreset.toUpperCase()}', EditorTheme.accent,
          () => _showFilterSheet(editor), editor.resetSelectedClipFilter);
    }
    if (adj.gradientPreset != ColorGradientPreset.none) {
      addChip(adj.gradientPreset.label, const Color(0xFFEC4899),
          () => _showFilterSheet(editor), editor.resetSelectedClipGradient);
    }
    if ((clip.speed - 1.0).abs() > 0.01) {
      addChip('${clip.speed.toStringAsFixed(2)}x', const Color(0xFFF59E0B),
          () => _showSpeedSheet(editor), editor.resetSelectedClipSpeed);
    }
    if (clip.audioEffect != AudioEffectType.none) {
      addChip(clip.audioEffect.label, EditorTheme.secondary,
          () => _showAudioFxSheet(editor), editor.resetSelectedClipAudioFx);
    }
    if (clip.denoiseStrength > 0.01) {
      addChip('Denoise ${(clip.denoiseStrength * 100).round()}%', EditorTheme.success,
          () => _showAudioFxSheet(editor), editor.resetSelectedClipDenoise);
    }
    for (final tag in dsp.activeLabels()) {
      addChip(tag, const Color(0xFF06B6D4),
          () => _showAudioFxSheet(editor), editor.resetSelectedClipDsp);
    }
    if (clip.chromaKey.enabled) {
      addChip('Chroma Key', clip.chromaKey.keyColor,
          () => _showChromaKeySheet(editor), editor.resetSelectedClipChromaKey);
    }
    if (clip.transitionIn != TransitionType.none) {
      addChip(clip.transitionIn.label, const Color(0xFFA855F7),
          () => _showTransitionSheet(editor), editor.resetSelectedClipTransition);
    }

    if (chips.isEmpty) return const SizedBox.shrink();

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                'Clip ${editor.selectedClipIndex + 1} FX:',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: EditorTheme.textSecondary,
                ),
              ),
            ),
          ),
          ...chips,
        ],
      ),
    );
  }

  Future<void> _showMediaLibrarySheet(EditorController editor) async {
    final audioLabelCtrl = TextEditingController();
    final audioPathCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EditorTheme.surface,
      builder: (ctx) => Consumer<EditorController>(
        builder: (_, ctrl, __) {
          final items = ctrl.currentProject?.mediaLibrary ?? const [];
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.78,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Media Library & Import',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            icon: const Icon(Icons.video_library_rounded, size: 18),
                            label: const Text('Import Video'),
                            onPressed: () async {
                              try {
                                final picked = await MediaPickerService.pickVideoFile();
                                if (picked != null) {
                                  ctrl.addMediaLibraryItem(
                                    name: picked.name,
                                    type: OverlayTrackType.video,
                                    sourcePath: picked.path,
                                  );
                                }
                              } catch (_) {}
                            },
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.image_rounded, size: 18),
                            label: const Text('Import Image'),
                            onPressed: () async {
                              try {
                                final picked = await MediaPickerService.pickImageFile();
                                if (picked != null) {
                                  final bytes = picked.bytes;
                                  if (bytes != null) {
                                    ctrl.cacheMediaImageBytes(picked.path, bytes);
                                  }
                                  ctrl.addMediaLibraryItem(
                                    name: picked.name,
                                    type: OverlayTrackType.image,
                                    sourcePath: picked.path,
                                    durationMs: 5000,
                                  );
                                }
                              } catch (_) {}
                            },
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.audio_file_rounded, size: 18),
                            label: const Text('Import Audio'),
                            onPressed: () async {
                              final picked = await AudioPickerService.pickAudioFile();
                              if (picked != null) {
                                ctrl.addMediaLibraryItem(
                                  name: picked.name,
                                  type: OverlayTrackType.audio,
                                  sourcePath: picked.path,
                                  durationMs: picked.durationMs,
                                );
                              } else {
                                if (!ctx.mounted) return;
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Text('Audio file picker opened on Web. On Mobile/Desktop, paste an audio path or URL below and tap +.'),
                                    duration: Duration(seconds: 3),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: audioLabelCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Audio / BGM Name',
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: audioPathCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Path / URL (optional)',
                                isDense: true,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Save Audio to Library',
                            icon: const Icon(Icons.add_circle_rounded, color: Color(0xFF10B981)),
                            onPressed: () {
                              ctrl.addMediaLibraryItem(
                                name: audioLabelCtrl.text.isEmpty
                                    ? 'Custom Audio'
                                    : audioLabelCtrl.text,
                                type: OverlayTrackType.audio,
                                sourcePath: audioPathCtrl.text,
                                durationMs: 6000,
                              );
                              audioLabelCtrl.clear();
                              audioPathCtrl.clear();
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Target Track Layer (Drop onto V/A Line):',
                        style: TextStyle(fontSize: 11.5, color: EditorTheme.textSecondary),
                      ),
                      const SizedBox(height: 6),
                      StatefulBuilder(
                        builder: (_, setChipState) => Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            ChoiceChip(
                              label: const Text('Auto (New Track)'),
                              selected: _selectedTargetTrack == null,
                              onSelected: (_) {
                                setState(() => _selectedTargetTrack = null);
                                setChipState(() {});
                              },
                            ),
                            ...[0, 1, 2, 3, 4, 5].map((idx) => ChoiceChip(
                              label: Text('T${idx + 2}'),
                              selected: _selectedTargetTrack == idx,
                              onSelected: (_) {
                                setState(() => _selectedTargetTrack = idx);
                                setChipState(() {});
                              },
                            )),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Imported Bin (Auto creates a separate new track per item)',
                        style: TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                      ),
                      const SizedBox(height: 6),
                      if (items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'No imported media yet. Import a video or add an audio track above.',
                            style: TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                          ),
                        )
                      else
                        ...items.map((item) => Card(
                              color: EditorTheme.surfaceElevated,
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                dense: true,
                                leading: Icon(
                                  item.type == OverlayTrackType.video
                                      ? Icons.layers_rounded
                                      : Icons.music_note_rounded,
                                  color: item.type == OverlayTrackType.video
                                      ? const Color(0xFFA855F7)
                                      : const Color(0xFF10B981),
                                ),
                                title: Text(item.name, style: const TextStyle(fontSize: 13)),
                                subtitle: Text(
                                  '${item.type.label} • ${(item.durationMs / 1000).toStringAsFixed(1)}s',
                                  style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextButton(
                                      onPressed: () {
                                        ctrl.insertMediaItemToTimeline(item, targetTrackIndex: _selectedTargetTrack);
                                        Navigator.pop(ctx);
                                      },
                                      child: const Text('+ Timeline'),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 18),
                                      onPressed: () => ctrl.removeMediaLibraryItem(item.id),
                                    ),
                                  ],
                                ),
                              ),
                            )),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showMixerSheet(EditorController editor) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EditorTheme.surface,
      builder: (_) => Consumer<EditorController>(
        builder: (_, ctrl, __) {
          final p = ctrl.currentProject;
          if (p == null) return const SizedBox.shrink();
          final mainVol = p.clips.isEmpty ? 1.0 : p.clips.first.volume;
          final mainMuted = p.clips.isNotEmpty &&
              p.clips.every((c) => c.isMuted || c.isAudioDetached);

          // Group overlay tracks by (type, trackIndex)
          final videoLayers = p.overlayTracks
              .where((t) => t.type == OverlayTrackType.video)
              .map((t) => t.trackIndex)
              .toSet()
              .toList()
            ..sort();
          final audioLayers = p.overlayTracks
              .where((t) => t.type == OverlayTrackType.audio)
              .map((t) => t.trackIndex)
              .toSet()
              .toList()
            ..sort();

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.75,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Multi-Track Audio Mixer',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                          const Spacer(),
                          ActionChip(
                            avatar: const Icon(Icons.volume_down_rounded, size: 16),
                            label: const Text('Duck BGM 25%'),
                            onPressed: ctrl.matchBackgroundAudioVolume,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _MixerChannelRow(
                        badge: 'T1',
                        title: 'Main Video Track Audio',
                        color: EditorTheme.accent,
                        volume: mainVol,
                        isMuted: mainMuted,
                        onVolumeChanged: ctrl.setMainTrackVolume,
                        onToggleMute: ctrl.toggleMainTrackMute,
                      ),
                      ...videoLayers.map((idx) {
                        final sample = p.overlayTracks.firstWhere(
                          (t) => t.type == OverlayTrackType.video && t.trackIndex == idx,
                        );
                        return _MixerChannelRow(
                          badge: 'T${idx + 2}',
                          title: 'Track T${idx + 2} (Video/Audio)',
                          color: const Color(0xFFA855F7),
                          volume: sample.volume,
                          isMuted: sample.isMuted,
                          onVolumeChanged: (v) =>
                              ctrl.setTrackVolume(OverlayTrackType.video, idx, v),
                          onToggleMute: () =>
                              ctrl.toggleTrackMute(OverlayTrackType.video, idx),
                        );
                      }),
                      ...audioLayers.map((idx) {
                        final sample = p.overlayTracks.firstWhere(
                          (t) => t.type == OverlayTrackType.audio && t.trackIndex == idx,
                        );
                        return _MixerChannelRow(
                          badge: 'T${idx + 3}',
                          title: sample.detachedFromClipId != null
                              ? 'Detached Audio Track ${idx + 1}'
                              : 'Audio Layer ${idx + 1}',
                          color: const Color(0xFF10B981),
                          volume: sample.volume,
                          isMuted: sample.isMuted,
                          onVolumeChanged: (v) =>
                              ctrl.setTrackVolume(OverlayTrackType.audio, idx, v),
                          onToggleMute: () =>
                              ctrl.toggleTrackMute(OverlayTrackType.audio, idx),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showChromaKeySheet(EditorController editor) {
    const keyPalette = [
      (label: 'Green', value: 0xFF00FF00),
      (label: 'Blue', value: 0xFF0047FF),
      (label: 'Black', value: 0xFF000000),
      (label: 'White', value: 0xFFFFFFFF),
      (label: 'Cyan', value: 0xFF00E5FF),
      (label: 'Magenta', value: 0xFFFF00E5),
      (label: 'Yellow', value: 0xFFFFEA00),
    ];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EditorTheme.surface,
      builder: (_) => Consumer<EditorController>(
        builder: (_, ctrl, __) {
          final clip = ctrl.selectedClip;
          if (clip == null) return const SizedBox.shrink();
          final ck = clip.chromaKey;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Clip ${ctrl.selectedClipIndex + 1} Chroma Key (Color → Transparent)',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      Switch(
                        value: ck.enabled,
                        onChanged: (v) => ctrl.updateSelectedClipChromaKey(
                          ck.copyWith(enabled: v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Select Background Color to Remove',
                    style: TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: keyPalette.map((p) {
                      final selected = ck.keyColorValue == p.value;
                      return ChoiceChip(
                        avatar: CircleAvatar(backgroundColor: Color(p.value), radius: 8),
                        label: Text(p.label),
                        selected: selected,
                        onSelected: (_) => ctrl.updateSelectedClipChromaKey(
                          ck.copyWith(enabled: true, keyColorValue: p.value),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tolerance (Similarity): ${(ck.tolerance * 100).round()}%',
                    style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                  ),
                  Slider(
                    min: 0.05,
                    max: 0.95,
                    value: ck.tolerance.clamp(0.05, 0.95),
                    onChanged: (v) => ctrl.updateSelectedClipChromaKey(
                      ck.copyWith(enabled: true, tolerance: v),
                    ),
                  ),
                  Text(
                    'Edge Feather (Softness): ${(ck.feather * 100).round()}%',
                    style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                  ),
                  Slider(
                    min: 0.0,
                    max: 1.0,
                    value: ck.feather.clamp(0.0, 1.0),
                    onChanged: (v) => ctrl.updateSelectedClipChromaKey(
                      ck.copyWith(enabled: true, feather: v),
                    ),
                  ),
                  Text(
                    'Spill Reduction: ${(ck.spillReduction * 100).round()}%',
                    style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                  ),
                  Slider(
                    min: 0.0,
                    max: 1.0,
                    value: ck.spillReduction.clamp(0.0, 1.0),
                    onChanged: (v) => ctrl.updateSelectedClipChromaKey(
                      ck.copyWith(enabled: true, spillReduction: v),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showAddTextDialog(EditorController editor) async {
    final textCtrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: EditorTheme.surface,
        title: const Text('Add Text Overlay'),
        content: TextField(
          controller: textCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Enter caption or title...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, textCtrl.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (result != null && result.trim().isNotEmpty) {
      editor.addTextOverlay(result);
    }
  }

  void _handleSplit(EditorController editor) {
    editor.splitClipAtPlayhead();
  }

  void _handleDeleteSelected(EditorController editor) {
    if (editor.selectedOverlayId != null) {
      editor.deleteSelectedItem();
      return;
    }
    final deleted = editor.deleteSelectedClip();
    if (!deleted) return;
    final mapped = editor.mapTimelineToSource(editor.playheadMs);
    if (mapped != null) {
      _playingClipIndex = mapped.index;
      final vc = _videoController;
      if (vc != null && _isVideoReady) {
        _syncControllerToClip(vc, mapped.clip);
        _isSkippingGap = true;
        vc.seekTo(Duration(milliseconds: mapped.sourceMs)).whenComplete(() {
          _isSkippingGap = false;
        });
      }
    }
  }


  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _editorRef?.saveCurrentProjectNow(refreshList: true);
    }
  }

  Future<void> _saveAndExit() async {
    if (_isExiting) return;
    _isExiting = true;
    await _editorRef?.saveCurrentProjectNow(refreshList: true);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _toolbarScrollCtrl.dispose();
    for (final vc in _overlayVideoControllers.values) {
      vc.dispose();
    }
    _overlayVideoControllers.clear();
    _scrubResetTimer?.cancel();
    _timelineVerticalScrollCtrl.dispose();
    KeepAwakeService.setEnabled(false);
    super.dispose();
  }

  Color? _filterOverlayTint(ColorAdjustments adj) {
    switch (adj.filterPreset) {
      case 'vivid':
        return const Color(0xFFFF6D00).withValues(alpha: 0.12);
      case 'cinema':
        return const Color(0xFF004D40).withValues(alpha: 0.22);
      case 'mono':
        return const Color(0xFF808080).withValues(alpha: 0.48);
      case 'warm':
        return const Color(0xFFFFA726).withValues(alpha: 0.22);
      case 'cool':
        return const Color(0xFF29B6F6).withValues(alpha: 0.22);
      case 'vintage':
        return const Color(0xFF8D6E63).withValues(alpha: 0.28);
      case 'cyberpunk':
        return const Color(0xFFE040FB).withValues(alpha: 0.24);
      case 'dramatic':
        return const Color(0xFF000000).withValues(alpha: 0.26);
      case 'fade':
        return const Color(0xFFFFFFFF).withValues(alpha: 0.22);
      default:
        return null;
    }
  }

  Widget _buildPreviewCanvas(
    EditorController editor,
    VideoProject project,
    double aspectRatio,
  ) {
    final activeInfo = editor.activeClipAtPlayhead;
    final activeClip = activeInfo?.clip;
    final activeAdj = activeClip?.adjustments ?? const ColorAdjustments();

    // Compute smooth live transition progress (0.0 -> 1.0) at start of current clip
    double trProgress = 1.0;
    final trType = activeClip?.transitionIn ?? TransitionType.none;
    if (activeInfo != null &&
        trType != TransitionType.none &&
        activeClip!.transitionDurationMs > 0 &&
        activeInfo.offsetMs < activeClip.transitionDurationMs) {
      final linear =
          (activeInfo.offsetMs / activeClip.transitionDurationMs).clamp(0.0, 1.0);
      trProgress = Curves.easeOutCubic.transform(linear);
    }

    // Build constant-structure Transform matrix so VideoPlayer PlatformView NEVER
    // unmounts/remounts or pauses in Chrome when hitting a transition seam!
    final Matrix4 trMatrix = Matrix4.identity();
    if (trType != TransitionType.none && trProgress < 1.0) {
      switch (trType) {
        case TransitionType.slideLeft:
          trMatrix.translateByDouble((1.0 - trProgress) * 180.0, 0.0, 0.0, 1.0);
        case TransitionType.slideRight:
          trMatrix.translateByDouble(-(1.0 - trProgress) * 180.0, 0.0, 0.0, 1.0);
        case TransitionType.zoomIn:
          final s = 0.80 + (0.20 * trProgress);
          trMatrix.scaleByDouble(s, s, 1.0, 1.0);
        default:
          break;
      }
    }

    final double fadeOverlayAlpha =
        (trType == TransitionType.fade && trProgress < 1.0)
            ? (1.0 - trProgress).clamp(0.0, 0.95)
            : 0.0;
    final double flashOverlayAlpha =
        (trType == TransitionType.flashWhite && trProgress < 1.0)
            ? (1.0 - trProgress).clamp(0.0, 0.92)
            : 0.0;
    final double wipeCoverage =
        (trType == TransitionType.wipe && trProgress < 1.0)
            ? (1.0 - trProgress).clamp(0.0, 1.0)
            : 0.0;

    final tint = _filterOverlayTint(activeAdj);
    final double brightnessOverlayAlpha = activeAdj.brightness.abs().clamp(0.0, 0.5) * 0.65;
    final Color brightnessOverlayColor = activeAdj.brightness >= 0
        ? Colors.white.withValues(alpha: brightnessOverlayAlpha)
        : Colors.black.withValues(alpha: brightnessOverlayAlpha);

    final activeOverlays = project.overlays.where(
      (o) =>
          editor.playheadMs >= o.startTimeMs &&
          editor.playheadMs <= o.endTimeMs,
    );

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: ClipRect(
              child: Transform(
                alignment: Alignment.center,
                transform: trMatrix,
                child: LayoutBuilder(
                  builder: (context, canvasBox) => Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(color: Colors.black),
                    // VideoPlayer ALWAYS stays mounted at the exact same widget slot
                    ColorFiltered(
                      colorFilter: ColorFilter.matrix(activeAdj.toColorMatrix()),
                      child: _isVideoReady && _videoController != null
                          ? FittedBox(
                              fit: BoxFit.cover,
                              child: SizedBox(
                                width: _videoController!.value.size.width > 0
                                    ? _videoController!.value.size.width
                                    : 1280,
                                height: _videoController!.value.size.height > 0
                                    ? _videoController!.value.size.height
                                    : 720,
                                child: VideoPlayer(_videoController!),
                              ),
                            )
                          : const Center(
                              child: Icon(
                                Icons.play_circle_outline,
                                size: 54,
                                color: EditorTheme.textSecondary,
                              ),
                            ),
                    ),
                    // Cross-platform color filter tint overlay (ensures instant visibility on Chrome Web too)
                    IgnorePointer(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 90),
                        color: tint ?? Colors.transparent,
                      ),
                    ),
                    // Cross-platform brightness overlay
                    IgnorePointer(
                      child: Container(color: brightnessOverlayColor),
                    ),
                    // Per-clip color gradient overlay
                    IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: activeAdj.gradientPreset != ColorGradientPreset.none
                              ? LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: activeAdj.gradientPreset.colors
                                      .map((c) => c.withValues(alpha: activeAdj.gradientOpacity))
                                      .toList(),
                                )
                              : null,
                        ),
                      ),
                    ),
                    // Fade-in transition curtain (never unmounts VideoPlayer!)
                    IgnorePointer(
                      child: Container(
                        color: Colors.black.withValues(alpha: fadeOverlayAlpha),
                      ),
                    ),
                    // Flash-white transition overlay
                    IgnorePointer(
                      child: Container(
                        color: Colors.white.withValues(alpha: flashOverlayAlpha),
                      ),
                    ),
                    // Wipe shutter overlay
                    IgnorePointer(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FractionallySizedBox(
                          widthFactor: wipeCoverage,
                          heightFactor: 1.0,
                          child: Container(color: Colors.black),
                        ),
                      ),
                    ),
                    // Active Overlay Video (PiP) tracks
                    ...(project.overlayTracks
                        .where((t) =>
                            (t.type == OverlayTrackType.video || t.type == OverlayTrackType.image) &&
                            !editor.isTrackHidden(t.trackIndex + 2) &&
                            editor.playheadMs >= t.startTimeMs &&
                            editor.playheadMs <= t.endTimeMs)
                        .toList()
                          ..sort((a, b) => a.trackIndex.compareTo(b.trackIndex)))
                        .map(
                          (item) {
                            final pose = item.sampleAt(editor.playheadMs);
                            final clampedScale = pose.scale.clamp(0.15, 4.0);
                            double ovTrP = 1.0;
                            if (item.transitionIn != TransitionType.none &&
                                item.transitionDurationMs > 0) {
                              final off = editor.playheadMs - item.startTimeMs;
                              if (off >= 0 && off < item.transitionDurationMs) {
                                ovTrP = Curves.easeOutCubic.transform(
                                  (off / item.transitionDurationMs).clamp(0.0, 1.0),
                                );
                              }
                            }
                            final effScale = item.transitionIn == TransitionType.zoomIn && ovTrP < 1.0
                                ? clampedScale * (0.75 + 0.25 * ovTrP)
                                : clampedScale;
                            final layerW = canvasBox.maxWidth * effScale;
                            final layerH = canvasBox.maxHeight * effScale;
                            final trDx = ovTrP < 1.0
                                ? (item.transitionIn == TransitionType.slideLeft
                                    ? (1.0 - ovTrP) * 160.0
                                    : item.transitionIn == TransitionType.slideRight
                                        ? -(1.0 - ovTrP) * 160.0
                                        : 0.0)
                                : 0.0;
                            final layerLeft = (canvasBox.maxWidth * pose.x) - (layerW / 2) + trDx;
                            final layerTop = (canvasBox.maxHeight * pose.y) - (layerH / 2);
                            final isFullOrZoomed = clampedScale >= 0.98;
                            return Positioned(
                              left: layerLeft,
                              top: layerTop,
                              width: layerW,
                              height: layerH,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  editor.selectOverlayTrack(item.id);
                                  _showEditOverlayTrackSheet(editor, item);
                                },
                                onPanUpdate: (d) {
                                  if (editor.isOverlayTrackLocked(item)) return;
                                  final denomW = canvasBox.maxWidth > 1 ? canvasBox.maxWidth : 280.0;
                                  final denomH = canvasBox.maxHeight > 1 ? canvasBox.maxHeight : 360.0;
                                  // Allow wide off-screen panning so >100% zoomed layers can frame any exact area
                                  final nx = (item.xRatio + d.delta.dx / denomW).clamp(-2.0, 3.0);
                                  final ny = (item.yRatio + d.delta.dy / denomH).clamp(-2.0, 3.0);
                                  editor.updateOverlayTrack(item.copyWith(xRatio: nx, yRatio: ny));
                                },
                                child: Opacity(
                                  opacity: () {
                                    double op = pose.opacity.clamp(0.1, 1.0);
                                    if (item.transitionIn != TransitionType.none &&
                                        item.transitionDurationMs > 0) {
                                      final off = editor.playheadMs - item.startTimeMs;
                                      if (off >= 0 && off < item.transitionDurationMs) {
                                        final t = Curves.easeOutCubic.transform(
                                          (off / item.transitionDurationMs).clamp(0.0, 1.0),
                                        );
                                        if (item.transitionIn == TransitionType.fade) {
                                          op *= t;
                                        }
                                      }
                                    }
                                    return op.clamp(0.0, 1.0);
                                  }(),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: (item.chromaKey.enabled ||
                                              item.type == OverlayTrackType.image)
                                          ? Colors.transparent
                                          : Colors.black.withValues(alpha: 0.88),
                                      borderRadius: isFullOrZoomed
                                          ? BorderRadius.zero
                                          : BorderRadius.circular(8),
                                      border: clampedScale > 1.02
                                          ? Border.all(
                                              color: const Color(0x66FFFFFF),
                                              width: 0.75,
                                            )
                                          : isFullOrZoomed
                                              ? null
                                              : Border.all(
                                                  color: item.chromaKey.enabled
                                                      ? item.chromaKey.keyColor
                                                      : const Color(0xFF0D9488),
                                                  width: 1.5,
                                                ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: isFullOrZoomed
                                          ? BorderRadius.zero
                                          : BorderRadius.circular(7.0),
                                      child: ColorFiltered(
                                        colorFilter: _buildColorFilter(item.adjustments),
                                        child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          if (_overlayVideoControllers[item.id] != null &&
                                              _overlayVideoControllers[item.id]!.value.isInitialized)
                                            FittedBox(
                                              fit: BoxFit.cover,
                                              child: SizedBox(
                                                width: _overlayVideoControllers[item.id]!.value.size.width > 0
                                                    ? _overlayVideoControllers[item.id]!.value.size.width
                                                    : 320,
                                                height: _overlayVideoControllers[item.id]!.value.size.height > 0
                                                    ? _overlayVideoControllers[item.id]!.value.size.height
                                                    : 180,
                                                child: VideoPlayer(_overlayVideoControllers[item.id]!),
                                              ),
                                            )
                                          else if (editor.overlayThumbnails[item.id]?.isNotEmpty ?? false)
                                            Image.memory(
                                              editor.overlayThumbnails[item.id]!.first,
                                              fit: item.type == OverlayTrackType.image
                                                  ? BoxFit.contain
                                                  : BoxFit.cover,
                                              gaplessPlayback: true,
                                            )
                                          else if (item.type == OverlayTrackType.image &&
                                              item.sourcePath.isNotEmpty)
                                            Image.network(
                                              item.sourcePath,
                                              fit: BoxFit.contain,
                                              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                            ),
                                          if (item.chromaKey.enabled)
                                            Positioned(
                                              top: 3,
                                              left: 4,
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                                decoration: BoxDecoration(
                                                  color: Colors.black54,
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: const Text(
                                                  'CK',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 8.5,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          Positioned(
                                            right: 2,
                                            bottom: 2,
                                            child: GestureDetector(
                                              onPanUpdate: (d) {
                                                final nextScale = (item.scale + d.delta.dx / 220).clamp(0.15, 4.0);
                                                editor.updateOverlayTrack(item.copyWith(scale: nextScale));
                                              },
                                              child: Container(
                                                width: 16,
                                                height: 16,
                                                decoration: BoxDecoration(
                                                  color: EditorTheme.accent.withValues(alpha: 0.85),
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: const Icon(
                                                  Icons.open_in_full_rounded,
                                                  size: 10,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          ),
                                          if (_overlayVideoControllers[item.id] == null &&
                                              (editor.overlayThumbnails[item.id]?.isEmpty ?? true))
                                            Center(
                                              child: Text(
                                                '${item.chromaKey.enabled ? "[CK] " : ""}${item.label}',
                                                textAlign: TextAlign.center,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    // Draggable & Editable Text overlays
                    ...activeOverlays.map(
                      (overlay) => Align(
                        alignment: Alignment(
                          overlay.xRatio * 2 - 1,
                          overlay.yRatio * 2 - 1,
                        ),
                        child: GestureDetector(
                          onTap: () => _showEditTextOverlaySheet(editor, overlay),
                          onPanUpdate: (d) {
                            final nx = (overlay.xRatio + d.delta.dx / 280).clamp(0.05, 0.95);
                            final ny = (overlay.yRatio + d.delta.dy / 360).clamp(0.05, 0.95);
                            editor.updateTextOverlay(overlay.copyWith(xRatio: nx, yRatio: ny));
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFF59E0B).withValues(alpha: 0.65),
                              ),
                            ),
                            child: Text(
                              overlay.text,
                              style: TextStyle(
                                color: overlay.color,
                                fontSize: overlay.fontSize,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }


  Widget _buildBackgroundExportBanner(EditorController editor) {
    final pct = (editor.exportProgress * 100).round().clamp(0, 100);
    return Material(
      color: EditorTheme.accentSoft,
      child: InkWell(
        onTap: () => _openExportSheet(editor),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: EditorTheme.accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Exporting in background • $pct% (tap to view)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: EditorTheme.textPrimary,
                  ),
                ),
              ),
              const Icon(Icons.open_in_new_rounded, size: 15, color: EditorTheme.accent),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlaybackBar(EditorController editor) {
    final totalMs = editor.currentProject?.totalDurationMs ?? 0;
    const frameStepMs = 33; // ~1 frame at 30fps
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Go to First',
                visualDensity: VisualDensity.compact,
                onPressed: () => _seekTo(editor, 0),
                icon: const Icon(Icons.first_page_rounded, size: 22),
              ),
              IconButton(
                tooltip: 'Back 5s',
                visualDensity: VisualDensity.compact,
                onPressed: () => _seekTo(editor, editor.playheadMs - 5000),
                icon: const Icon(Icons.replay_5_rounded, size: 22),
              ),
              Tooltip(
                message: 'Back 2s',
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _seekTo(editor, editor.playheadMs - 2000),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    child: Text(
                      '-2s',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: EditorTheme.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Previous 1 Frame',
                visualDensity: VisualDensity.compact,
                onPressed: () => _seekTo(editor, editor.playheadMs - frameStepMs),
                icon: const Icon(Icons.skip_previous_rounded, size: 22),
              ),
              const SizedBox(width: 6),
              FloatingActionButton.small(
                backgroundColor: EditorTheme.accent,
                foregroundColor: Colors.white,
                tooltip: editor.isPlaying ? 'Pause' : 'Play',
                onPressed: () => _togglePlayPause(editor),
                child: Icon(
                  editor.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Next 1 Frame',
                visualDensity: VisualDensity.compact,
                onPressed: () => _seekTo(editor, editor.playheadMs + frameStepMs),
                icon: const Icon(Icons.skip_next_rounded, size: 22),
              ),
              Tooltip(
                message: 'Forward 2s',
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _seekTo(editor, editor.playheadMs + 2000),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    child: Text(
                      '+2s',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: EditorTheme.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Forward 5s',
                visualDensity: VisualDensity.compact,
                onPressed: () => _seekTo(editor, editor.playheadMs + 5000),
                icon: const Icon(Icons.forward_5_rounded, size: 22),
              ),
              IconButton(
                tooltip: 'Go to Last',
                visualDensity: VisualDensity.compact,
                onPressed: () => _seekTo(editor, totalMs),
                icon: const Icon(Icons.last_page_rounded, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(EditorController editor, {bool isGrid = false}) {
    final items = [
      _ToolButton(
        icon: Icons.content_cut_rounded,
        label: 'Split',
        onTap: () => _handleSplit(editor),
      ),
      _ToolButton(
        icon: Icons.delete_outline_rounded,
        label: 'Delete',
        onTap: () => _handleDeleteSelected(editor),
      ),
      _ToolButton(
        icon: Icons.speed_rounded,
        label: 'Speed',
        onTap: () => _showSpeedSheet(editor),
      ),
      _ToolButton(
        icon: Icons.text_fields_rounded,
        label: 'Text',
        onTap: () => _showAddTextDialog(editor),
      ),
      _ToolButton(
        icon: Icons.auto_awesome_rounded,
        label: 'Filter',
        onTap: () => _showFilterSheet(editor),
      ),
      _ToolButton(
        icon: Icons.graphic_eq_rounded,
        label: 'Audio FX',
        onTap: () => _showAudioFxSheet(editor),
      ),
      _ToolButton(
        icon: Icons.tune_rounded,
        label: 'FX List',
        onTap: () => _showAppliedFxSheet(editor),
      ),
      _ToolButton(
        icon: Icons.perm_media_rounded,
        label: 'Media',
        onTap: () => _showMediaLibrarySheet(editor),
      ),
      _ToolButton(
        icon: Icons.filter_center_focus_rounded,
        label: 'Chroma',
        onTap: () => _showChromaKeySheet(editor),
      ),
      _ToolButton(
        icon: (editor.selectedClip?.isAudioDetached ?? false)
            ? Icons.link_rounded
            : Icons.link_off_rounded,
        label: (editor.selectedClip?.isAudioDetached ?? false)
            ? 'Attach'
            : 'Detach',
        onTap: () {
          if (editor.selectedClip?.isAudioDetached ?? false) {
            editor.attachAudioToSelectedClip();
          } else {
            editor.detachAudioFromSelectedClip();
          }
        },
      ),
      _ToolButton(
        icon: Icons.tune_rounded,
        label: 'Mixer',
        onTap: () => _showMixerSheet(editor),
      ),
      _ToolButton(
        icon: Icons.compare_arrows_rounded,
        label: 'Transition',
        onTap: () => _showTransitionSheet(editor),
      ),
      _ToolButton(
        icon: Icons.bookmark_add_outlined,
        label: 'Marker',
        onTap: editor.addMarkerAtPlayhead,
      ),
      _ToolButton(
        icon: Icons.aspect_ratio_rounded,
        label: 'Canvas',
        onTap: () => _showRatioSheet(editor),
      ),
      _ToolButton(
        icon: (editor.selectedClip?.isMuted ?? false)
            ? Icons.volume_off_rounded
            : Icons.volume_up_rounded,
        label: (editor.selectedClip?.isMuted ?? false) ? 'Unmute' : 'Mute',
        onTap: () {
          editor.toggleMuteSelectedClip();
          final vc = _videoController;
          final clip = editor.selectedClip;
          final p = editor.currentProject;
          if (vc != null && clip != null) {
            _syncControllerToClip(vc, clip, project: p, playheadMs: editor.playheadMs);
          }
        },
      ),
    ];

    return Container(
      height: isGrid ? 72 : 76,
      decoration: BoxDecoration(
        color: EditorTheme.bgDark,
        borderRadius: isGrid ? BorderRadius.circular(10) : BorderRadius.zero,
      ),
      child: Scrollbar(
        controller: _toolbarScrollCtrl,
        thumbVisibility: true,
        trackVisibility: true,
        thickness: 4,
        radius: const Radius.circular(4),
        child: ListView(
          controller: _toolbarScrollCtrl,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          children: items,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editor = context.watch<EditorController>();
    _editorRef = editor;
    final project = editor.currentProject;

    if (project != null) {
      _ensureOverlayVideoControllers(project);
    }
    if (project == null) {
      return const Scaffold(
        body: Center(child: Text('No active project')),
      );
    }

    final aspectRatio = project.aspectRatio.value ??
        (_isVideoReady ? _videoController!.value.aspectRatio : 9 / 16);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.delete): () =>
            _handleDeleteSelected(editor),
        const SingleActivator(LogicalKeyboardKey.backspace): () =>
            _handleDeleteSelected(editor),
        const SingleActivator(LogicalKeyboardKey.space): () =>
            _togglePlayPause(editor),
        const SingleActivator(LogicalKeyboardKey.keyS): () =>
            _handleSplit(editor),
        const SingleActivator(LogicalKeyboardKey.keyB, control: true): () =>
            _handleSplit(editor),
        const SingleActivator(LogicalKeyboardKey.keyB, meta: true): () =>
            _handleSplit(editor),
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
            editor.undo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): editor.undo,
        const SingleActivator(LogicalKeyboardKey.keyZ,
            control: true, shift: true): editor.redo,
        const SingleActivator(LogicalKeyboardKey.keyZ,
            meta: true, shift: true): editor.redo,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true):
            editor.redo,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
      appBar: AppBar(
        title: Text(
          project.name,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'Undo',
            onPressed: editor.canUndo ? editor.undo : null,
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'Redo',
            onPressed: editor.canRedo ? editor.redo : null,
            icon: const Icon(Icons.redo_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10, left: 4),
            child: FilledButton(
              onPressed: () => _openExportSheet(editor),
              style: FilledButton.styleFrom(
                backgroundColor: EditorTheme.accent,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: const Text('Export'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const BackgroundExportBar(),
          Expanded(
            child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;

          final timeline = TimelineStrip(
            clips: project.clips,
            selectedClipIndex: editor.selectedClipIndex,
            playheadMs: editor.playheadMs,
            totalDurationMs: project.totalDurationMs,
            timelineZoom: editor.timelineZoom,
            thumbnails: editor.thumbnails,
            audioWaveform: editor.audioWaveform,
            canDeleteSelected: editor.canDeleteSelectedClip,
            onClipSelected: editor.selectClip,
            onSeek: (ms) => _seekTo(editor, ms),
            onZoomIn: editor.zoomTimelineIn,
            onZoomOut: editor.zoomTimelineOut,
            onFitZoom: editor.fitTimeline,
            onTrimDelta: ({int startDeltaMs = 0, int endDeltaMs = 0}) =>
                editor.trimSelectedClipByDelta(
              startDeltaMs: startDeltaMs,
              endDeltaMs: endDeltaMs,
            ),
            onSplitAtPlayhead: () => _handleSplit(editor),
            onDeleteSelected: () => _handleDeleteSelected(editor),
            onDropTransition: (clipIndex, type) =>
                editor.applyTransitionToClip(clipIndex, type),
            textOverlays: project.overlays,
            overlayTracks: project.overlayTracks,
            videoTrackHeight: editor.videoTrackHeight,
            audioTrackHeight: editor.audioTrackHeight,
            overlayTrackHeight: editor.overlayTrackHeight,
            textTrackHeight: editor.textTrackHeight,
            onTextOverlayTap: (ov) => _showEditTextOverlaySheet(editor, ov),
            onTextOverlayShift: editor.shiftTextOverlay,
            onTextOverlayTrim: editor.trimTextOverlay,
            onOverlayTrackTap: (tr) => _showEditOverlayTrackSheet(editor, tr),
            onOverlayTrackShift: editor.shiftOverlayTrack,
            onOverlayTrackTrim: editor.trimOverlayTrack,
            onResizeVideoTrack: editor.resizeVideoTrackHeight,
            onResizeAudioTrack: editor.resizeAudioTrackHeight,
            onResizeOverlayTrack: editor.resizeOverlayTrackHeight,
            onResizeTextTrack: editor.resizeTextTrackHeight,
            onMatchBgmVolume: () => editor.matchBackgroundAudioVolume(),
            overlayThumbnails: editor.overlayThumbnails,
            overlayWaveforms: editor.overlayWaveforms,
            lockedTracks: {
              for (int i = 1; i <= 7; i++)
                if (editor.isTrackLocked(i)) i,
            },
            hiddenTracks: {
              for (int i = 1; i <= 7; i++)
                if (editor.isTrackHidden(i)) i,
            },
            onToggleTrackLock: editor.toggleTrackLock,
            onToggleTrackVisibility: editor.toggleTrackVisibility,
            onOpenTrackFx: () => _showAudioFxSheet(editor),
            onSwapTrackLayers: editor.swapTrackLayers,
            markersMs: project.markersMs,
            onAddMarker: editor.addMarkerAtPlayhead,
            onRemoveMarker: editor.removeMarkerAt,
            selectedOverlayId: editor.selectedOverlayId,
          );

          if (isWide) {
            return Row(
              children: [
                Expanded(
                  flex: 6,
                  child: Column(
                    children: [
                      Expanded(
                        child: _buildPreviewCanvas(editor, project, aspectRatio),
                      ),
                      _buildPlaybackBar(editor),
                    ],
                  ),
                ),
                Container(width: 1, color: EditorTheme.border),
                Expanded(
                  flex: 4,
                  child: Container(
                    color: EditorTheme.surface,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Editing Tools',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: EditorTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildToolbar(editor, isGrid: true),
                        const SizedBox(height: 20),
                        const Text(
                          'Timeline',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: EditorTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildAppliedFxStrip(editor),
                        Expanded(
                          child: Scrollbar(
                            controller: _timelineVerticalScrollCtrl,
                            thumbVisibility: true,
                            trackVisibility: true,
                            thickness: 5,
                            radius: const Radius.circular(4),
                            child: SingleChildScrollView(
                              controller: _timelineVerticalScrollCtrl,
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(right: 6, bottom: 12),
                              child: timeline,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _openExportSheet(editor),
                            icon: const Icon(Icons.download_rounded),
                            label: const Text('Export 240p → 4K'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }

          return SafeArea(
            top: false,
            left: true,
            right: true,
            bottom: true,
            child: Column(
              children: [
                Expanded(
                  flex: 5,
                  child: _buildPreviewCanvas(editor, project, aspectRatio),
                ),
                _buildPlaybackBar(editor),
                _buildToolbar(editor),
                _buildAppliedFxStrip(editor),
                Expanded(
                  flex: 4,
                  child: Scrollbar(
                    controller: _timelineVerticalScrollCtrl,
                    thumbVisibility: true,
                    trackVisibility: true,
                    thickness: 5,
                    radius: const Radius.circular(4),
                    child: SingleChildScrollView(
                      controller: _timelineVerticalScrollCtrl,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(right: 4, bottom: 16),
                      child: timeline,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
          ),
        ],
      ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 72,
        height: 64,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: EditorTheme.textPrimary, size: 22),
            const SizedBox(height: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: EditorTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EqBandSlider extends StatelessWidget {
  const _EqBandSlider({
    required this.label,
    required this.db,
    required this.onChanged,
  });

  final String label;
  final double db;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final sign = db >= 0 ? '+' : '';
    return Row(
      children: [
        SizedBox(
          width: 48,
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
          ),
        ),
        Expanded(
          child: Slider(
            min: -12.0,
            max: 12.0,
            value: db.clamp(-12.0, 12.0),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 46,
          child: Text(
            '$sign${db.toStringAsFixed(1)}dB',
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _AppliedFxRow extends StatelessWidget {
  const _AppliedFxRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onEdit,
    required this.onRemove,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: EditorTheme.surfaceElevated,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        leading: Icon(icon, size: 20, color: EditorTheme.accent),
        title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary)),
        onTap: onEdit,
        trailing: IconButton(
          icon: const Icon(Icons.close_rounded, size: 18),
          tooltip: 'Remove effect',
          onPressed: onRemove,
        ),
      ),
    );
  }
}

class _MixerChannelRow extends StatelessWidget {
  const _MixerChannelRow({
    required this.badge,
    required this.title,
    required this.color,
    required this.volume,
    required this.isMuted,
    required this.onVolumeChanged,
    required this.onToggleMute,
  });

  final String badge;
  final String title;
  final Color color;
  final double volume;
  final bool isMuted;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onToggleMute;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: EditorTheme.surfaceElevated,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: color),
              ),
              child: Text(
                badge,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$title  •  ${isMuted ? "MUTED" : "${(volume * 100).round()}%"}',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                  Slider(
                    min: 0.0,
                    max: 2.0,
                    value: isMuted ? 0.0 : volume.clamp(0.0, 2.0),
                    activeColor: color,
                    onChanged: onVolumeChanged,
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(
                isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: isMuted ? Colors.redAccent : color,
                size: 20,
              ),
              onPressed: onToggleMute,
            ),
          ],
        ),
      ),
    );
  }
}
