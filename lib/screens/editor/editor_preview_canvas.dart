part of '../editor_screen.dart';

extension _EditorPreviewCanvasExt on _EditorScreenState {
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
                      colorFilter: _buildColorFilter(activeAdj),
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
                          : Center(
                              child: _hasMissingMedia
                                  ? Container(
                                      margin: const EdgeInsets.all(20),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 18, vertical: 14),
                                      decoration: BoxDecoration(
                                        color: EditorTheme.surfaceElevated,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: EditorTheme.warning,
                                          width: 1.2,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.link_off_rounded,
                                            size: 36,
                                            color: EditorTheme.warning,
                                          ),
                                          const SizedBox(height: 8),
                                          const Text(
                                            'Media Link Missing',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            (_missingMediaPath ?? '').isEmpty
                                                ? 'Original video could not be loaded.'
                                                : (_missingMediaPath!
                                                    .split(RegExp(r'[/\\]'))
                                                    .last),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: EditorTheme.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          FilledButton.icon(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: EditorTheme.accent,
                                              foregroundColor: Colors.black,
                                            ),
                                            onPressed: () =>
                                                _relinkMissingVideo(editor),
                                            icon: const Icon(
                                                Icons.link_rounded, size: 18),
                                            label: const Text(
                                              'Relink Video',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : const Icon(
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
                    // Keyframed Blur / Pixelate / Hide Box Privacy Masks
                    MaskOverlayLayer(
                      masks: project.masks,
                      playheadMs: editor.playheadMs,
                      onTapMask: (mask) => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: EditorTheme.surface,
                        builder: (_) => MaskEditorSheet(maskId: mask.id),
                      ),
                      onUpdateMask: editor.updateMaskOverlay,
                    ),
                    // Draggable & Editable Text overlays (pure text by default; optional styled background)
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
                          child: _buildStyledTextOverlay(overlay),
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


  Widget _buildStyledTextOverlay(TextOverlay overlay) {
    final display = overlay.formattedText;
    final align = switch (overlay.textAlign) {
      TextAlignMode.left => TextAlign.left,
      TextAlignMode.center => TextAlign.center,
      TextAlignMode.right => TextAlign.right,
    };
    final decorations = <TextDecoration>[];
    if (overlay.isUnderline) decorations.add(TextDecoration.underline);
    if (overlay.isStrikethrough) decorations.add(TextDecoration.lineThrough);
    final decoration = decorations.isEmpty
        ? TextDecoration.none
        : TextDecoration.combine(decorations);

    final shadows = overlay.shadowBlur > 0
        ? [
            Shadow(
              blurRadius: overlay.shadowBlur,
              color: overlay.shadowColor.withValues(alpha: 0.85),
              offset: Offset(overlay.shadowOffsetX, overlay.shadowOffsetY),
            ),
          ]
        : const <Shadow>[];

    final family = overlay.fontFamily.trim().isEmpty
        ? null
        : overlay.fontFamily.trim();

    final baseStyle = TextStyle(
      color: overlay.color,
      fontSize: overlay.fontSize,
      fontFamily: family,
      fontWeight: overlay.isBold ? FontWeight.bold : FontWeight.w400,
      fontStyle: overlay.isItalic ? FontStyle.italic : FontStyle.normal,
      letterSpacing: overlay.letterSpacing,
      height: overlay.lineHeight.clamp(0.8, 2.2),
      decoration: decoration,
      decorationColor: overlay.color,
      shadows: shadows,
    );

    final textWidget = overlay.strokeWidth > 0
        ? Stack(
            children: [
              Text(
                display,
                textAlign: align,
                style: baseStyle.copyWith(
                  shadows: shadows,
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = overlay.strokeWidth * 2
                    ..strokeJoin = StrokeJoin.round
                    ..color = overlay.strokeColor,
                ),
              ),
              Text(
                display,
                textAlign: align,
                style: baseStyle.copyWith(shadows: const []),
              ),
            ],
          )
        : Text(
            display,
            textAlign: align,
            style: baseStyle,
          );

    Widget content;
    if (!overlay.showBackground) {
      content = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: textWidget,
      );
    } else {
      final op = overlay.bgOpacity.clamp(0.05, 1.0);
      final customBorder = overlay.bgBorderWidth > 0
          ? Border.all(
              color: overlay.bgBorderColor.withValues(alpha: op.clamp(0.4, 1.0)),
              width: overlay.bgBorderWidth.clamp(0.5, 6.0),
            )
          : null;
      final radius = overlay.bgBorderRadius.clamp(0.0, 40.0);
      BoxDecoration bgDecoration;
      switch (overlay.bgStyle) {
        case TextBgStyle.solid:
          bgDecoration = BoxDecoration(
            color: overlay.bgColor.withValues(alpha: op),
            borderRadius: BorderRadius.circular(radius),
            border: customBorder,
          );
          break;
        case TextBgStyle.pill:
          bgDecoration = BoxDecoration(
            color: overlay.bgColor.withValues(alpha: op),
            borderRadius: BorderRadius.circular(999),
            border: customBorder,
          );
          break;
        case TextBgStyle.outline:
          bgDecoration = BoxDecoration(
            color: overlay.bgColor.withValues(alpha: (op * 0.25).clamp(0.0, 0.5)),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: overlay.bgBorderWidth > 0
                  ? overlay.bgBorderColor.withValues(alpha: op.clamp(0.4, 1.0))
                  : overlay.bgColor.withValues(alpha: op.clamp(0.4, 1.0)),
              width: overlay.bgBorderWidth > 0 ? overlay.bgBorderWidth : 2,
            ),
          );
          break;
        case TextBgStyle.glass:
          bgDecoration = BoxDecoration(
            color: overlay.bgColor.withValues(alpha: (op * 0.45).clamp(0.08, 0.7)),
            borderRadius: BorderRadius.circular(radius),
            border: customBorder ??
                Border.all(
                  color: Colors.white.withValues(alpha: 0.28),
                  width: 1,
                ),
          );
          break;
      }
      content = Container(
        padding: EdgeInsets.symmetric(
          horizontal: overlay.bgPaddingX.clamp(4.0, 40.0),
          vertical: overlay.bgPaddingY.clamp(2.0, 28.0),
        ),
        decoration: bgDecoration,
        child: textWidget,
      );
    }

    if (overlay.rotationDeg.abs() > 0.2) {
      content = Transform.rotate(
        angle: overlay.rotationDeg * math.pi / 180.0,
        child: content,
      );
    }

    if (overlay.opacity < 0.99) {
      content = Opacity(
        opacity: overlay.opacity.clamp(0.1, 1.0),
        child: content,
      );
    }

    return content;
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

}
