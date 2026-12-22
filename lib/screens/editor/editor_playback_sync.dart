part of '../editor_screen.dart';

extension _EditorPlaybackSyncExt on _EditorScreenState {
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
        _updateState(() {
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
        AudioEffectType.male => 1.08,
        AudioEffectType.female => 1.02,
        AudioEffectType.baby => 0.96,
        AudioEffectType.helium => 0.90,
        AudioEffectType.robot => 0.88,
        AudioEffectType.alien => 0.92,
        AudioEffectType.monster => 1.14,
        AudioEffectType.cave => 0.94,
      };
      final effVol = (targetVol * fxMult).clamp(0.0, 1.0);
      if ((vc.value.volume - effVol).abs() > 0.02) {
        vc.setVolume(effVol);
      }
      final effSpeed = _resolveEffectiveSpeed(
        baseSpeed: item.speed,
        effect: item.audioEffect,
        pitchSemitones: 0.0,
      );
      if ((vc.value.playbackSpeed - effSpeed).abs() > 0.01) {
        vc.setPlaybackSpeed(effSpeed);
      }
      final localMs = (item.sourceStartMs + (playhead - item.startTimeMs))
          .clamp(0, vc.value.duration.inMilliseconds);
      final drift = (vc.value.position.inMilliseconds - localMs).abs();
      final now = DateTime.now();
      final lastSeek = _lastOverlaySeekAt[item.id] ?? DateTime.fromMillisecondsSinceEpoch(0);
      final canSeek = !_overlaySeeking.contains(item.id) &&
          (forceSeek
              ? now.difference(lastSeek).inMilliseconds > 85
              : now.difference(lastSeek).inMilliseconds > 320);
      if (canSeek && (forceSeek ? drift > 45 : drift > 550)) {
        _overlaySeeking.add(item.id);
        _lastOverlaySeekAt[item.id] = now;
        vc.seekTo(Duration(milliseconds: localMs)).whenComplete(() {
          _overlaySeeking.remove(item.id);
        });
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
      case 'mono':
        sat = 0.0;
      case 'sepia':
        sat = 0.25;
        rMult = 1.24;
        gMult = 1.08;
        bMult = 0.72;
      case 'cyberpunk':
        sat = (sat * 1.35).clamp(0.0, 2.5);
        rMult = 1.18;
        gMult = 0.88;
        bMult = 1.28;
      case 'fade':
        sat = (sat * 0.75).clamp(0.0, 2.5);
        rMult = 1.04;
        gMult = 1.03;
        bMult = 1.05;
      case 'keep_red':
        // True luminance-preserving Red isolation matrix
        return const ColorFilter.matrix(<double>[
          1.35, -0.18, -0.18, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      case 'keep_green':
        // True luminance-preserving Green isolation matrix
        return const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0,
          -0.18, 1.35, -0.18, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      case 'keep_blue':
        // True luminance-preserving Blue isolation matrix
        return const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          -0.18, -0.18, 1.35, 0, 0,
          0, 0, 0, 1, 0,
        ]);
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
      case AudioEffectType.male:
        mult = 1.08;
      case AudioEffectType.female:
        mult = 1.02;
      case AudioEffectType.baby:
        mult = 0.96;
      case AudioEffectType.helium:
        mult = 0.90;
      case AudioEffectType.robot:
        mult = 0.88;
      case AudioEffectType.alien:
        mult = 0.92;
      case AudioEffectType.monster:
        mult = 1.14;
      case AudioEffectType.cave:
        mult = 0.94;
    }
    return (clip.volume * mult).clamp(0.0, 1.0);
  }

  // Speed MUST remain strictly governed by the user's Speed slider (clip.speed).
  // Pitch shifting and voice presets are now applied via speed-independent Web Audio DSP.
  double _resolveEffectiveSpeed({
    required double baseSpeed,
    required AudioEffectType effect,
    required double pitchSemitones,
  }) {
    return baseSpeed.clamp(0.25, 4.0);
  }

  double _resolveEffectivePitchSemitones(VideoClip clip) {
    if (clip.audioDsp.pitchSemitones.abs() > 0.1) {
      return clip.audioDsp.pitchSemitones.clamp(-12.0, 12.0);
    }
    return switch (clip.audioEffect) {
      AudioEffectType.male => -4.0,
      AudioEffectType.monster => -8.5,
      AudioEffectType.cave => -1.0,
      AudioEffectType.robot => -1.0,
      AudioEffectType.alien => 3.0,
      AudioEffectType.female => 4.5,
      AudioEffectType.baby => 6.5,
      AudioEffectType.chipmunk => 7.5,
      AudioEffectType.helium => 10.5,
      _ => 0.0,
    };
  }

  double _effectiveClipSpeed(VideoClip clip) {
    return _resolveEffectiveSpeed(
      baseSpeed: clip.speed,
      effect: clip.audioEffect,
      pitchSemitones: clip.audioDsp.pitchSemitones,
    );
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
    // Apply Audio DSP only when clip/effect/DSP actually changes (avoids per-frame overhead on mobile)
    final effPitch = _resolveEffectivePitchSemitones(clip);
    final d = clip.audioDsp;
    final dspKey = '${clip.id}|${clip.audioEffect.name}|${effPitch.toStringAsFixed(2)}|'
        '${d.eqPreset}|${d.eq60Hz.toStringAsFixed(1)}|${d.eq230Hz.toStringAsFixed(1)}|'
        '${d.eq910Hz.toStringAsFixed(1)}|${d.eq3600Hz.toStringAsFixed(1)}|${d.eq14000Hz.toStringAsFixed(1)}|'
        '${d.reverbMix.toStringAsFixed(2)}|${d.reverbRoomSize.toStringAsFixed(2)}|${d.reverbDamping.toStringAsFixed(2)}|'
        '${d.echoMix.toStringAsFixed(2)}|${d.echoDelayMs}|${d.echoFeedback.toStringAsFixed(2)}|'
        '${d.compressorThresholdDb.toStringAsFixed(1)}|${d.compressorRatio.toStringAsFixed(2)}|'
        '${d.noiseGateDb.toStringAsFixed(1)}|${d.modulationMix.toStringAsFixed(2)}';
    if (dspKey != _lastDspSyncKey) {
      _lastDspSyncKey = dspKey;
      WebAudioDspService.apply(
        dsp: clip.audioDsp,
        effectivePitchSemitones: effPitch,
      );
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



  Future<void> _relinkMissingVideo(EditorController editor) async {
    final oldPath = _missingMediaPath ??
        (editor.currentProject?.clips.isNotEmpty == true
            ? editor.currentProject!.clips.first.sourcePath
            : '');
    final picked = await MediaPickerService.pickVideoFile();
    if (picked == null || picked.path.isEmpty) return;

    await editor.relinkMediaPath(oldPath, picked.path);
    await _initVideoPlayer(picked.path);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Media relinked & project reactivated!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _initVideoPlayer(String path) async {
    _loadedPath = path;
    final old = _videoController;
    _videoController = null;
    _isVideoReady = false;
    if (old != null) {
      await old.dispose();
    }

    final controller = createPlatformVideoController(path);
    if (controller == null) {
      if (mounted) {
        _updateState(() {
          _isVideoReady = false;
          _hasMissingMedia = true;
          _missingMediaPath = path;
        });
      }
      return;
    }

    try {
      await controller.initialize();
      if (mounted) {
        context.read<EditorController>().syncActualVideoDuration(
          controller.value.duration.inMilliseconds,
          sourcePath: path,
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
          editor.setPlayhead(next.nextTimelineMs);

          // If the next T1 clip comes from a DIFFERENT video file, switch the player source!
          if (nextClip.sourcePath != _loadedPath && nextClip.sourcePath.isNotEmpty) {
            _isSkippingGap = true;
            controller.pause();
            _switchToClipSource(
              editor,
              nextClip,
              next.nextSourceMs,
              resumePlay: true,
            );
            return;
          }

          _syncControllerToClip(controller, nextClip, project: project, playheadMs: next.nextTimelineMs);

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
        editor.setPlayhead(timelineMs, throttle: true);
        _syncControllerToClip(controller, currentClip, project: project, playheadMs: timelineMs);
        _syncOverlayPlayback(editor);
      });
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _updateState(() {
        _videoController = controller;
        _isVideoReady = true;
        _hasMissingMedia = false;
        _missingMediaPath = null;
      });
    } catch (_) {
      await controller.dispose();
      if (mounted) {
        _updateState(() {
          _isVideoReady = false;
          _hasMissingMedia = true;
          _missingMediaPath = path;
        });
      }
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
        if (mapped.clip.sourcePath != _loadedPath && mapped.clip.sourcePath.isNotEmpty) {
          await _switchToClipSource(
            editor,
            mapped.clip,
            mapped.sourceMs,
            resumePlay: true,
          );
          return;
        }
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
      _scrubResetTimer?.cancel();
      _scrubResetTimer = Timer(const Duration(milliseconds: 90), () {
        if (mounted) _syncOverlayPlayback(editor, forceSeek: true);
      });
    }
  }

  Future<void> _switchToClipSource(
    EditorController editor,
    VideoClip targetClip,
    int sourceMs, {
    bool resumePlay = false,
  }) async {
    await _initVideoPlayer(targetClip.sourcePath);
    final vc = _videoController;
    final project = editor.currentProject;
    if (!mounted || vc == null || !_isVideoReady || project == null) {
      _isSkippingGap = false;
      return;
    }
    _syncControllerToClip(vc, targetClip, project: project, playheadMs: editor.playheadMs);
    try {
      await vc.seekTo(Duration(milliseconds: sourceMs.clamp(0, targetClip.sourceDurationMs)));
    } catch (_) {}
    _isSkippingGap = false;
    if (resumePlay) {
      await vc.play();
      editor.setPlaying(true);
      _syncOverlayPlayback(editor, forceSeek: true);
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
      if (mapped.clip.sourcePath != _loadedPath && mapped.clip.sourcePath.isNotEmpty) {
        _switchToClipSource(
          editor,
          mapped.clip,
          mapped.sourceMs,
          resumePlay: editor.isPlaying,
        );
        return;
      }
      if (vc != null && _isVideoReady) {
        _syncControllerToClip(vc, mapped.clip, project: project, playheadMs: clamped);
        _pendingScrubSourceMs = mapped.sourceMs;
        _pumpScrubSeek(vc);
      }
    }
    _syncOverlayPlayback(editor, forceSeek: true);
  }

}
