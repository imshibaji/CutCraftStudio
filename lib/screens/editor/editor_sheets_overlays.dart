part of '../editor_screen.dart';

extension _EditorOverlaySheetsExt on _EditorScreenState {
  void _showEditTextOverlaySheet(EditorController editor, TextOverlay initial) {
    final textCtrl = TextEditingController(text: initial.text);
    final fontCtrl = TextEditingController(text: initial.fontFamily);
    const palette = [
      0xFFFFFFFF,
      0xFFFFEB3B,
      0xFFFF5252,
      0xFF00E5FF,
      0xFF69F0AE,
      0xFFFFAB40,
      0xFF7C4DFF,
      0xFFFF4081,
      0xFF000000,
    ];
    const fontFamilies = [
      ('', 'Default'),
      ('Roboto', 'Roboto'),
      ('serif', 'Serif'),
      ('monospace', 'Mono'),
      ('cursive', 'Cursive'),
      ('Georgia', 'Georgia'),
      ('Palatino', 'Palatino'),
      ('Impact', 'Impact'),
      ('Trebuchet MS', 'Trebuchet'),
      ('Verdana', 'Verdana'),
      ('Courier New', 'Courier'),
      ('Arial Black', 'Arial Blk'),
    ];

    Widget colorRow({
      required String label,
      required int selectedValue,
      required ValueChanged<int> onPick,
    }) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: palette.map((c) {
              final selected = selectedValue == c;
              return GestureDetector(
                onTap: () => onPick(c),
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
        ],
      );
    }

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
          final trackLabel = current.trackIndex == 0
              ? 'TXT'
              : 'TXT${current.trackIndex + 1}';

          void applyPreset(TextOverlay next) {
            ctrl.updateTextOverlay(next);
            fontCtrl.text = next.fontFamily;
          }

          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.88,
              ),
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 14,
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Edit Title • $trackLabel',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Swap Earlier (Left)',
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                          onPressed: () {
                            ctrl.swapTextWithNeighbor(current.id, moveEarlier: true);
                          },
                        ),
                        IconButton(
                          tooltip: 'Swap Later (Right)',
                          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                          onPressed: () {
                            ctrl.swapTextWithNeighbor(current.id, moveEarlier: false);
                          },
                        ),
                        IconButton(
                          tooltip: 'Move Track Down (if free)',
                          icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                          onPressed: current.trackIndex <= 0
                              ? null
                              : () {
                                  final ok = ctrl.moveTextOverlayByDelta(current.id, -1);
                                  if (!ok && mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('নিচের ট্র্যাকে ফাঁকা জায়গা নেই (Occupied)'),
                                        duration: Duration(milliseconds: 1400),
                                      ),
                                    );
                                  }
                                },
                        ),
                        IconButton(
                          tooltip: 'Move Track Up (if free)',
                          icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                          onPressed: () {
                            final ok = ctrl.moveTextOverlayByDelta(current.id, 1);
                            if (!ok && mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('উপরের ট্র্যাকে ফাঁকা জায়গা নেই (Occupied)'),
                                  duration: Duration(milliseconds: 1400),
                                ),
                              );
                            }
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                          onPressed: () {
                            ctrl.removeTextOverlay(current.id);
                            Navigator.pop(ctx);
                          },
                        ),
                      ],
                    ),
                    // Live mini preview
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: EditorTheme.bgDark,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: EditorTheme.border),
                      ),
                      alignment: Alignment.center,
                      child: _buildStyledTextOverlay(
                        current.copyWith(
                          text: current.text.trim().isEmpty ? 'Preview' : current.text,
                          fontSize: current.fontSize.clamp(14, 34),
                        ),
                      ),
                    ),
                    // Quick style presets
                    const Text(
                      'Quick Presets',
                      style: TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ActionChip(
                            label: const Text('Clean'),
                            onPressed: () => applyPreset(current.copyWith(
                              showBackground: false,
                              colorValue: 0xFFFFFFFF,
                              shadowBlur: 4,
                              strokeWidth: 0,
                              isBold: true,
                              fontFamily: '',
                              letterSpacing: 0,
                              textCase: TextCaseMode.none,
                            )),
                          ),
                          const SizedBox(width: 6),
                          ActionChip(
                            label: const Text('Subtitle'),
                            onPressed: () => applyPreset(current.copyWith(
                              showBackground: true,
                              bgStyle: TextBgStyle.solid,
                              bgColorValue: 0xFF000000,
                              bgOpacity: 0.72,
                              bgBorderRadius: 4,
                              bgBorderWidth: 0,
                              colorValue: 0xFFFFFFFF,
                              shadowBlur: 0,
                              strokeWidth: 0,
                              isBold: false,
                              textCase: TextCaseMode.none,
                            )),
                          ),
                          const SizedBox(width: 6),
                          ActionChip(
                            label: const Text('Neon'),
                            onPressed: () => applyPreset(current.copyWith(
                              showBackground: false,
                              colorValue: 0xFF00E5FF,
                              shadowBlur: 14,
                              shadowColorValue: 0xFF00E5FF,
                              shadowOffsetX: 0,
                              shadowOffsetY: 0,
                              strokeWidth: 0.8,
                              strokeColorValue: 0xFFFFFFFF,
                              isBold: true,
                            )),
                          ),
                          const SizedBox(width: 6),
                          ActionChip(
                            label: const Text('Impact'),
                            onPressed: () => applyPreset(current.copyWith(
                              showBackground: false,
                              fontFamily: 'Impact',
                              colorValue: 0xFFFFEB3B,
                              strokeWidth: 2.2,
                              strokeColorValue: 0xFF000000,
                              shadowBlur: 4,
                              isBold: true,
                              textCase: TextCaseMode.upper,
                              letterSpacing: 1.0,
                            )),
                          ),
                          const SizedBox(width: 6),
                          ActionChip(
                            label: const Text('Cinema'),
                            onPressed: () => applyPreset(current.copyWith(
                              showBackground: false,
                              fontFamily: 'Georgia',
                              colorValue: 0xFFFFFFFF,
                              isBold: false,
                              isItalic: true,
                              letterSpacing: 2.4,
                              shadowBlur: 8,
                              strokeWidth: 0,
                              textCase: TextCaseMode.upper,
                            )),
                          ),
                          const SizedBox(width: 6),
                          ActionChip(
                            label: const Text('Badge'),
                            onPressed: () => applyPreset(current.copyWith(
                              showBackground: true,
                              bgStyle: TextBgStyle.pill,
                              bgColorValue: 0xFFFF5252,
                              bgOpacity: 0.92,
                              bgPaddingX: 16,
                              bgPaddingY: 6,
                              bgBorderWidth: 1.5,
                              bgBorderColorValue: 0xFFFFFFFF,
                              colorValue: 0xFFFFFFFF,
                              shadowBlur: 3,
                              strokeWidth: 0,
                              isBold: true,
                            )),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: textCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Title Text'),
                      onChanged: (v) => ctrl.updateTextOverlay(current.copyWith(text: v)),
                    ),
                    const SizedBox(height: 12),
                    // Custom Fonts
                    const Text(
                      'Font Family (Select or Type Custom)',
                      style: TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: fontFamilies.map((entry) {
                          final (fam, label) = entry;
                          final selected = current.fontFamily == fam;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(
                                label,
                                style: TextStyle(
                                  fontFamily: fam.isEmpty ? null : fam,
                                  fontSize: 12,
                                ),
                              ),
                              selected: selected,
                              onSelected: (_) {
                                fontCtrl.text = fam;
                                ctrl.updateTextOverlay(current.copyWith(fontFamily: fam));
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: fontCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Custom Font Name (e.g. Hind Siliguri, Poppins, Noto Sans)',
                        isDense: true,
                      ),
                      onChanged: (v) =>
                          ctrl.updateTextOverlay(current.copyWith(fontFamily: v.trim())),
                    ),
                    const SizedBox(height: 12),
                    // Style Toggles
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        FilterChip(
                          label: const Text('Bold'),
                          selected: current.isBold,
                          onSelected: (v) =>
                              ctrl.updateTextOverlay(current.copyWith(isBold: v)),
                        ),
                        FilterChip(
                          label: const Text('Italic'),
                          selected: current.isItalic,
                          onSelected: (v) =>
                              ctrl.updateTextOverlay(current.copyWith(isItalic: v)),
                        ),
                        FilterChip(
                          label: const Text('Underline'),
                          selected: current.isUnderline,
                          onSelected: (v) =>
                              ctrl.updateTextOverlay(current.copyWith(isUnderline: v)),
                        ),
                        FilterChip(
                          label: const Text('Strike'),
                          selected: current.isStrikethrough,
                          onSelected: (v) =>
                              ctrl.updateTextOverlay(current.copyWith(isStrikethrough: v)),
                        ),
                        FilterChip(
                          label: const Text('Background'),
                          selected: current.showBackground,
                          onSelected: (v) =>
                              ctrl.updateTextOverlay(current.copyWith(showBackground: v)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Alignment & Case
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 4,
                            children: TextAlignMode.values.map((m) {
                              return ChoiceChip(
                                label: Text(m.label, style: const TextStyle(fontSize: 11)),
                                selected: current.textAlign == m,
                                onSelected: (_) =>
                                    ctrl.updateTextOverlay(current.copyWith(textAlign: m)),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: TextCaseMode.values.map((m) {
                        return ChoiceChip(
                          label: Text(m.label, style: const TextStyle(fontSize: 11)),
                          selected: current.textCase == m,
                          onSelected: (_) =>
                              ctrl.updateTextOverlay(current.copyWith(textCase: m)),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Font Size: ${current.fontSize.round()}px  •  ${(current.startTimeMs / 1000).toStringAsFixed(1)}s → ${(current.endTimeMs / 1000).toStringAsFixed(1)}s',
                      style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    Slider(
                      min: 14,
                      max: 72,
                      value: current.fontSize.clamp(14, 72),
                      onChanged: (v) => ctrl.updateTextOverlay(current.copyWith(fontSize: v)),
                    ),
                    Text(
                      'Opacity: ${(current.opacity * 100).round()}%  •  Rotation: ${current.rotationDeg.round()}°',
                      style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Slider(
                            min: 0.1,
                            max: 1.0,
                            value: current.opacity.clamp(0.1, 1.0),
                            onChanged: (v) =>
                                ctrl.updateTextOverlay(current.copyWith(opacity: v)),
                          ),
                        ),
                        Expanded(
                          child: Slider(
                            min: -180,
                            max: 180,
                            value: current.rotationDeg.clamp(-180, 180),
                            onChanged: (v) =>
                                ctrl.updateTextOverlay(current.copyWith(rotationDeg: v)),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Letter Spacing: ${current.letterSpacing.toStringAsFixed(1)}  •  Line Height: ${current.lineHeight.toStringAsFixed(1)}',
                      style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Slider(
                            min: -1.0,
                            max: 8.0,
                            value: current.letterSpacing.clamp(-1.0, 8.0),
                            onChanged: (v) =>
                                ctrl.updateTextOverlay(current.copyWith(letterSpacing: v)),
                          ),
                        ),
                        Expanded(
                          child: Slider(
                            min: 0.8,
                            max: 2.2,
                            value: current.lineHeight.clamp(0.8, 2.2),
                            onChanged: (v) =>
                                ctrl.updateTextOverlay(current.copyWith(lineHeight: v)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    colorRow(
                      label: 'Text Color',
                      selectedValue: current.colorValue,
                      onPick: (c) => ctrl.updateTextOverlay(current.copyWith(colorValue: c)),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Shadow Blur: ${current.shadowBlur.round()}px',
                      style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    Slider(
                      min: 0,
                      max: 20,
                      value: current.shadowBlur.clamp(0, 20),
                      onChanged: (v) =>
                          ctrl.updateTextOverlay(current.copyWith(shadowBlur: v)),
                    ),
                    if (current.shadowBlur > 0) ...[
                      Text(
                        'Shadow Offset X: ${current.shadowOffsetX.round()}  •  Y: ${current.shadowOffsetY.round()}',
                        style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Slider(
                              min: -12,
                              max: 12,
                              value: current.shadowOffsetX.clamp(-12, 12),
                              onChanged: (v) =>
                                  ctrl.updateTextOverlay(current.copyWith(shadowOffsetX: v)),
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              min: -12,
                              max: 12,
                              value: current.shadowOffsetY.clamp(-12, 12),
                              onChanged: (v) =>
                                  ctrl.updateTextOverlay(current.copyWith(shadowOffsetY: v)),
                            ),
                          ),
                        ],
                      ),
                      colorRow(
                        label: 'Shadow Color',
                        selectedValue: current.shadowColorValue,
                        onPick: (c) =>
                            ctrl.updateTextOverlay(current.copyWith(shadowColorValue: c)),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Text(
                      'Outline / Stroke: ${current.strokeWidth.toStringAsFixed(1)}px',
                      style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                    ),
                    Slider(
                      min: 0,
                      max: 6,
                      value: current.strokeWidth.clamp(0, 6),
                      onChanged: (v) =>
                          ctrl.updateTextOverlay(current.copyWith(strokeWidth: v)),
                    ),
                    if (current.strokeWidth > 0) ...[
                      colorRow(
                        label: 'Outline Color',
                        selectedValue: current.strokeColorValue,
                        onPick: (c) =>
                            ctrl.updateTextOverlay(current.copyWith(strokeColorValue: c)),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (current.showBackground) ...[
                      const Divider(height: 22),
                      const Text(
                        'Background Design',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: TextBgStyle.values.map((style) {
                          return ChoiceChip(
                            label: Text(style.label),
                            selected: current.bgStyle == style,
                            onSelected: (_) => ctrl.updateTextOverlay(
                              current.copyWith(bgStyle: style),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Background Opacity: ${(current.bgOpacity * 100).round()}%',
                        style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                      ),
                      Slider(
                        min: 0.1,
                        max: 1.0,
                        value: current.bgOpacity.clamp(0.1, 1.0),
                        onChanged: (v) =>
                            ctrl.updateTextOverlay(current.copyWith(bgOpacity: v)),
                      ),
                      Text(
                        'Padding X: ${current.bgPaddingX.round()}  •  Y: ${current.bgPaddingY.round()}',
                        style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Slider(
                              min: 4,
                              max: 40,
                              value: current.bgPaddingX.clamp(4, 40),
                              onChanged: (v) =>
                                  ctrl.updateTextOverlay(current.copyWith(bgPaddingX: v)),
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              min: 2,
                              max: 28,
                              value: current.bgPaddingY.clamp(2, 28),
                              onChanged: (v) =>
                                  ctrl.updateTextOverlay(current.copyWith(bgPaddingY: v)),
                            ),
                          ),
                        ],
                      ),
                      if (current.bgStyle != TextBgStyle.pill) ...[
                        Text(
                          'Corner Radius: ${current.bgBorderRadius.round()}px',
                          style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                        ),
                        Slider(
                          min: 0,
                          max: 40,
                          value: current.bgBorderRadius.clamp(0, 40),
                          onChanged: (v) =>
                              ctrl.updateTextOverlay(current.copyWith(bgBorderRadius: v)),
                        ),
                      ],
                      Text(
                        'Border Width: ${current.bgBorderWidth.toStringAsFixed(1)}px',
                        style: const TextStyle(fontSize: 12, color: EditorTheme.textSecondary),
                      ),
                      Slider(
                        min: 0,
                        max: 6,
                        value: current.bgBorderWidth.clamp(0, 6),
                        onChanged: (v) =>
                            ctrl.updateTextOverlay(current.copyWith(bgBorderWidth: v)),
                      ),
                      colorRow(
                        label: 'Background Color',
                        selectedValue: current.bgColorValue,
                        onPick: (c) =>
                            ctrl.updateTextOverlay(current.copyWith(bgColorValue: c)),
                      ),
                      if (current.bgBorderWidth > 0) ...[
                        const SizedBox(height: 8),
                        colorRow(
                          label: 'Border Color',
                          selectedValue: current.bgBorderColorValue,
                          onPick: (c) =>
                              ctrl.updateTextOverlay(current.copyWith(bgBorderColorValue: c)),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ).whenComplete(() => Future<void>.delayed(const Duration(milliseconds: 350), () {
          textCtrl.dispose();
          fontCtrl.dispose();
        }));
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
                            avatar: const Icon(Icons.arrow_back_rounded, size: 15),
                            label: const Text('Earlier'),
                            onPressed: () => ctrl.swapOverlayWithNeighbor(item.id, moveEarlier: true),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.arrow_forward_rounded, size: 15),
                            label: const Text('Later'),
                            onPressed: () => ctrl.swapOverlayWithNeighbor(item.id, moveEarlier: false),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.sync_alt_rounded, size: 16),
                            label: const Text('Match Main Clip'),
                            onPressed: () => ctrl.matchOverlayToSelectedClip(item.id),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.arrow_upward_rounded, size: 15),
                            label: Text(
                              item.type == OverlayTrackType.audio
                                  ? 'Move Up (A${(item.trackIndex).clamp(1, 20)})'
                                  : 'Move Up (T${(item.trackIndex + 3).clamp(2, 21)})',
                            ),
                            onPressed: () => item.type == OverlayTrackType.audio
                                ? ctrl.moveOverlayTrackByDelta(item.id, -1)
                                : ctrl.moveTrackLayerUp(item.id),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.arrow_downward_rounded, size: 15),
                            label: Text(
                              item.type == OverlayTrackType.audio
                                  ? 'Move Down (A${(item.trackIndex + 2).clamp(1, 20)})'
                                  : 'Move Down (T${(item.trackIndex + 1).clamp(2, 21)})',
                            ),
                            onPressed: () => item.type == OverlayTrackType.audio
                                ? ctrl.moveOverlayTrackByDelta(item.id, 1)
                                : ctrl.moveTrackLayerDown(item.id),
                          ),
                          if (item.type == OverlayTrackType.video ||
                              item.type == OverlayTrackType.image) ...[
                            ActionChip(
                              avatar: const Icon(Icons.first_page_rounded, size: 16),
                              label: const Text('T1 Start'),
                              onPressed: () {
                                if (ctrl.promoteOverlayToMainTrack(item.id, position: 'start')) {
                                  Navigator.pop(ctx);
                                }
                              },
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.call_split_rounded, size: 15),
                              label: const Text('Insert in T1'),
                              onPressed: () {
                                if (ctrl.promoteOverlayToMainTrack(item.id, position: 'playhead')) {
                                  Navigator.pop(ctx);
                                }
                              },
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.last_page_rounded, size: 16),
                              label: const Text('T1 End'),
                              onPressed: () {
                                if (ctrl.promoteOverlayToMainTrack(item.id, position: 'end')) {
                                  Navigator.pop(ctx);
                                }
                              },
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.swap_vert_rounded, size: 16),
                              label: Text('Flip T1 ⇄ T${item.trackIndex + 2}'),
                              onPressed: () {
                                if (ctrl.swapMainClipWithOverlay(ctrl.selectedClipIndex, item.id)) {
                                  Navigator.pop(ctx);
                                }
                              },
                            ),
                          ],
                          // Direct track jumper (T2..T5 or A1..A4)
                          for (int ti = 0; ti < 4; ti++)
                            ChoiceChip(
                              label: Text(
                                item.type == OverlayTrackType.audio
                                    ? 'A${ti + 1}'
                                    : 'T${ti + 2}',
                                style: const TextStyle(fontSize: 11),
                              ),
                              selected: item.trackIndex == ti,
                              onSelected: (_) => ctrl.moveOverlayTrackToTrack(item.id, ti),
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
                      if (item.type == OverlayTrackType.video ||
                          item.type == OverlayTrackType.image) ...[
                        const Divider(color: EditorTheme.border, height: 22),
                        const Text(
                          'Video Effects & Filters (এই সেকশনের জন্য)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: EditorTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final preset in const [
                              ('none', 'None'),
                              ('vivid', 'Vivid'),
                              ('warm', 'Warm'),
                              ('cool', 'Cool'),
                              ('bw', 'B&W'),
                              ('vintage', 'Vintage'),
                              ('cinematic', 'Cinematic'),
                              ('keep_red', 'Keep Red'),
                            ])
                              ChoiceChip(
                                label: Text(preset.$2, style: const TextStyle(fontSize: 11)),
                                selected: item.adjustments.filterPreset == preset.$1,
                                onSelected: (_) => ctrl.updateOverlayTrackAdjustments(
                                  item.id,
                                  item.adjustments.copyWith(filterPreset: preset.$1),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Brightness: ${item.adjustments.brightness.toStringAsFixed(2)}  •  Contrast: ${item.adjustments.contrast.toStringAsFixed(2)}  •  Saturation: ${item.adjustments.saturation.toStringAsFixed(2)}',
                          style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
                        ),
                        Slider(
                          min: -0.5,
                          max: 0.5,
                          value: item.adjustments.brightness.clamp(-0.5, 0.5),
                          onChanged: (v) => ctrl.updateOverlayTrackAdjustments(
                            item.id,
                            item.adjustments.copyWith(brightness: v),
                          ),
                        ),
                        Slider(
                          min: 0.5,
                          max: 1.5,
                          value: item.adjustments.contrast.clamp(0.5, 1.5),
                          onChanged: (v) => ctrl.updateOverlayTrackAdjustments(
                            item.id,
                            item.adjustments.copyWith(contrast: v),
                          ),
                        ),
                        Slider(
                          min: 0.0,
                          max: 2.0,
                          value: item.adjustments.saturation.clamp(0.0, 2.0),
                          onChanged: (v) => ctrl.updateOverlayTrackAdjustments(
                            item.id,
                            item.adjustments.copyWith(saturation: v),
                          ),
                        ),
                      ],
                      if (item.type == OverlayTrackType.audio ||
                          (item.type == OverlayTrackType.video && !item.isAudioDetached)) ...[
                        const Divider(color: EditorTheme.border, height: 22),
                        const Text(
                          'Audio Effects & DSP (এই সেকশনের জন্য)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: EditorTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final eff in AudioEffectType.values)
                              ChoiceChip(
                                label: Text(eff.name.toUpperCase(), style: const TextStyle(fontSize: 10.5)),
                                selected: item.audioEffect == eff,
                                onSelected: (_) => ctrl.updateOverlayTrackAudioEffect(item.id, eff),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pitch Shift: ${item.audioDsp.pitchSemitones >= 0 ? "+" : ""}${item.audioDsp.pitchSemitones.toStringAsFixed(1)} st',
                          style: const TextStyle(fontSize: 11.5, color: EditorTheme.textSecondary),
                        ),
                        Slider(
                          min: -12.0,
                          max: 12.0,
                          divisions: 48,
                          value: item.audioDsp.pitchSemitones.clamp(-12.0, 12.0),
                          onChanged: (v) => ctrl.updateOverlayTrackAudioDsp(
                            item.id,
                            item.audioDsp.copyWith(pitchSemitones: v),
                          ),
                        ),
                        Text(
                          'Echo: ${(item.audioDsp.echoMix * 100).round()}%  •  Reverb: ${(item.audioDsp.reverbMix * 100).round()}%',
                          style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
                        ),
                        Slider(
                          min: 0.0,
                          max: 1.0,
                          value: item.audioDsp.echoMix.clamp(0.0, 1.0),
                          onChanged: (v) => ctrl.updateOverlayTrackAudioDsp(
                            item.id,
                            item.audioDsp.copyWith(echoMix: v),
                          ),
                        ),
                        Slider(
                          min: 0.0,
                          max: 1.0,
                          value: item.audioDsp.reverbMix.clamp(0.0, 1.0),
                          onChanged: (v) => ctrl.updateOverlayTrackAudioDsp(
                            item.id,
                            item.audioDsp.copyWith(reverbMix: v),
                          ),
                        ),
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
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(10, 6, 6, 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          item.type == OverlayTrackType.video
                                              ? Icons.layers_rounded
                                              : (item.type == OverlayTrackType.image
                                                  ? Icons.image_rounded
                                                  : Icons.music_note_rounded),
                                          size: 18,
                                          color: item.type == OverlayTrackType.video
                                              ? const Color(0xFFA855F7)
                                              : (item.type == OverlayTrackType.image
                                                  ? const Color(0xFF38BDF8)
                                                  : const Color(0xFF10B981)),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                              ),
                                              Text(
                                                '${item.type.label} • ${(item.durationMs / 1000).toStringAsFixed(1)}s',
                                                style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, size: 18),
                                          onPressed: () => ctrl.removeMediaLibraryItem(item.id),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 5,
                                      runSpacing: 5,
                                      children: [
                                        if (item.type != OverlayTrackType.audio) ...[
                                          ActionChip(
                                            label: const Text('T1 Start', style: TextStyle(fontSize: 10.5)),
                                            visualDensity: VisualDensity.compact,
                                            onPressed: () {
                                              ctrl.insertMediaIntoMainTrack(item, position: 'start');
                                              ScaffoldMessenger.of(ctx).showSnackBar(
                                                SnackBar(
                                                  content: Text('${item.name} → T1 Start'),
                                                  duration: const Duration(milliseconds: 1100),
                                                ),
                                              );
                                            },
                                          ),
                                          ActionChip(
                                            label: const Text('T1 Middle', style: TextStyle(fontSize: 10.5)),
                                            visualDensity: VisualDensity.compact,
                                            onPressed: () {
                                              ctrl.insertMediaIntoMainTrack(item, position: 'playhead');
                                              ScaffoldMessenger.of(ctx).showSnackBar(
                                                SnackBar(
                                                  content: Text('${item.name} → T1 Playhead'),
                                                  duration: const Duration(milliseconds: 1100),
                                                ),
                                              );
                                            },
                                          ),
                                          ActionChip(
                                            label: const Text('T1 End', style: TextStyle(fontSize: 10.5)),
                                            visualDensity: VisualDensity.compact,
                                            onPressed: () {
                                              ctrl.insertMediaIntoMainTrack(item, position: 'end');
                                              ScaffoldMessenger.of(ctx).showSnackBar(
                                                SnackBar(
                                                  content: Text('${item.name} → T1 End'),
                                                  duration: const Duration(milliseconds: 1100),
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                        ActionChip(
                                          label: const Text('+ Start', style: TextStyle(fontSize: 10.5)),
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () {
                                            ctrl.insertMediaItemAtPosition(
                                              item,
                                              position: 'start',
                                              targetTrackIndex: _selectedTargetTrack,
                                            );
                                            ScaffoldMessenger.of(ctx).showSnackBar(
                                              SnackBar(
                                                content: Text('${item.name} → Start'),
                                                duration: const Duration(milliseconds: 1100),
                                              ),
                                            );
                                          },
                                        ),
                                        ActionChip(
                                          label: const Text('+ Playhead', style: TextStyle(fontSize: 10.5)),
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () {
                                            ctrl.insertMediaItemAtPosition(
                                              item,
                                              position: 'playhead',
                                              targetTrackIndex: _selectedTargetTrack,
                                            );
                                            ScaffoldMessenger.of(ctx).showSnackBar(
                                              SnackBar(
                                                content: Text('${item.name} → Playhead'),
                                                duration: const Duration(milliseconds: 1100),
                                              ),
                                            );
                                          },
                                        ),
                                        ActionChip(
                                          label: const Text('+ End', style: TextStyle(fontSize: 10.5)),
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () {
                                            ctrl.insertMediaItemAtPosition(
                                              item,
                                              position: 'end',
                                              targetTrackIndex: _selectedTargetTrack,
                                            );
                                            ScaffoldMessenger.of(ctx).showSnackBar(
                                              SnackBar(
                                                content: Text('${item.name} → End'),
                                                duration: const Duration(milliseconds: 1100),
                                              ),
                                            );
                                          },
                                        ),
                                      ],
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
