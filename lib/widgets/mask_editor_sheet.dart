import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/editor_controller.dart';
import '../models/timeline_models.dart';
import '../theme/editor_theme.dart';

/// Bottom sheet editor for a [MaskOverlay] (Blur, Pixelate, Hide Box, Shape,
/// Intensity, Solid color, Duration & Keyframe tracking).
class MaskEditorSheet extends StatelessWidget {
  const MaskEditorSheet({
    super.key,
    required this.maskId,
  });

  final String maskId;

  static const _swatches = [
    Color(0xFF0B0D12),
    Color(0xFF1E293B),
    Color(0xFFFFFFFF),
    Color(0xFF0D9488),
    Color(0xFFEF4444),
    Color(0xFFF59E0B),
  ];

  String _fmtMs(int ms) {
    final safe = ms < 0 ? 0 : ms;
    final sec = safe ~/ 1000;
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    final t = ((safe % 1000) ~/ 100).toString();
    return '$m:$s.$t';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<EditorController>(
      builder: (_, ctrl, __) {
        final project = ctrl.currentProject;
        if (project == null) return const SizedBox.shrink();
        final mask = project.masks.cast<MaskOverlay?>().firstWhere(
              (m) => m?.id == maskId,
              orElse: () => null,
            );
        if (mask == null) return const SizedBox.shrink();
        final totalMs = project.totalDurationMs;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.blur_on_rounded,
                          color: EditorTheme.accent, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Privacy / Object Mask',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete Mask',
                        onPressed: () {
                          ctrl.removeMaskOverlay(mask.id);
                          Navigator.of(context).pop();
                        },
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Effect Type Chips
                  const Text(
                    'Effect Mode',
                    style: TextStyle(
                      fontSize: 12,
                      color: EditorTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: MaskEffectType.values.map((t) {
                      return ChoiceChip(
                        label: Text(t.label),
                        selected: mask.effectType == t,
                        selectedColor: EditorTheme.accent,
                        onSelected: (_) => ctrl.updateMaskOverlay(
                          mask.copyWith(effectType: t),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),

                  // Shape Chips
                  const Text(
                    'Mask Shape',
                    style: TextStyle(
                      fontSize: 12,
                      color: EditorTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: MaskShape.values.map((s) {
                      return ChoiceChip(
                        label: Text(s.label),
                        selected: mask.shape == s,
                        selectedColor: EditorTheme.secondary,
                        onSelected: (_) => ctrl.updateMaskOverlay(
                          mask.copyWith(shape: s),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),

                  // Strength / Coverage Slider (5% - 100% for ALL mask modes)
                  Text(
                    mask.effectType == MaskEffectType.solid
                        ? 'Mask Opacity: ${(mask.intensity * 100).round()}%'
                        : 'Strength / Blur: ${(mask.intensity * 100).round()}%',
                    style: const TextStyle(
                      fontSize: 12,
                      color: EditorTheme.textSecondary,
                    ),
                  ),
                  Slider(
                    min: 0.05,
                    max: 1.0,
                    divisions: 19,
                    value: mask.intensity.clamp(0.05, 1.0),
                    activeColor: EditorTheme.accent,
                    onChanged: (v) => ctrl.updateMaskOverlay(
                      mask.copyWith(intensity: v),
                    ),
                  ),
                  if (mask.shape == MaskShape.polygon) ...[
                    _PenPolygonPad(
                      points: mask.polygonPoints,
                      onChanged: (pts) => ctrl.updateMaskOverlay(
                        mask.copyWith(polygonPoints: pts),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (mask.effectType == MaskEffectType.solid) ...[
                    const Text(
                      'Cover Color',
                      style: TextStyle(
                        fontSize: 12,
                        color: EditorTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      children: _swatches.map((color) {
                        final selected = mask.colorValue == color.toARGB32();
                        return GestureDetector(
                          onTap: () => ctrl.updateMaskOverlay(
                            mask.copyWith(colorValue: color.toARGB32()),
                          ),
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? EditorTheme.accent
                                    : Colors.white24,
                                width: selected ? 2.5 : 1,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // Duration Range
                  Text(
                    'Active: ${_fmtMs(mask.startTimeMs)} → ${_fmtMs(mask.endTimeMs)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: EditorTheme.textSecondary,
                    ),
                  ),
                  RangeSlider(
                    min: 0,
                    max: (totalMs > 0 ? totalMs : 1000).toDouble(),
                    values: RangeValues(
                      mask.startTimeMs.clamp(0, totalMs).toDouble(),
                      mask.endTimeMs.clamp(0, totalMs).toDouble(),
                    ),
                    activeColor: EditorTheme.accent,
                    onChanged: (vals) {
                      final s = vals.start.round();
                      final e = vals.end.round();
                      if (e - s < 200) return;
                      ctrl.updateMaskOverlay(
                        mask.copyWith(startTimeMs: s, endTimeMs: e),
                      );
                    },
                  ),
                  const SizedBox(height: 6),

                  // Keyframe Motion Tracking Controls
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: EditorTheme.bgDark,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: EditorTheme.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Motion Keyframes (${mask.keyframes.length})',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Drag/resize the mask over a moving object, then tap "Add Keyframe" at different times.',
                          style: TextStyle(
                            fontSize: 11,
                            color: EditorTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                              ),
                              onPressed: () =>
                                  ctrl.addOrUpdateMaskKeyframe(mask.id),
                              icon: const Icon(Icons.diamond_outlined, size: 16),
                              label: Text(
                                'Add Keyframe @ ${_fmtMs(ctrl.playheadMs)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            if (mask.keyframes.isNotEmpty)
                              TextButton(
                                onPressed: () => ctrl.updateMaskOverlay(
                                  mask.copyWith(keyframes: const []),
                                ),
                                child: const Text('Clear'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PenPolygonPad extends StatelessWidget {
  const _PenPolygonPad({
    required this.points,
    required this.onChanged,
  });

  final List<Offset> points;
  final ValueChanged<List<Offset>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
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
              const Icon(Icons.edit_rounded, size: 15, color: EditorTheme.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Pen Tool (${points.length} points)',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: points.isEmpty
                    ? null
                    : () => onChanged(points.sublist(0, points.length - 1)),
                child: const Text('Undo', style: TextStyle(fontSize: 11)),
              ),
              TextButton(
                onPressed: points.isEmpty ? null : () => onChanged(const []),
                child: const Text('Reset', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          const Text(
            'Tap inside the pad below to place custom mask corners (3+ points).',
            style: TextStyle(fontSize: 10.5, color: EditorTheme.textSecondary),
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (_, box) {
              final w = box.maxWidth;
              const h = 110.0;
              return GestureDetector(
                onTapDown: (d) {
                  final nx = (d.localPosition.dx / w).clamp(0.02, 0.98);
                  final ny = (d.localPosition.dy / h).clamp(0.02, 0.98);
                  onChanged([...points, Offset(nx, ny)]);
                },
                child: Container(
                  width: w,
                  height: h,
                  decoration: BoxDecoration(
                    color: EditorTheme.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: EditorTheme.border),
                  ),
                  child: CustomPaint(
                    painter: _PenPadPainter(points),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PenPadPainter extends CustomPainter {
  const _PenPadPainter(this.points);

  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final path = Path()
      ..moveTo(points.first.dx * size.width, points.first.dy * size.height);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx * size.width, points[i].dy * size.height);
    }
    if (points.length >= 3) {
      path.close();
      canvas.drawPath(
        path,
        Paint()..color = EditorTheme.accent.withValues(alpha: 0.25),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = EditorTheme.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    for (final p in points) {
      canvas.drawCircle(
        Offset(p.dx * size.width, p.dy * size.height),
        4.2,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PenPadPainter oldDelegate) =>
      oldDelegate.points != points;
}
