part of '../editor_screen.dart';

extension _EditorVisualSheetsExt on _EditorScreenState {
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
      'none', 'vivid', 'cinema', 'mono', 'sepia',
      'warm', 'cool', 'vintage', 'cyberpunk', 'dramatic', 'fade',
      'keep_red', 'keep_green', 'keep_blue',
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

}
