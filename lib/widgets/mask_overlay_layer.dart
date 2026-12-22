import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../models/timeline_models.dart';

/// Renders all active keyframed Blur / Pixelate / Hide Box masks on top of the
/// video preview canvas with direct drag-to-move, corner resize, circle, oval,
/// rounded, box, and custom Pen Polygon clipping.
class MaskOverlayLayer extends StatelessWidget {
  const MaskOverlayLayer({
    super.key,
    required this.masks,
    required this.playheadMs,
    required this.onTapMask,
    required this.onUpdateMask,
  });

  final List<MaskOverlay> masks;
  final int playheadMs;
  final ValueChanged<MaskOverlay> onTapMask;
  final ValueChanged<MaskOverlay> onUpdateMask;

  Widget _clipShape(MaskOverlay mask, Widget child) {
    switch (mask.shape) {
      case MaskShape.oval:
        return ClipOval(child: child);
      case MaskShape.circle:
        return ClipPath(
          clipper: const _CircleClipper(),
          child: child,
        );
      case MaskShape.polygon:
        return ClipPath(
          clipper: _PolygonMaskClipper(mask.polygonPoints),
          child: child,
        );
      case MaskShape.rounded:
        return ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: child,
        );
      case MaskShape.rect:
        return ClipRect(child: child);
    }
  }

  Widget _buildMaskBody(MaskOverlay mask) {
    final pct = mask.intensity.clamp(0.0, 1.0);
    final sigma = (pct * 48.0).clamp(0.0, 48.0);
    switch (mask.effectType) {
      case MaskEffectType.blur:
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: Container(
            color: pct >= 0.85
                ? Colors.black.withValues(alpha: ((pct - 0.85) / 0.15) * 0.55)
                : Colors.white.withValues(alpha: 0.03),
          ),
        );
      case MaskEffectType.pixelate:
        final tileSize = (4.0 + pct * 22.0).clamp(4.0, 26.0);
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma * 0.8, sigmaY: sigma * 0.8),
          child: CustomPaint(
            painter: _MosaicGridPainter(
              tileSize: tileSize,
              opacity: (0.15 + pct * 0.82).clamp(0.15, 0.97),
            ),
            child: const SizedBox.expand(),
          ),
        );
      case MaskEffectType.solid:
        return Container(
          color: Color(mask.colorValue).withValues(alpha: pct.clamp(0.05, 1.0)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = masks
        .where((m) => playheadMs >= m.startTimeMs && playheadMs <= m.endTimeMs)
        .toList();
    if (active.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (_, box) {
        final cw = box.maxWidth;
        final ch = box.maxHeight;
        if (cw <= 0 || ch <= 0) return const SizedBox.shrink();

        return Stack(
          fit: StackFit.expand,
          children: active.map((mask) {
            final sample = mask.sampleAt(playheadMs);
            double w = (sample.widthRatio * cw).clamp(28.0, cw);
            double h = (sample.heightRatio * ch).clamp(28.0, ch);
            if (mask.shape == MaskShape.circle) {
              final d = math.min(w, h);
              w = d;
              h = d;
            }
            final left = (sample.xRatio * cw - w / 2).clamp(0.0, cw - w);
            final top = (sample.yRatio * ch - h / 2).clamp(0.0, ch - h);

            return Positioned(
              left: left,
              top: top,
              width: w,
              height: h,
              child: GestureDetector(
                onTap: () => onTapMask(mask),
                onPanUpdate: (d) {
                  final nx = (sample.xRatio + d.delta.dx / cw).clamp(0.05, 0.95);
                  final ny = (sample.yRatio + d.delta.dy / ch).clamp(0.05, 0.95);
                  onUpdateMask(
                    mask.copyWith(xRatio: nx, yRatio: ny),
                  );
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _clipShape(mask, _buildMaskBody(mask)),
                    IgnorePointer(
                      child: mask.shape == MaskShape.polygon
                          ? CustomPaint(
                              painter: _PolygonBorderPainter(mask.polygonPoints),
                            )
                          : Container(
                              decoration: BoxDecoration(
                                borderRadius: (mask.shape == MaskShape.oval ||
                                        mask.shape == MaskShape.circle)
                                    ? BorderRadius.circular(999)
                                    : (mask.shape == MaskShape.rounded
                                        ? BorderRadius.circular(14)
                                        : BorderRadius.zero),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.55),
                                  width: 1.1,
                                ),
                              ),
                            ),
                    ),
                    Positioned(
                      top: 3,
                      left: 4,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${mask.effectType.label} ${(mask.intensity * 100).round()}%'
                            '${mask.keyframes.isEmpty ? '' : ' ◆${mask.keyframes.length}'}',
                            style: const TextStyle(
                              fontSize: 8.5,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: GestureDetector(
                        onPanUpdate: (d) {
                          final nw = (sample.widthRatio + d.delta.dx / cw)
                              .clamp(0.08, 0.95);
                          final nh = (sample.heightRatio + d.delta.dy / ch)
                              .clamp(0.08, 0.95);
                          onUpdateMask(
                            mask.copyWith(widthRatio: nw, heightRatio: nh),
                          );
                        },
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Icon(
                            Icons.open_in_full_rounded,
                            size: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _CircleClipper extends CustomClipper<Path> {
  const _CircleClipper();

  @override
  Path getClip(Size size) {
    final radius = math.min(size.width, size.height) / 2;
    return Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(size.width / 2, size.height / 2),
          radius: radius,
        ),
      );
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _PolygonMaskClipper extends CustomClipper<Path> {
  const _PolygonMaskClipper(this.points);

  final List<Offset> points;

  @override
  Path getClip(Size size) {
    final pts = points.length >= 3
        ? points
        : const [
            Offset(0.15, 0.1),
            Offset(0.85, 0.1),
            Offset(0.95, 0.85),
            Offset(0.05, 0.85),
          ];
    final path = Path()
      ..moveTo(pts.first.dx * size.width, pts.first.dy * size.height);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx * size.width, pts[i].dy * size.height);
    }
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _PolygonMaskClipper oldClipper) =>
      oldClipper.points != points;
}

class _PolygonBorderPainter extends CustomPainter {
  const _PolygonBorderPainter(this.points);

  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    final pts = points.length >= 3
        ? points
        : const [
            Offset(0.15, 0.1),
            Offset(0.85, 0.1),
            Offset(0.95, 0.85),
            Offset(0.05, 0.85),
          ];
    final path = Path()
      ..moveTo(pts.first.dx * size.width, pts.first.dy * size.height);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx * size.width, pts[i].dy * size.height);
    }
    path.close();
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PolygonBorderPainter oldDelegate) =>
      oldDelegate.points != points;
}

class _MosaicGridPainter extends CustomPainter {
  const _MosaicGridPainter({
    required this.tileSize,
    required this.opacity,
  });

  final double tileSize;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final light = Paint()..color = Colors.white.withValues(alpha: opacity * 0.45);
    final dark = Paint()..color = Colors.black.withValues(alpha: opacity * 0.6);
    final cols = (size.width / tileSize).ceil();
    final rows = (size.height / tileSize).ceil();
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final rect = Rect.fromLTWH(
          c * tileSize,
          r * tileSize,
          tileSize,
          tileSize,
        );
        canvas.drawRect(rect, (r + c).isEven ? light : dark);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MosaicGridPainter oldDelegate) =>
      oldDelegate.tileSize != tileSize || oldDelegate.opacity != opacity;
}
