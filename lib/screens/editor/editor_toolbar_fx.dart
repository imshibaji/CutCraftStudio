part of '../editor_screen.dart';

extension _EditorToolbarFxExt on _EditorScreenState {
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
        label: 'Video FX',
        onTap: () => _showFilterSheet(editor),
      ),
      _ToolButton(
        icon: Icons.graphic_eq_rounded,
        label: 'Audio FX',
        onTap: () => _showAudioFxSheet(editor),
      ),
      _ToolButton(
        icon: Icons.voice_over_off_rounded,
        label: 'Silence',
        onTap: () => _showSilenceDetectorDialog(editor),
      ),
      _ToolButton(
        icon: Icons.auto_fix_high_rounded,
        label: 'Smart Cut',
        onTap: () => _showSmartCutDialog(editor),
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
        icon: Icons.blur_on_rounded,
        label: 'Mask',
        onTap: () {
          final created = editor.addMaskOverlay();
          if (created != null) {
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: EditorTheme.surface,
              builder: (_) => MaskEditorSheet(maskId: created.id),
            );
          }
        },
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

}
