part of '../editor_screen.dart';

extension _EditorAudioSheetsExt on _EditorScreenState {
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
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: EditorTheme.bgDark,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: EditorTheme.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  tooltip: '-2s',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    final target = (ctrl.playheadMs - 2000).clamp(0, ctrl.currentProject?.totalDurationMs ?? 0);
                                    _seekTo(ctrl, target);
                                  },
                                  icon: const Icon(Icons.replay_5_rounded, size: 18),
                                ),
                                IconButton.filled(
                                  tooltip: ctrl.isPlaying ? 'Pause Preview' : 'Play Preview',
                                  style: IconButton.styleFrom(
                                    backgroundColor: EditorTheme.accent,
                                    foregroundColor: Colors.black,
                                  ),
                                  onPressed: () {
                                    syncIfActive();
                                    _togglePlayPause(ctrl);
                                  },
                                  icon: Icon(
                                    ctrl.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    size: 20,
                                  ),
                                ),
                                IconButton(
                                  tooltip: '+2s',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    final target = (ctrl.playheadMs + 2000).clamp(0, ctrl.currentProject?.totalDurationMs ?? 0);
                                    _seekTo(ctrl, target);
                                  },
                                  icon: const Icon(Icons.forward_5_rounded, size: 18),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    ctrl.isPlaying ? 'Playing live audio preview...' : 'Tap Play to audition FX live',
                                    style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            if (dsp.hasAnyDsp)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  'Active: ${dsp.activeLabels().join(" • ")} (live speed/pitch-ratio & volume preview; ring-mod/reverb/EQ on export)',
                                  style: const TextStyle(fontSize: 10, color: EditorTheme.accent),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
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
                      _VoiceChangerSection(
                        dsp: dsp,
                        onUpdateDsp: (next) {
                          ctrl.updateSelectedClipAudioDsp(next);
                          syncIfActive();
                        },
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

  Future<void> _showSilenceDetectorDialog(EditorController editor) async {
    if (editor.isPlaying) {
      _togglePlayPause(editor);
    }
    final message = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black26,
      builder: (_) => SilenceDetectorDialog(
        editor: editor,
        videoController: _videoController,
        onSeekVideo: (ms) {
          _seekTo(editor, ms);
        },
      ),
    );
    if (!mounted || message == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _showSmartCutDialog(EditorController editor) async {
    if (editor.isPlaying) {
      _togglePlayPause(editor);
    }
    final message = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black26,
      builder: (_) => SmartCutDialog(
        editor: editor,
        videoController: _videoController,
        onSeekVideo: (ms) {
          _seekTo(editor, ms);
        },
      ),
    );
    if (!mounted || message == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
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

}

class _VoiceChangerSection extends StatefulWidget {
  const _VoiceChangerSection({
    required this.dsp,
    required this.onUpdateDsp,
  });

  final AudioDspConfig dsp;
  final ValueChanged<AudioDspConfig> onUpdateDsp;

  @override
  State<_VoiceChangerSection> createState() => _VoiceChangerSectionState();
}

class _VoiceChangerSectionState extends State<_VoiceChangerSection> {
  List<VoiceChangerPreset> _customPresets = const [];
  String? _activePresetId;

  @override
  void initState() {
    super.initState();
    _loadCustom();
  }

  Future<void> _loadCustom() async {
    final loaded = await VoiceChangerService.loadCustomPresets();
    if (!mounted) return;
    setState(() => _customPresets = loaded);
  }

  Future<void> _showSavePresetDialog() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _SaveVoicePresetDialog(),
    );
    if (name == null || name.isEmpty) return;

    final preset = VoiceChangerPreset(
      id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      pitchSemitones: widget.dsp.pitchSemitones,
      modulationMix: widget.dsp.modulationMix,
      reverbMix: widget.dsp.reverbMix,
      echoMix: widget.dsp.echoMix,
      eq60Hz: widget.dsp.eq60Hz,
      eq3600Hz: widget.dsp.eq3600Hz,
    );
    await VoiceChangerService.saveCustomPreset(preset);
    await _loadCustom();
    if (!mounted) return;
    setState(() => _activePresetId = preset.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Saved voice preset "$name"'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _deleteCustomPreset(VoiceChangerPreset preset) async {
    await VoiceChangerService.deleteCustomPreset(preset.id);
    await _loadCustom();
    if (!mounted) return;
    if (_activePresetId == preset.id) {
      setState(() => _activePresetId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dsp = widget.dsp;
    final pitchSign = dsp.pitchSemitones > 0 ? '+' : '';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: EditorTheme.bgDark,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: EditorTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.record_voice_over_rounded,
                size: 16,
                color: EditorTheme.accent,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Voice Changer Presets (Offline DSP)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton.icon(
                onPressed: _showSavePresetDialog,
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Save Custom', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: VoiceChangerPreset.builtIn.map((preset) {
              final selected = _activePresetId == preset.id;
              return ChoiceChip(
                label: Text(preset.name, style: const TextStyle(fontSize: 11)),
                selected: selected,
                selectedColor: EditorTheme.accent,
                visualDensity: VisualDensity.compact,
                onSelected: (_) {
                  setState(() => _activePresetId = preset.id);
                  widget.onUpdateDsp(preset.applyTo(dsp));
                },
              );
            }).toList(),
          ),
          if (_customPresets.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Custom Presets',
              style: TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _customPresets.map((preset) {
                final selected = _activePresetId == preset.id;
                return InputChip(
                  label: Text(preset.name, style: const TextStyle(fontSize: 11)),
                  selected: selected,
                  selectedColor: EditorTheme.secondary,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) {
                    setState(() => _activePresetId = preset.id);
                    widget.onUpdateDsp(preset.applyTo(dsp));
                  },
                  onDeleted: () => _deleteCustomPreset(preset),
                  deleteIconColor: EditorTheme.textSecondary,
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Pitch Shift: $pitchSign${dsp.pitchSemitones.toStringAsFixed(1)} st',
            style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
          ),
          Slider(
            min: -12.0,
            max: 12.0,
            divisions: 48,
            value: dsp.pitchSemitones.clamp(-12.0, 12.0),
            activeColor: EditorTheme.accent,
            onChanged: (v) {
              setState(() => _activePresetId = null);
              widget.onUpdateDsp(dsp.copyWith(pitchSemitones: v));
            },
          ),
          Text(
            'Robot / Modulation Mix: ${(dsp.modulationMix * 100).round()}%',
            style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
          ),
          Slider(
            min: 0.0,
            max: 1.0,
            value: dsp.modulationMix.clamp(0.0, 1.0),
            activeColor: EditorTheme.secondary,
            onChanged: (v) {
              setState(() => _activePresetId = null);
              widget.onUpdateDsp(dsp.copyWith(modulationMix: v));
            },
          ),
        ],
      ),
    );
  }
}

class _SaveVoicePresetDialog extends StatefulWidget {
  const _SaveVoicePresetDialog();

  @override
  State<_SaveVoicePresetDialog> createState() => _SaveVoicePresetDialogState();
}

class _SaveVoicePresetDialogState extends State<_SaveVoicePresetDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: EditorTheme.surfaceElevated,
      title: const Text('Save Custom Voice Preset'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
        decoration: const InputDecoration(
          hintText: 'e.g. Deep Narrator, Cartoon Kid',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
