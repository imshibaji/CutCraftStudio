part of '../editor_screen.dart';

extension _EditorOverlaySheetsExt on _EditorScreenState {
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
    ).whenComplete(() => Future<void>.delayed(const Duration(milliseconds: 350), textCtrl.dispose));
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
                                _updateState(() => _selectedTargetTrack = null);
                                setChipState(() {});
                              },
                            ),
                            ...[0, 1, 2, 3, 4, 5].map((idx) => ChoiceChip(
                              label: Text('T${idx + 2}'),
                              selected: _selectedTargetTrack == idx,
                              onSelected: (_) {
                                _updateState(() => _selectedTargetTrack = idx);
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
    ).whenComplete(() => Future<void>.delayed(const Duration(milliseconds: 350), () { audioLabelCtrl.dispose(); audioPathCtrl.dispose(); }));
  }


  Future<void> _showAddTextDialog(EditorController editor) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => const _AddTextOverlayDialog(),
    );
    if (result != null && result.trim().isNotEmpty) {
      editor.addTextOverlay(result);
    }
  }

}

class _AddTextOverlayDialog extends StatefulWidget {
  const _AddTextOverlayDialog();

  @override
  State<_AddTextOverlayDialog> createState() => _AddTextOverlayDialogState();
}

class _AddTextOverlayDialogState extends State<_AddTextOverlayDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: EditorTheme.surface,
      title: const Text('Add Text Overlay'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        onSubmitted: (v) => Navigator.pop(context, v),
        decoration: const InputDecoration(
          hintText: 'Enter caption or title...',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
