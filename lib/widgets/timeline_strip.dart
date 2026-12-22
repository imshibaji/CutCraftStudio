import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../models/timeline_models.dart';
import '../services/video_engine_channel.dart';
import '../theme/editor_theme.dart';

class TimelineStrip extends StatefulWidget {
  const TimelineStrip({
    super.key,
    required this.clips,
    required this.selectedClipIndex,
    required this.playheadMs,
    required this.totalDurationMs,
    required this.timelineZoom,
    required this.thumbnails,
    required this.audioWaveform,
    required this.canDeleteSelected,
    required this.onClipSelected,
    required this.onSeek,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFitZoom,
    required this.onTrimDelta,
    required this.onSplitAtPlayhead,
    required this.onDeleteSelected,
    this.onMoveClipEarlier,
    this.onMoveClipLater,
    this.onDemoteClipToTrack,
    this.onFlipMainWithOverlayTrack,
    required this.onDropTransition,
    this.textOverlays = const [],
    this.overlayTracks = const [],
    this.videoTrackHeight = 56.0,
    this.audioTrackHeight = 46.0,
    this.overlayTrackHeight = 36.0,
    this.textTrackHeight = 28.0,
    this.onTextOverlayTap,
    this.onTextOverlayShift,
    this.onTextOverlayTrim,
    this.onTextOverlayMoveTrack,
    this.onTextOverlayMoveTo,
    this.onOverlayTrackTap,
    this.onOverlayTrackShift,
    this.onOverlayTrackTrim,
    this.onOverlayTrackMoveTrack,
    this.onOverlayTrackMoveTo,
    this.onResizeVideoTrack,
    this.onResizeAudioTrack,
    this.onResizeOverlayTrack,
    this.onResizeTextTrack,
    this.onMatchBgmVolume,
    this.overlayThumbnails = const {},
    this.sourceThumbnails = const {},
    this.overlayWaveforms = const {},
    this.lockedTracks = const {},
    this.hiddenTracks = const {},
    this.onToggleTrackLock,
    this.onToggleTrackVisibility,
    this.isMainAudioMuted = false,
    this.onToggleMainAudioMute,
    this.mutedAudioTracks = const {},
    this.onToggleAudioTrackMute,
    this.onOpenTrackFx,
    this.onOpenAudioTrackFx,
    this.onSwapTrackLayers,
    this.markersMs = const [],
    this.onAddMarker,
    this.onRemoveMarker,
    this.selectedOverlayId,
  });

  final List<VideoClip> clips;
  final int selectedClipIndex;
  final int playheadMs;
  final int totalDurationMs;
  final double timelineZoom;
  final List<Uint8List> thumbnails;
  final List<double> audioWaveform;
  final bool canDeleteSelected;
  final ValueChanged<int> onClipSelected;
  final ValueChanged<int> onSeek;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFitZoom;
  final void Function({int startDeltaMs, int endDeltaMs}) onTrimDelta;
  final VoidCallback onSplitAtPlayhead;
  final VoidCallback onDeleteSelected;
  final VoidCallback? onMoveClipEarlier;
  final VoidCallback? onMoveClipLater;
  final ValueChanged<int>? onDemoteClipToTrack;
  final ValueChanged<int>? onFlipMainWithOverlayTrack;
  final void Function(int clipIndex, TransitionType type) onDropTransition;
  final List<TextOverlay> textOverlays;
  final List<OverlayTrackItem> overlayTracks;
  final double videoTrackHeight;
  final double audioTrackHeight;
  final double overlayTrackHeight;
  final double textTrackHeight;
  final ValueChanged<TextOverlay>? onTextOverlayTap;
  final void Function(String id, int deltaMs)? onTextOverlayShift;
  final void Function(String id, {int startDeltaMs, int endDeltaMs})? onTextOverlayTrim;
  final void Function(String id, int trackDelta)? onTextOverlayMoveTrack;
  final void Function(String id, int targetTrackIndex, int targetStartTimeMs)? onTextOverlayMoveTo;
  final ValueChanged<OverlayTrackItem>? onOverlayTrackTap;
  final void Function(String id, int deltaMs)? onOverlayTrackShift;
  final void Function(String id, {int startDeltaMs, int endDeltaMs})? onOverlayTrackTrim;
  final void Function(String id, int trackDelta)? onOverlayTrackMoveTrack;
  final void Function(String id, int targetTrackIndex, int targetStartTimeMs)? onOverlayTrackMoveTo;
  final ValueChanged<double>? onResizeVideoTrack;
  final ValueChanged<double>? onResizeAudioTrack;
  final ValueChanged<double>? onResizeOverlayTrack;
  final ValueChanged<double>? onResizeTextTrack;
  final VoidCallback? onMatchBgmVolume;
  final Map<String, List<Uint8List>> overlayThumbnails;
  final Map<String, List<Uint8List>> sourceThumbnails;
  final Map<String, List<double>> overlayWaveforms;
  final Set<int> lockedTracks;
  final Set<int> hiddenTracks;
  final ValueChanged<int>? onToggleTrackLock;
  final ValueChanged<int>? onToggleTrackVisibility;
  final bool isMainAudioMuted;
  final VoidCallback? onToggleMainAudioMute;
  final Set<int> mutedAudioTracks;
  final ValueChanged<int>? onToggleAudioTrackMute;
  final VoidCallback? onOpenTrackFx;
  final VoidCallback? onOpenAudioTrackFx;
  final void Function(int fromTrackIndex, int toTrackIndex)? onSwapTrackLayers;
  final List<int> markersMs;
  final VoidCallback? onAddMarker;
  final ValueChanged<int>? onRemoveMarker;
  final String? selectedOverlayId;

  String _formatTimecode(int ms) {
    final safe = ms < 0 ? 0 : ms;
    final totalSeconds = safe ~/ 1000;
    final h = (totalSeconds ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    final frames = (((safe % 1000) * 30) ~/ 1000).toString().padLeft(2, '0');
    return '$h:$m:$s:$frames';
  }

  String _formatMs(int ms) {
    final d = Duration(milliseconds: ms);
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final tenths = ((ms % 1000) / 100).floor();
    return h > 0 ? '$h:$m:$s.$tenths' : '$m:$s.$tenths';
  }

  String _formatShortSec(int ms) {
    final d = Duration(milliseconds: ms);
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  State<TimelineStrip> createState() => _TimelineStripState();
}

class _DragHighlightData {
  const _DragHighlightData(this.kind, this.trackIdx, this.isFree);
  final String kind;
  final int trackIdx;
  final bool isFree;
}

class _TimelineStripState extends State<TimelineStrip> {
  final ValueNotifier<_DragHighlightData?> _dragHighlight =
      ValueNotifier<_DragHighlightData?>(null);

  @override
  void dispose() {
    _dragHighlight.dispose();
    super.dispose();
  }

  void _setDragHighlight(String kind, int? trackIdx, bool canDrop) {
    final prev = _dragHighlight.value;
    if (trackIdx == null) {
      if (prev != null) _dragHighlight.value = null;
      return;
    }
    if (prev != null &&
        prev.kind == kind &&
        prev.trackIdx == trackIdx &&
        prev.isFree == canDrop) {
      return;
    }
    _dragHighlight.value = _DragHighlightData(kind, trackIdx, canDrop);
  }

  void _clearDragHighlight() {
    if (_dragHighlight.value != null) {
      _dragHighlight.value = null;
    }
  }

  List<VideoClip> get clips => widget.clips;
  int get selectedClipIndex => widget.selectedClipIndex;
  int get playheadMs => widget.playheadMs;
  int get totalDurationMs => widget.totalDurationMs;
  double get timelineZoom => widget.timelineZoom;
  List<Uint8List> get thumbnails => widget.thumbnails;
  List<double> get audioWaveform => widget.audioWaveform;
  bool get canDeleteSelected => widget.canDeleteSelected;
  ValueChanged<int> get onClipSelected => widget.onClipSelected;
  ValueChanged<int> get onSeek => widget.onSeek;
  VoidCallback get onZoomIn => widget.onZoomIn;
  VoidCallback get onZoomOut => widget.onZoomOut;
  VoidCallback get onFitZoom => widget.onFitZoom;
  void Function({int startDeltaMs, int endDeltaMs}) get onTrimDelta => widget.onTrimDelta;
  VoidCallback get onSplitAtPlayhead => widget.onSplitAtPlayhead;
  VoidCallback get onDeleteSelected => widget.onDeleteSelected;
  VoidCallback? get onMoveClipEarlier => widget.onMoveClipEarlier;
  VoidCallback? get onMoveClipLater => widget.onMoveClipLater;
  ValueChanged<int>? get onDemoteClipToTrack => widget.onDemoteClipToTrack;
  ValueChanged<int>? get onFlipMainWithOverlayTrack => widget.onFlipMainWithOverlayTrack;
  void Function(int clipIndex, TransitionType type) get onDropTransition => widget.onDropTransition;
  List<TextOverlay> get textOverlays => widget.textOverlays;
  List<OverlayTrackItem> get overlayTracks => widget.overlayTracks;
  double get videoTrackHeight => widget.videoTrackHeight;
  double get audioTrackHeight => widget.audioTrackHeight;
  double get overlayTrackHeight => widget.overlayTrackHeight;
  double get textTrackHeight => widget.textTrackHeight;
  ValueChanged<TextOverlay>? get onTextOverlayTap => widget.onTextOverlayTap;
  void Function(String id, int deltaMs)? get onTextOverlayShift => widget.onTextOverlayShift;
  void Function(String id, {int startDeltaMs, int endDeltaMs})? get onTextOverlayTrim => widget.onTextOverlayTrim;
  void Function(String id, int trackDelta)? get onTextOverlayMoveTrack => widget.onTextOverlayMoveTrack;
  void Function(String id, int targetTrackIndex, int targetStartTimeMs)? get onTextOverlayMoveTo => widget.onTextOverlayMoveTo;
  ValueChanged<OverlayTrackItem>? get onOverlayTrackTap => widget.onOverlayTrackTap;
  void Function(String id, int deltaMs)? get onOverlayTrackShift => widget.onOverlayTrackShift;
  void Function(String id, {int startDeltaMs, int endDeltaMs})? get onOverlayTrackTrim => widget.onOverlayTrackTrim;
  void Function(String id, int trackDelta)? get onOverlayTrackMoveTrack => widget.onOverlayTrackMoveTrack;
  void Function(String id, int targetTrackIndex, int targetStartTimeMs)? get onOverlayTrackMoveTo => widget.onOverlayTrackMoveTo;
  ValueChanged<double>? get onResizeVideoTrack => widget.onResizeVideoTrack;
  ValueChanged<double>? get onResizeAudioTrack => widget.onResizeAudioTrack;
  ValueChanged<double>? get onResizeOverlayTrack => widget.onResizeOverlayTrack;
  ValueChanged<double>? get onResizeTextTrack => widget.onResizeTextTrack;
  VoidCallback? get onMatchBgmVolume => widget.onMatchBgmVolume;
  Map<String, List<Uint8List>> get overlayThumbnails => widget.overlayThumbnails;
  Map<String, List<Uint8List>> get sourceThumbnails => widget.sourceThumbnails;
  Map<String, List<double>> get overlayWaveforms => widget.overlayWaveforms;
  Set<int> get lockedTracks => widget.lockedTracks;
  Set<int> get hiddenTracks => widget.hiddenTracks;
  ValueChanged<int>? get onToggleTrackLock => widget.onToggleTrackLock;
  ValueChanged<int>? get onToggleTrackVisibility => widget.onToggleTrackVisibility;
  bool get isMainAudioMuted => widget.isMainAudioMuted;
  VoidCallback? get onToggleMainAudioMute => widget.onToggleMainAudioMute;
  Set<int> get mutedAudioTracks => widget.mutedAudioTracks;
  ValueChanged<int>? get onToggleAudioTrackMute => widget.onToggleAudioTrackMute;
  VoidCallback? get onOpenTrackFx => widget.onOpenTrackFx;
  VoidCallback? get onOpenAudioTrackFx => widget.onOpenAudioTrackFx;
  void Function(int fromTrackIndex, int toTrackIndex)? get onSwapTrackLayers => widget.onSwapTrackLayers;
  List<int> get markersMs => widget.markersMs;
  VoidCallback? get onAddMarker => widget.onAddMarker;
  ValueChanged<int>? get onRemoveMarker => widget.onRemoveMarker;
  String? get selectedOverlayId => widget.selectedOverlayId;

  String _formatTimecode(int ms) => widget._formatTimecode(ms);
  String _formatMs(int ms) => widget._formatMs(ms);
  String _formatShortSec(int ms) => widget._formatShortSec(ms);

  bool _isTextSlotFree(int targetTrack, int startMs, int endMs, String excludeId) {
    if (targetTrack < 0 || targetTrack > 19) return false;
    return !textOverlays.any((o) {
      if (o.id == excludeId) return false;
      if (o.trackIndex != targetTrack) return false;
      return startMs < o.endTimeMs && endMs > o.startTimeMs;
    });
  }

  bool _isOverlaySlotFree(
    OverlayTrackType type,
    int targetTrack,
    int startMs,
    int endMs,
    String excludeId,
  ) {
    if (targetTrack < 0 || targetTrack > 19) return false;
    final lockKey = type == OverlayTrackType.audio ? 100 + targetTrack : targetTrack + 2;
    if (lockedTracks.contains(lockKey)) return false;
    return !overlayTracks.any((t) {
      if (t.id == excludeId) return false;
      if (t.type != type) return false;
      if (t.trackIndex != targetTrack) return false;
      return startMs < t.endTimeMs && endMs > t.startTimeMs;
    });
  }

  Widget _buildHighlightedLane({
    required String kind,
    required int trkIdx,
    required double height,
    required Widget child,
  }) {
    // Full-row highlight removed per UX preference — keep track lanes clean;
    // Green/Red placeability signaling renders only on the floating ghost card.
    return SizedBox(height: height, child: child);
  }

  @override
  Widget build(BuildContext context) {
    final safeTotal = totalDurationMs <= 0 ? 1000 : totalDurationMs;
    final visualTrackIndices = overlayTracks
        .where((t) => t.type == OverlayTrackType.video || t.type == OverlayTrackType.image)
        .map((t) => t.trackIndex)
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a)); // Highest layer on top!
    final audioTrackIndices = overlayTracks
        .where((t) => t.type == OverlayTrackType.audio)
        .map((t) => t.trackIndex)
        .toSet()
        .toList()
      ..sort();
    final textTrackIndices = textOverlays
        .map((t) => t.trackIndex)
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a)); // Highest text layer on top!
    final progress = (playheadMs / safeTotal).clamp(0.0, 1.0);
    final fallbackSamples = audioWaveform.isNotEmpty
        ? audioWaveform
        : VideoEngineChannel.buildFallbackWaveform(
            clips.isNotEmpty ? clips.first.sourcePath : 'cutcraft',
            sampleCount: 120,
          );

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: EditorTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EditorTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Time + Clip Indicator + Cut / Delete / Zoom Bar
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    size: 13,
                    color: EditorTheme.accent,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formatMs(playheadMs),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: EditorTheme.accent,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    ' / ${_formatMs(totalDurationMs)}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: EditorTheme.textSecondary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (clips.length > 1) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: EditorTheme.accentSoft,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: EditorTheme.accent.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        'Clip ${selectedClipIndex + 1}/${clips.length}',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: EditorTheme.accent,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Reorder selected cut clip earlier / later on T1
                      _ActionChipBtn(
                        icon: Icons.arrow_back_rounded,
                        label: '',
                        enabled: clips.length > 1 && selectedClipIndex > 0 && onMoveClipEarlier != null,
                        color: EditorTheme.textPrimary,
                        onTap: () => onMoveClipEarlier?.call(),
                      ),
                      const SizedBox(width: 4),
                      _ActionChipBtn(
                        icon: Icons.arrow_forward_rounded,
                        label: '',
                        enabled: clips.length > 1 && selectedClipIndex < clips.length - 1 && onMoveClipLater != null,
                        color: EditorTheme.textPrimary,
                        onTap: () => onMoveClipLater?.call(),
                      ),
                      if (onDemoteClipToTrack != null) ...[
                        const SizedBox(width: 5),
                        _ActionChipBtn(
                          icon: Icons.north_east_rounded,
                          label: 'V2',
                          enabled: clips.length > 1,
                          color: EditorTheme.secondary,
                          onTap: () => onDemoteClipToTrack?.call(0),
                        ),
                        const SizedBox(width: 4),
                        _ActionChipBtn(
                          icon: Icons.north_east_rounded,
                          label: 'V3',
                          enabled: clips.length > 1,
                          color: EditorTheme.secondary,
                          onTap: () => onDemoteClipToTrack?.call(1),
                        ),
                        const SizedBox(width: 3),
                        PopupMenuButton<int>(
                          tooltip: 'অন্য ট্র্যাকে শিফট করুন (T2–T6)',
                          padding: EdgeInsets.zero,
                          color: EditorTheme.surfaceElevated,
                          onSelected: (ti) => onDemoteClipToTrack?.call(ti),
                          itemBuilder: (_) => [
                            for (int ti = 0; ti < 5; ti++)
                              PopupMenuItem<int>(
                                value: ti,
                                child: Text(
                                  'Move to T${ti + 2}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: EditorTheme.textPrimary,
                                  ),
                                ),
                              ),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: EditorTheme.surfaceElevated,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: clips.length > 1
                                    ? EditorTheme.secondary.withValues(alpha: 0.5)
                                    : EditorTheme.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.layers_rounded,
                                  size: 12,
                                  color: clips.length > 1
                                      ? EditorTheme.secondary
                                      : EditorTheme.textSecondary.withValues(alpha: 0.5),
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  'T+',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: clips.length > 1
                                        ? EditorTheme.secondary
                                        : EditorTheme.textSecondary.withValues(alpha: 0.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (onFlipMainWithOverlayTrack != null && visualTrackIndices.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        PopupMenuButton<int>(
                          tooltip: 'T1-এর সাথে অন্য ট্র্যাক সুইচ/ফ্লিপ করুন',
                          padding: EdgeInsets.zero,
                          color: EditorTheme.surfaceElevated,
                          onSelected: (ti) => onFlipMainWithOverlayTrack?.call(ti),
                          itemBuilder: (_) => [
                            for (final ti in visualTrackIndices)
                              PopupMenuItem<int>(
                                value: ti,
                                child: Text(
                                  'Flip V1 ⇄ V${ti + 2}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: EditorTheme.textPrimary,
                                  ),
                                ),
                              ),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: EditorTheme.surfaceElevated,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: EditorTheme.accent.withValues(alpha: 0.55),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.swap_vert_rounded,
                                  size: 12,
                                  color: EditorTheme.accent,
                                ),
                                SizedBox(width: 2),
                                Text(
                                  'Flip',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: EditorTheme.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 5),
                  // Cut / Split at exact playhead
                  _ActionChipBtn(
                    icon: Icons.content_cut_rounded,
                    label: 'Cut',
                    enabled: true,
                    color: EditorTheme.textPrimary,
                    onTap: onSplitAtPlayhead,
                  ),
                  const SizedBox(width: 5),
                  // Delete selected cut clip
                  _ActionChipBtn(
                    icon: Icons.delete_outline_rounded,
                    label: 'Delete',
                    enabled: canDeleteSelected,
                    color: EditorTheme.accent,
                    onTap: onDeleteSelected,
                  ),
                  const SizedBox(width: 6),
                  _MiniIconBtn(
                    icon: Icons.remove_rounded,
                    tooltip: 'Zoom Out Timeline',
                    onTap: onZoomOut,
                  ),
                  InkWell(
                    onTap: onFitZoom,
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Text(
                        '${timelineZoom.toStringAsFixed(1)}x',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: EditorTheme.secondary,
                        ),
                      ),
                    ),
                  ),
                  _MiniIconBtn(
                    icon: Icons.add_rounded,
                    tooltip: 'Zoom In / Expand Timeline',
                    onTap: onZoomIn,
                  ),
                  _MiniIconBtn(
                    icon: Icons.fit_screen_rounded,
                    tooltip: 'Fit Full Overview',
                    onTap: onFitZoom,
                  ),
                ],
              ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          const _TransitionPaletteBar(),
          const SizedBox(height: 6),

          // Full-Timeline Overview Mini-Map with Cut Seam Markers
          _OverviewMiniMap(
            clips: clips,
            selectedClipIndex: selectedClipIndex,
            playheadRatio: progress,
            totalDurationMs: safeTotal,
            onSeekRatio: (r) => onSeek((r * safeTotal).round()),
          ),
          const SizedBox(height: 6),

          // Scrollable Zoomable Precision Multi-Track Area
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  const SizedBox(height: 22),
                  ...textTrackIndices.map((trkIdx) => Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: _TrackLabelBadge(
                          icon: Icons.text_fields_rounded,
                          label: trkIdx == 0 ? 'TXT' : 'TXT${trkIdx + 1}',
                          height: textTrackHeight,
                          color: const Color(0xFFF59E0B),
                          onResizeVertical: onResizeTextTrack,
                        ),
                      )),
                  ...visualTrackIndices.map((trkIdx) {
                    final num = trkIdx + 2;
                    final trkItems = overlayTracks.where(
                      (t) =>
                          (t.type == OverlayTrackType.video ||
                              t.type == OverlayTrackType.image) &&
                          t.trackIndex == trkIdx,
                    );
                    final hasCombinedAV = trkItems.any(
                      (t) =>
                          t.type == OverlayTrackType.video &&
                          !t.isAudioDetached &&
                          !t.isMuted,
                    );
                    final badgeLabel = hasCombinedAV ? 'T$num' : 'V$num';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: DragTarget<int>(
                        onAcceptWithDetails: (d) =>
                            onSwapTrackLayers?.call(d.data, trkIdx),
                        builder: (ctx, cands, _) {
                          final badge = _TrackLabelBadge(
                            icon: Icons.drag_indicator_rounded,
                            label: badgeLabel,
                            height: overlayTrackHeight,
                            color: cands.isNotEmpty
                                ? EditorTheme.accent
                                : const Color(0xFF0D9488),
                            onResizeVertical: onResizeOverlayTrack,
                            isLocked: lockedTracks.contains(num),
                            isHidden: hiddenTracks.contains(num),
                            onToggleLock: () => onToggleTrackLock?.call(num),
                            onToggleVisibility: () =>
                                onToggleTrackVisibility?.call(num),
                            onOpenFx: onOpenTrackFx,
                          );
                          return Draggable<int>(
                            data: trkIdx,
                            feedback: Material(
                              color: Colors.transparent,
                              child: Opacity(opacity: 0.85, child: badge),
                            ),
                            childWhenDragging: Opacity(opacity: 0.35, child: badge),
                            child: badge,
                          );
                        },
                      ),
                    );
                  }),
                  _TrackLabelBadge(
                    icon: Icons.videocam_outlined,
                    label: 'V1',
                    height: videoTrackHeight,
                    color: const Color(0xFF14B8A6),
                    onResizeVertical: onResizeVideoTrack,
                    isLocked: lockedTracks.contains(1),
                    isHidden: hiddenTracks.contains(1),
                    onToggleLock: () => onToggleTrackLock?.call(1),
                    onToggleVisibility: () => onToggleTrackVisibility?.call(1),
                    onOpenFx: onOpenTrackFx,
                  ),
                  const SizedBox(height: 5),
                  _TrackLabelBadge(
                    icon: Icons.graphic_eq_rounded,
                    label: 'A1',
                    height: audioTrackHeight,
                    color: EditorTheme.secondary,
                    onResizeVertical: onResizeAudioTrack,
                    isAudioTrack: true,
                    isLocked: lockedTracks.contains(99),
                    isHidden: isMainAudioMuted,
                    onToggleLock: () => onToggleTrackLock?.call(99),
                    onToggleVisibility: () => onToggleMainAudioMute?.call(),
                    onOpenFx: onOpenAudioTrackFx ?? onOpenTrackFx,
                  ),
                  ...audioTrackIndices.map((trkIdx) => Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: _TrackLabelBadge(
                      icon: Icons.music_note_rounded,
                      label: 'A${trkIdx + 2}',
                      height: overlayTrackHeight,
                      color: const Color(0xFF14B8A6),
                      onResizeVertical: onResizeOverlayTrack,
                      isAudioTrack: true,
                      isLocked: lockedTracks.contains(100 + trkIdx),
                      isHidden: mutedAudioTracks.contains(trkIdx),
                      onToggleLock: () => onToggleTrackLock?.call(100 + trkIdx),
                      onToggleVisibility: () => onToggleAudioTrackMute?.call(trkIdx),
                      onOpenFx: onOpenAudioTrackFx ?? onOpenTrackFx,
                    ),
                  )),
                ],
              ),
              const SizedBox(width: 6),

              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final viewportWidth = constraints.maxWidth;
                    final contentWidth =
                        math.max(viewportWidth, viewportWidth * timelineZoom);
                    final msPerPixel = safeTotal / contentWidth;

                    // Compute EXACT pixel start/width for every clip so cut seams
                    // align pixel-for-pixel with the playhead cursor!
                    final clipRects = <_ClipLayout>[];
                    double cursorMs = 0;
                    for (int i = 0; i < clips.length; i++) {
                      final clip = clips[i];
                      final startX = (cursorMs / safeTotal) * contentWidth;
                      cursorMs += clip.effectiveDurationMs;
                      final endX = (cursorMs / safeTotal) * contentWidth;
                      clipRects.add(
                        _ClipLayout(
                          index: i,
                          clip: clip,
                          left: startX,
                          width: math.max(4.0, endX - startX),
                        ),
                      );
                    }

                    return _CenteredPlayheadScroller(
                      viewportWidth: viewportWidth,
                      contentWidth: contentWidth,
                      totalDurationMs: safeTotal,
                      playheadMs: playheadMs,
                      onSeek: onSeek,
                      child: SizedBox(
                        width: contentWidth,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTapDown: (d) {
                            final r = (d.localPosition.dx / contentWidth)
                                .clamp(0.0, 1.0);
                            onSeek((r * safeTotal).round());
                          },
                          child: Stack(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // 1. Dynamic Time Ruler (drag here to scrub frame-by-frame!)
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTapDown: (d) {
                                      final r = (d.localPosition.dx / contentWidth)
                                          .clamp(0.0, 1.0);
                                      onSeek((r * safeTotal).round());
                                    },
                                    onHorizontalDragUpdate: (d) {
                                      final r = (d.localPosition.dx / contentWidth)
                                          .clamp(0.0, 1.0);
                                      onSeek((r * safeTotal).round());
                                    },
                                    child: SizedBox(
                                      height: 28,
                                      child: CustomPaint(
                                        painter: _TimeRulerPainter(
                                          totalDurationMs: safeTotal,
                                          zoom: timelineZoom,
                                          labelFormatter: _formatShortSec,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),

                                  // 1b. Separate non-overlapping Text / Title Tracks (TXT, TXT2, ...)
                                  ...textTrackIndices.map((trkIdx) => Padding(
                                        padding: const EdgeInsets.only(bottom: 5),
                                        child: _buildHighlightedLane(
                                          kind: 'text',
                                          trkIdx: trkIdx,
                                          height: textTrackHeight,
                                          child: Stack(
                                            children: textOverlays
                                                .where((ov) => ov.trackIndex == trkIdx)
                                                .map((ov) {
                                              final left = (ov.startTimeMs / safeTotal) * contentWidth;
                                              final width = math.max(
                                                26.0,
                                                ((ov.endTimeMs - ov.startTimeMs) / safeTotal) * contentWidth,
                                              );
                                              final dur = ov.endTimeMs - ov.startTimeMs;
                                              return Positioned(
                                                left: left.clamp(0.0, math.max(0.0, contentWidth - 16)),
                                                width: width,
                                                top: 0,
                                                bottom: 0,
                                                child: _ResizableTimelineBlock(
                                                  label: ov.text,
                                                  color: const Color(0xFF3B5BDB),
                                                  icon: Icons.title_rounded,
                                                  tooltipMessage: '${ov.text}\nTrack: ${trkIdx == 0 ? 'TXT' : 'TXT${trkIdx + 1}'}\nStart Time: ${_formatTimecode(ov.startTimeMs)}\nEnd Time: ${_formatTimecode(ov.endTimeMs)}\nDuration: ${_formatTimecode(dur)}',
                                                  onTap: () => onTextOverlayTap?.call(ov),
                                                  onMoveDeltaPx: (dx) => onTextOverlayShift?.call(
                                                    ov.id,
                                                    (dx * msPerPixel).round(),
                                                  ),
                                                  onTrimStartDeltaPx: (dx) => onTextOverlayTrim?.call(
                                                    ov.id,
                                                    startDeltaMs: (dx * msPerPixel).round(),
                                                  ),
                                                  onTrimEndDeltaPx: (dx) => onTextOverlayTrim?.call(
                                                    ov.id,
                                                    endDeltaMs: (dx * msPerPixel).round(),
                                                  ),
                                                  onMoveTrackDelta: (delta) =>
                                                      onTextOverlayMoveTrack?.call(ov.id, delta),
                                                  trackDragConfig: _TrackDragConfig(
                                                    currentTrackIndex: ov.trackIndex,
                                                    rowStepPx: textTrackHeight + 5,
                                                    invertVerticalDirection: true,
                                                    trackLabelBuilder: (t) => t == 0 ? 'TXT' : 'TXT${t + 1}',
                                                    canDropAt: (targetTrack, dxPx) {
                                                      final nextStart = (ov.startTimeMs + (dxPx * msPerPixel).round())
                                                          .clamp(0, (safeTotal - dur).clamp(0, safeTotal));
                                                      return _isTextSlotFree(targetTrack, nextStart, nextStart + dur, ov.id);
                                                    },
                                                    onPreviewChanged: (targetTrack, canDrop) =>
                                                        _setDragHighlight('text', targetTrack, canDrop),
                                                    onCommitDrop: (targetTrack, dxPx) {
                                                      _clearDragHighlight();
                                                      final nextStart = (ov.startTimeMs + (dxPx * msPerPixel).round())
                                                          .clamp(0, (safeTotal - dur).clamp(0, safeTotal));
                                                      if (onTextOverlayMoveTo != null) {
                                                        onTextOverlayMoveTo!(ov.id, targetTrack, nextStart);
                                                      } else {
                                                        onTextOverlayMoveTrack?.call(ov.id, targetTrack - ov.trackIndex);
                                                      }
                                                    },
                                                    onDragEndClear: _clearDragHighlight,
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                        ),
                                      )),

                                  // 1c. Separate row per video/image layer (T2, T3, T4...)
                                  ...visualTrackIndices.map((trkIdx) => Padding(
                                    padding: const EdgeInsets.only(bottom: 5),
                                    child: _buildHighlightedLane(
                                      kind: 'visual',
                                      trkIdx: trkIdx,
                                      height: overlayTrackHeight,
                                      child: Stack(
                                        children: overlayTracks
                                            .where((t) =>
                                                (t.type == OverlayTrackType.video ||
                                                    t.type == OverlayTrackType.image) &&
                                                t.trackIndex == trkIdx)
                                            .map((item) {
                                          final left = (item.startTimeMs / safeTotal) * contentWidth;
                                          final width = math.max(
                                            28.0,
                                            ((item.endTimeMs - item.startTimeMs) / safeTotal) * contentWidth,
                                          );
                                          final dur = item.endTimeMs - item.startTimeMs;
                                          return Positioned(
                                            left: left.clamp(0.0, math.max(0.0, contentWidth - 16)),
                                            width: width,
                                            top: 0,
                                            bottom: 0,
                                            child: _ResizableTimelineBlock(
                                              label: '${item.chromaKey.enabled ? "CK " : ""}${item.keyframes.isNotEmpty ? "◆${item.keyframes.length} " : ""}${item.label}',
                                              color: const Color(0xFF0D9488),
                                              isSelected: selectedOverlayId == item.id,
                                              tooltipMessage: '${item.label}\nTrack: T${item.trackIndex + 2}${item.sourceStartMs > 0 ? " (In ${_formatTimecode(item.sourceStartMs)})" : ""}\nStart Time: ${_formatTimecode(item.startTimeMs)}\nEnd Time: ${_formatTimecode(item.endTimeMs)}\nDuration: ${_formatTimecode(item.endTimeMs - item.startTimeMs)}',
                                              volumeRatio: (item.isMuted || item.isAudioDetached) ? 0.0 : item.volume.clamp(0.0, 1.0),
                                              icon: item.type == OverlayTrackType.image
                                                  ? Icons.image_rounded
                                                  : Icons.videocam_rounded,
                                              thumbnails: overlayThumbnails[item.id] ?? const [],
                                              waveform: (item.type == OverlayTrackType.video && !item.isMuted && !item.isAudioDetached)
                                                  ? (overlayWaveforms[item.id] ?? const [])
                                                  : const [],
                                              keyframeRatios: item.keyframes.map((k) {
                                                final span = (item.endTimeMs - item.startTimeMs).clamp(1, 999999999);
                                                return ((k.timeMs - item.startTimeMs) / span).clamp(0.0, 1.0);
                                              }).toList(),
                                              onTap: () => onOverlayTrackTap?.call(item),
                                              onMoveDeltaPx: (dx) => onOverlayTrackShift?.call(
                                                item.id,
                                                (dx * msPerPixel).round(),
                                              ),
                                              onTrimStartDeltaPx: (dx) => onOverlayTrackTrim?.call(
                                                item.id,
                                                startDeltaMs: (dx * msPerPixel).round(),
                                              ),
                                              onTrimEndDeltaPx: (dx) => onOverlayTrackTrim?.call(
                                                item.id,
                                                endDeltaMs: (dx * msPerPixel).round(),
                                              ),
                                              onMoveTrackDelta: (delta) =>
                                                  onOverlayTrackMoveTrack?.call(item.id, delta),
                                              trackDragConfig: _TrackDragConfig(
                                                currentTrackIndex: item.trackIndex,
                                                rowStepPx: overlayTrackHeight + 5,
                                                invertVerticalDirection: true,
                                                trackLabelBuilder: (t) => 'T${t + 2}',
                                                canDropAt: (targetTrack, dxPx) {
                                                  final nextStart = (item.startTimeMs + (dxPx * msPerPixel).round())
                                                      .clamp(0, (safeTotal - dur).clamp(0, safeTotal));
                                                  return _isOverlaySlotFree(
                                                    item.type,
                                                    targetTrack,
                                                    nextStart,
                                                    nextStart + dur,
                                                    item.id,
                                                  );
                                                },
                                                onPreviewChanged: (targetTrack, canDrop) =>
                                                    _setDragHighlight('visual', targetTrack, canDrop),
                                                onCommitDrop: (targetTrack, dxPx) {
                                                  _clearDragHighlight();
                                                  final nextStart = (item.startTimeMs + (dxPx * msPerPixel).round())
                                                      .clamp(0, (safeTotal - dur).clamp(0, safeTotal));
                                                  if (onOverlayTrackMoveTo != null) {
                                                    onOverlayTrackMoveTo!(item.id, targetTrack, nextStart);
                                                  } else {
                                                    onOverlayTrackMoveTrack?.call(item.id, targetTrack - item.trackIndex);
                                                  }
                                                },
                                                onDragEndClear: _clearDragHighlight,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  )),

                                  // 2. Precision Video Frame Track with EXACT cut seams & slim trim handles
                                  SizedBox(
                                    height: videoTrackHeight,
                                    child: Stack(
                                      children: clipRects.map((layout) {
                                        final clip = layout.clip;
                                        final isSelected =
                                            layout.index == selectedClipIndex;
                                        final frameCount = math.max(
                                          1,
                                          math.min(28, (layout.width / 46).ceil()),
                                        );

                                        // Slice thumbnails strictly to this clip's source range
                                        final startRatio = (clip.trimStartMs /
                                                math.max(1, clip.sourceDurationMs))
                                            .clamp(0.0, 0.98);
                                        final endRatio = (clip.trimEndMs /
                                                math.max(1, clip.sourceDurationMs))
                                            .clamp(startRatio + 0.02, 1.0);
                                        final perSource = sourceThumbnails[clip.sourcePath];
                                        final clipThumbs = (perSource != null && perSource.isNotEmpty)
                                            ? _sliceList(perSource, startRatio, endRatio)
                                            : (thumbnails.isEmpty
                                                ? const <Uint8List>[]
                                                : _sliceList(thumbnails, startRatio, endRatio));

                                        return Positioned(
                                          left: layout.left,
                                          width: layout.width,
                                          top: 0,
                                          bottom: 0,
                                          child: GestureDetector(
                                            onTap: () =>
                                                onClipSelected(layout.index),
                                            child: Stack(
                                              clipBehavior: Clip.none,
                                              fit: StackFit.expand,
                                              children: [
                                                // Main clip body with crisp 1px cut seam gap + DragTarget for transitions
                                                DragTarget<TransitionType>(
                                                  onAcceptWithDetails: (details) =>
                                                      onDropTransition(
                                                    layout.index,
                                                    details.data,
                                                  ),
                                                  builder: (ctx, candidates, _) {
                                                    final isHovering =
                                                        candidates.isNotEmpty;
                                                    return Container(
                                                  margin: EdgeInsets.zero,
                                                  clipBehavior: Clip.antiAlias,
                                                  child: Stack(
                                                    fit: StackFit.expand,
                                                    children: [
                                                      _VideoFilmstripRow(
                                                        thumbnails: clipThumbs,
                                                        frameCount: frameCount,
                                                      ),
                                                      if (layout.width > 54)
                                                        Positioned(
                                                          left: isSelected ? 8 : 4,
                                                          bottom: 2,
                                                          child: Container(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                              horizontal: 4,
                                                              vertical: 0.5,
                                                            ),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: Colors.black
                                                                  .withValues(
                                                                      alpha: 0.72),
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(3),
                                                            ),
                                                            child: Text(
                                                              '${_formatShortSec(clip.effectiveDurationMs)} • ${clip.speed.toStringAsFixed(2)}x'
                                                              '${clip.adjustments.filterPreset != "none" ? " • ${clip.adjustments.filterPreset.toUpperCase()}" : ""}'
                                                              '${clip.transitionIn != TransitionType.none ? " • ⇄${clip.transitionIn.label}" : ""}',
                                                              style:
                                                                  const TextStyle(
                                                                fontSize: 8.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                color:
                                                                    Colors.white,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  decoration: isHovering
                                                      ? BoxDecoration(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(4),
                                                          color: EditorTheme
                                                              .surfaceElevated,
                                                          border: Border.all(
                                                            color: EditorTheme
                                                                .secondary,
                                                            width: 2.2,
                                                          ),
                                                        )
                                                      : BoxDecoration(
                                                          borderRadius:
                                                              BorderRadius.zero,
                                                          color: EditorTheme
                                                              .surfaceElevated,
                                                          border: isSelected
                                                              ? Border.all(
                                                                  color: EditorTheme
                                                                      .accent,
                                                                  width: 1.0,
                                                                )
                                                              : Border(
                                                                  left: BorderSide(
                                                                    color: Colors
                                                                        .white
                                                                        .withValues(
                                                                            alpha:
                                                                                0.28),
                                                                    width: 0.4,
                                                                  ),
                                                                  right: BorderSide(
                                                                    color: Colors
                                                                        .white
                                                                        .withValues(
                                                                            alpha:
                                                                                0.28),
                                                                    width: 0.4,
                                                                  ),
                                                                ),
                                                        ),
                                                );
                                                  },
                                                ),

                                                // Slim 5px Left Trim Handle with 18px invisible hit zone
                                                if (isSelected)
                                                  Positioned(
                                                    left: -6,
                                                    top: 0,
                                                    bottom: 0,
                                                    width: 18,
                                                    child: GestureDetector(
                                                      behavior: HitTestBehavior
                                                          .translucent,
                                                      onHorizontalDragUpdate:
                                                          (d) {
                                                        onTrimDelta(
                                                          startDeltaMs:
                                                              (d.delta.dx *
                                                                      msPerPixel)
                                                                  .round(),
                                                        );
                                                      },
                                                      child: const Align(
                                                        alignment:
                                                            Alignment.center,
                                                        child: _SlimTrimHandle(
                                                          isLeft: true,
                                                        ),
                                                      ),
                                                    ),
                                                  ),

                                                // Slim 5px Right Trim Handle with 18px invisible hit zone
                                                if (isSelected)
                                                  Positioned(
                                                    right: -6,
                                                    top: 0,
                                                    bottom: 0,
                                                    width: 18,
                                                    child: GestureDetector(
                                                      behavior: HitTestBehavior
                                                          .translucent,
                                                      onHorizontalDragUpdate:
                                                          (d) {
                                                        onTrimDelta(
                                                          endDeltaMs:
                                                              (d.delta.dx *
                                                                      msPerPixel)
                                                                  .round(),
                                                        );
                                                      },
                                                      child: const Align(
                                                        alignment:
                                                            Alignment.center,
                                                        child: _SlimTrimHandle(
                                                          isLeft: false,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                  const SizedBox(height: 5),

                                  // 3. Precision CapCut-Style Audio Waveform Track aligned to exact cut seams
                                  SizedBox(
                                    height: audioTrackHeight,
                                    child: Stack(
                                      children: clipRects.map((layout) {
                                        final clip = layout.clip;
                                        final isSelected =
                                            layout.index == selectedClipIndex;

                                        final startRatio = (clip.trimStartMs /
                                                math.max(1, clip.sourceDurationMs))
                                            .clamp(0.0, 0.98);
                                        final endRatio = (clip.trimEndMs /
                                                math.max(1, clip.sourceDurationMs))
                                            .clamp(startRatio + 0.02, 1.0);
                                        final clipSamples = _sliceList(
                                          fallbackSamples,
                                          startRatio,
                                          endRatio,
                                        );

                                        return Positioned(
                                          left: layout.left,
                                          width: layout.width,
                                          top: 0,
                                          bottom: 0,
                                          child: GestureDetector(
                                            onTap: () =>
                                                onClipSelected(layout.index),
                                            child: Container(
                                              margin: const EdgeInsets.symmetric(
                                                horizontal: 0.75,
                                              ),
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 2,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                                color: clip.isMuted
                                                    ? const Color(0xFF1A1D24)
                                                    : const Color(0xFF06201E),
                                                border: Border.all(
                                                  color: isSelected
                                                      ? EditorTheme.secondary
                                                      : Colors.white
                                                          .withValues(alpha: 0.14),
                                                  width: isSelected ? 1.2 : 0.75,
                                                ),
                                              ),
                                              child: Stack(
                                                fit: StackFit.expand,
                                                children: [
                                                  CustomPaint(
                                                    painter:
                                                        _CapCutWaveformPainter(
                                                      samples: clipSamples,
                                                      isMuted: clip.isMuted,
                                                      volume: clip.volume,
                                                    ),
                                                  ),
                                                  if (layout.width > 48)
                                                    Positioned(
                                                      right: 3,
                                                      top: 1.5,
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 3.5,
                                                          vertical: 0.5,
                                                        ),
                                                        decoration: BoxDecoration(
                                                          color: Colors.black
                                                              .withValues(
                                                                  alpha: 0.62),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(3),
                                                        ),
                                                        child: Text(
                                                          clip.isMuted
                                                              ? 'MUTED'
                                                              : (clip.denoiseStrength > 0.01
                                                                  ? 'DN ${(clip.denoiseStrength * 100).round()}%'
                                                                  : (clip.audioEffect != AudioEffectType.none
                                                                      ? clip.audioEffect.label
                                                                      : (clip.volume <= 0.001
                                                                          ? '-∞ dB'
                                                                          : '${(20 * (math.log(clip.volume) / math.ln10)) >= 0 ? '+' : ''}${(20 * (math.log(clip.volume) / math.ln10)).toStringAsFixed(1)} dB'))),
                                                          style: TextStyle(
                                                            fontSize: 7.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: clip.isMuted
                                                                ? EditorTheme
                                                                    .warning
                                                                : const Color(
                                                                    0xFF22D3EE),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                  ...audioTrackIndices.map((trkIdx) => Padding(
                                    padding: const EdgeInsets.only(top: 5),
                                    child: _buildHighlightedLane(
                                      kind: 'audio',
                                      trkIdx: trkIdx,
                                      height: overlayTrackHeight,
                                      child: Stack(
                                        children: overlayTracks
                                            .where((t) =>
                                                t.type == OverlayTrackType.audio &&
                                                t.trackIndex == trkIdx)
                                            .map((item) {
                                          final left = (item.startTimeMs / safeTotal) * contentWidth;
                                          final width = math.max(
                                            28.0,
                                            ((item.endTimeMs - item.startTimeMs) / safeTotal) * contentWidth,
                                          );
                                          final dur = item.endTimeMs - item.startTimeMs;
                                          return Positioned(
                                            left: left.clamp(0.0, math.max(0.0, contentWidth - 16)),
                                            width: width,
                                            top: 0,
                                            bottom: 0,
                                            child: _ResizableTimelineBlock(
                                              label: '${item.label} • ${item.isMuted ? "MUTE" : "${(item.volume * 100).round()}%"}',
                                              color: const Color(0xFF14B8A6),
                                              isSelected: selectedOverlayId == item.id,
                                              tooltipMessage: '${item.label}\nStart Time: ${_formatTimecode(item.startTimeMs)}\nEnd Time: ${_formatTimecode(item.endTimeMs)}\nDuration: ${_formatTimecode(item.endTimeMs - item.startTimeMs)}',
                                              volumeRatio: item.isMuted ? 0.0 : item.volume.clamp(0.0, 1.0),
                                              icon: Icons.music_note_rounded,
                                              waveform: overlayWaveforms[item.id] ?? const [],
                                              onTap: () => onOverlayTrackTap?.call(item),
                                              onMoveDeltaPx: (dx) => onOverlayTrackShift?.call(
                                                item.id,
                                                (dx * msPerPixel).round(),
                                              ),
                                              onTrimStartDeltaPx: (dx) => onOverlayTrackTrim?.call(
                                                item.id,
                                                startDeltaMs: (dx * msPerPixel).round(),
                                              ),
                                              onTrimEndDeltaPx: (dx) => onOverlayTrackTrim?.call(
                                                item.id,
                                                endDeltaMs: (dx * msPerPixel).round(),
                                              ),
                                              onMoveTrackDelta: (delta) =>
                                                  onOverlayTrackMoveTrack?.call(item.id, delta),
                                              trackDragConfig: _TrackDragConfig(
                                                currentTrackIndex: item.trackIndex,
                                                rowStepPx: overlayTrackHeight + 5,
                                                invertVerticalDirection: false,
                                                trackLabelBuilder: (t) => 'A${t + 1}',
                                                canDropAt: (targetTrack, dxPx) {
                                                  final nextStart = (item.startTimeMs + (dxPx * msPerPixel).round())
                                                      .clamp(0, (safeTotal - dur).clamp(0, safeTotal));
                                                  return _isOverlaySlotFree(
                                                    OverlayTrackType.audio,
                                                    targetTrack,
                                                    nextStart,
                                                    nextStart + dur,
                                                    item.id,
                                                  );
                                                },
                                                onPreviewChanged: (targetTrack, canDrop) =>
                                                    _setDragHighlight('audio', targetTrack, canDrop),
                                                onCommitDrop: (targetTrack, dxPx) {
                                                  _clearDragHighlight();
                                                  final nextStart = (item.startTimeMs + (dxPx * msPerPixel).round())
                                                      .clamp(0, (safeTotal - dur).clamp(0, safeTotal));
                                                  if (onOverlayTrackMoveTo != null) {
                                                    onOverlayTrackMoveTo!(item.id, targetTrack, nextStart);
                                                  } else {
                                                    onOverlayTrackMoveTrack?.call(item.id, targetTrack - item.trackIndex);
                                                  }
                                                },
                                                onDragEndClear: _clearDragHighlight,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  )),
                                ],
                              ),

                              // Interactive Cut-Seam Drag-and-Drop Transition Zones between clips
                              ...clipRects.skip(1).map(
                                    (layout) => Positioned(
                                      left: layout.left - 11,
                                      width: 22,
                                      top: 22,
                                      bottom: 0,
                                      child: DragTarget<TransitionType>(
                                        onAcceptWithDetails: (details) =>
                                            onDropTransition(
                                          layout.index,
                                          details.data,
                                        ),
                                        builder: (ctx, candidates, _) {
                                          final hovering = candidates.isNotEmpty;
                                          final hasTr =
                                              layout.clip.transitionIn !=
                                                  TransitionType.none;
                                          return GestureDetector(
                                            onTap: () =>
                                                onClipSelected(layout.index),
                                            child: Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                Container(
                                                  width: hovering ? 4 : 1.2,
                                                  color: hovering
                                                      ? EditorTheme.secondary
                                                      : (hasTr
                                                          ? EditorTheme.accent
                                                          : Colors.white
                                                              .withValues(
                                                                  alpha: 0.55)),
                                                ),
                                                if (hovering || hasTr)
                                                  Positioned(
                                                    top: 18,
                                                    child: Container(
                                                      width: 18,
                                                      height: 18,
                                                      decoration: BoxDecoration(
                                                        color: hovering
                                                            ? EditorTheme
                                                                .secondary
                                                            : EditorTheme.accent,
                                                        shape: BoxShape.circle,
                                                        border: Border.all(
                                                          color: Colors.white,
                                                          width: 1.2,
                                                        ),
                                                      ),
                                                      child: const Icon(
                                                        Icons
                                                            .compare_arrows_rounded,
                                                        size: 11,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),

                              // Timeline Marker Pins & Thin Guide Lines
                              ...markersMs.map((ms) {
                                final mx = (ms / safeTotal) * contentWidth;
                                return Positioned(
                                  left: mx - 6,
                                  top: 0,
                                  bottom: 0,
                                  width: 12,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.translucent,
                                    onTap: () => onSeek(ms),
                                    onLongPress: () => onRemoveMarker?.call(ms),
                                    child: Tooltip(
                                      message: 'Marker ${_formatTimecode(ms)}\nTap to jump • Long-press to remove',
                                      child: Column(
                                        children: [
                                          Container(
                                            width: 9,
                                            height: 11,
                                            decoration: const BoxDecoration(
                                              color: Color(0xFFF59E0B),
                                              borderRadius: BorderRadius.vertical(
                                                bottom: Radius.circular(4),
                                              ),
                                            ),
                                            child: const Center(
                                              child: Icon(
                                                Icons.bookmark_rounded,
                                                size: 7.5,
                                                color: Colors.black,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Container(
                                              width: 0.8,
                                              color: const Color(0xAAF59E0B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),


                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),

        ],
      ),
    );
  }

  static List<T> _sliceList<T>(
    List<T> source,
    double startRatio,
    double endRatio,
  ) {
    if (source.isEmpty) return const [];
    final sIdx = (startRatio * source.length).floor().clamp(0, source.length - 1);
    final eIdx = (endRatio * source.length).ceil().clamp(sIdx + 1, source.length);
    return source.sublist(sIdx, eIdx);
  }
}

class _ClipLayout {
  const _ClipLayout({
    required this.index,
    required this.clip,
    required this.left,
    required this.width,
  });

  final int index;
  final VideoClip clip;
  final double left;
  final double width;
}

class _ActionChipBtn extends StatelessWidget {
  const _ActionChipBtn({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        enabled ? color : EditorTheme.textSecondary.withValues(alpha: 0.4);
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: EditorTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: enabled
                ? color.withValues(alpha: 0.45)
                : EditorTheme.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: effectiveColor),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: effectiveColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewMiniMap extends StatelessWidget {
  const _OverviewMiniMap({
    required this.clips,
    required this.selectedClipIndex,
    required this.playheadRatio,
    required this.totalDurationMs,
    required this.onSeekRatio,
  });

  final List<VideoClip> clips;
  final int selectedClipIndex;
  final double playheadRatio;
  final int totalDurationMs;
  final ValueChanged<double> onSeekRatio;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        double cursorMs = 0;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => onSeekRatio((d.localPosition.dx / w).clamp(0.0, 1.0)),
          onHorizontalDragUpdate: (d) =>
              onSeekRatio((d.localPosition.dx / w).clamp(0.0, 1.0)),
          child: Container(
            height: 10,
            decoration: BoxDecoration(
              color: EditorTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: EditorTheme.border),
            ),
            child: Stack(
              children: [
                ...List.generate(clips.length, (i) {
                  final clip = clips[i];
                  final left = (cursorMs / totalDurationMs) * w;
                  cursorMs += clip.effectiveDurationMs;
                  final right = (cursorMs / totalDurationMs) * w;
                  final isSelected = i == selectedClipIndex;
                  return Positioned(
                    left: left + 0.5,
                    width: math.max(2.0, right - left - 1.0),
                    top: 1,
                    bottom: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? EditorTheme.accent
                            : EditorTheme.accent.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  );
                }),
                Positioned(
                  left: (w * playheadRatio - 1).clamp(0.0, w - 2),
                  top: 0,
                  bottom: 0,
                  child: Container(
                    width: 2,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SlimTrimHandle extends StatelessWidget {
  const _SlimTrimHandle({required this.isLeft});

  final bool isLeft;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      decoration: BoxDecoration(
        color: EditorTheme.accent,
        borderRadius: BorderRadius.horizontal(
          left: isLeft ? const Radius.circular(3) : Radius.zero,
          right: !isLeft ? const Radius.circular(3) : Radius.zero,
        ),
      ),
      child: Center(
        child: Container(
          width: 1.5,
          height: 16,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(1),
          ),
        ),
      ),
    );
  }
}

class _MiniIconBtn extends StatelessWidget {
  const _MiniIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Icon(icon, size: 15, color: EditorTheme.textPrimary),
        ),
      ),
    );
  }
}

class _TrackLabelBadge extends StatelessWidget {
  const _TrackLabelBadge({
    required this.icon,
    required this.label,
    required this.height,
    required this.color,
    this.onResizeVertical,
    this.isLocked = false,
    this.isHidden = false,
    this.isAudioTrack = false,
    this.onToggleLock,
    this.onToggleVisibility,
    this.onOpenFx,
  });

  final IconData icon;
  final String label;
  final double height;
  final Color color;
  final ValueChanged<double>? onResizeVertical;
  final bool isLocked;
  final bool isHidden;
  final bool isAudioTrack;
  final VoidCallback? onToggleLock;
  final VoidCallback? onToggleVisibility;
  final VoidCallback? onOpenFx;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: onResizeVertical == null
          ? null
          : (details) => onResizeVertical!(details.delta.dy),
      child: Container(
        width: 72,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1D24),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: EditorTheme.border.withValues(alpha: 0.7)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 11, color: color),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: EditorTheme.textPrimary.withValues(alpha: 0.92),
                    ),
                  ),
                ],
              ),
              if (onToggleLock != null || onToggleVisibility != null) ...[
                const SizedBox(height: 3),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: onToggleLock,
                      child: Icon(
                        isLocked ? Icons.lock_rounded : Icons.lock_open_outlined,
                        size: 12,
                        color: isLocked ? const Color(0xFFF59E0B) : EditorTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: onOpenFx,
                      child: const Icon(
                        Icons.auto_fix_high_outlined,
                        size: 12,
                        color: EditorTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: onToggleVisibility,
                      child: Icon(
                        isAudioTrack
                            ? (isHidden ? Icons.volume_off_rounded : Icons.volume_up_rounded)
                            : (isHidden ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                        size: 12,
                        color: isHidden
                            ? (isAudioTrack ? const Color(0xFFF59E0B) : Colors.redAccent)
                            : EditorTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackDragConfig {
  const _TrackDragConfig({
    required this.currentTrackIndex,
    required this.rowStepPx,
    required this.invertVerticalDirection,
    required this.trackLabelBuilder,
    required this.canDropAt,
    required this.onPreviewChanged,
    required this.onCommitDrop,
    required this.onDragEndClear,
  });

  final int currentTrackIndex;
  final double rowStepPx;
  final bool invertVerticalDirection;
  final String Function(int trackIndex) trackLabelBuilder;
  final bool Function(int targetTrackIndex, double deltaXPx) canDropAt;
  final void Function(int? targetTrackIndex, bool canDrop) onPreviewChanged;
  final void Function(int targetTrackIndex, double deltaXPx) onCommitDrop;
  final VoidCallback onDragEndClear;
}

class _ResizableTimelineBlock extends StatefulWidget {
  const _ResizableTimelineBlock({
    required this.label,
    required this.color,
    required this.icon,
    required this.onTap,
    required this.onMoveDeltaPx,
    required this.onTrimStartDeltaPx,
    required this.onTrimEndDeltaPx,
    this.onMoveTrackDelta,
    this.trackDragConfig,
    this.thumbnails = const [],
    this.waveform = const [],
    this.keyframeRatios = const [],
    this.tooltipMessage,
    this.volumeRatio = 0.7,
    this.isSelected = false,
  });

  final String label;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  final ValueChanged<double> onMoveDeltaPx;
  final ValueChanged<double> onTrimStartDeltaPx;
  final ValueChanged<double> onTrimEndDeltaPx;
  final ValueChanged<int>? onMoveTrackDelta;
  final _TrackDragConfig? trackDragConfig;
  final List<Uint8List> thumbnails;
  final List<double> waveform;
  final List<double> keyframeRatios;
  final String? tooltipMessage;
  final double volumeRatio;
  final bool isSelected;

  @override
  State<_ResizableTimelineBlock> createState() => _ResizableTimelineBlockState();
}

class _ResizableTimelineBlockState extends State<_ResizableTimelineBlock> {
  OverlayEntry? _ghostEntry;
  bool _isDraggingTrack = false;
  bool _modeLockedHorizontal = false;
  bool _modeDecided = false;
  Offset _startGlobalPos = Offset.zero;
  Offset _currentGlobalPos = Offset.zero;
  int _targetTrack = 0;
  bool _canDrop = true;
  double _accumDx = 0.0;

  @override
  void dispose() {
    _removeGhost();
    super.dispose();
  }

  void _removeGhost() {
    _ghostEntry?.remove();
    _ghostEntry = null;
  }

  void _onPanStart(DragStartDetails d) {
    _startGlobalPos = d.globalPosition;
    _currentGlobalPos = d.globalPosition;
    _accumDx = 0.0;
    _modeDecided = false;
    _modeLockedHorizontal = false;
    final cfg = widget.trackDragConfig;
    if (cfg != null) {
      _targetTrack = cfg.currentTrackIndex;
      _canDrop = true;
    }
  }

  void _onPanUpdate(DragUpdateDetails d) {
    final cfg = widget.trackDragConfig;
    _currentGlobalPos = d.globalPosition;
    final totalDx = _currentGlobalPos.dx - _startGlobalPos.dx;
    final totalDy = _currentGlobalPos.dy - _startGlobalPos.dy;
    _accumDx = totalDx;

    if (cfg == null) {
      widget.onMoveDeltaPx(d.delta.dx);
      return;
    }

    final step = cfg.rowStepPx <= 0 ? 32.0 : cfg.rowStepPx;
    final rawSteps = (totalDy / step).round();
    final trackDelta = cfg.invertVerticalDirection ? -rawSteps : rawSteps;
    final nextTrack = (cfg.currentTrackIndex + trackDelta).clamp(0, 19);
    final movingToOtherTrack = nextTrack != cfg.currentTrackIndex;

    _targetTrack = nextTrack;
    _canDrop = cfg.canDropAt(_targetTrack, _accumDx);

    if (!movingToOtherTrack) {
      // Smooth SOLID horizontal movement along the current track row (no distracting ghost).
      if (_isDraggingTrack) {
        _removeGhost();
        setState(() => _isDraggingTrack = false);
      }
      widget.onMoveDeltaPx(d.delta.dx);
      return;
    }

    // Show ghost thumbnail ONLY when dragging onto another track row!
    if (!_isDraggingTrack) {
      setState(() => _isDraggingTrack = true);
      _showGhostOverlay();
    } else {
      _ghostEntry?.markNeedsBuild();
    }
  }

  void _onPanEnd() {
    final cfg = widget.trackDragConfig;
    _removeGhost();
    final wasDraggingTrack = _isDraggingTrack;
    _modeDecided = false;
    _modeLockedHorizontal = false;
    if (mounted && _isDraggingTrack) {
      setState(() => _isDraggingTrack = false);
    }
    if (cfg == null || !wasDraggingTrack) {
      cfg?.onDragEndClear();
      return;
    }
    final movedTrack = _targetTrack != cfg.currentTrackIndex;
    if (movedTrack && _canDrop) {
      cfg.onCommitDrop(_targetTrack, _accumDx);
    } else {
      // Not placeable (Red) -> cleanly snap back to original track!
      cfg.onDragEndClear();
    }
  }

  void _onPanCancel() {
    _removeGhost();
    _modeDecided = false;
    _modeLockedHorizontal = false;
    if (mounted && _isDraggingTrack) {
      setState(() => _isDraggingTrack = false);
    }
    widget.trackDragConfig?.onDragEndClear();
  }

  void _showGhostOverlay() {
    _removeGhost();
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    _ghostEntry = OverlayEntry(
      builder: (_) {
        final cfg = widget.trackDragConfig;
        final signalColor = _canDrop ? const Color(0xFF10B981) : const Color(0xFFEF4444);
        final statusText = cfg == null
            ? (_canDrop ? '✓ Placeable' : '✕ Occupied')
            : (_canDrop
                ? '✓ Placeable • ${cfg.trackLabelBuilder(_targetTrack)}'
                : '✕ Occupied • ${cfg.trackLabelBuilder(_targetTrack)}');
        final hasThumb = widget.thumbnails.isNotEmpty;
        return Positioned(
          left: _currentGlobalPos.dx - 70,
          top: _currentGlobalPos.dy - 46,
          child: IgnorePointer(
            child: Material(
              color: Colors.transparent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    margin: const EdgeInsets.only(bottom: 3),
                    decoration: BoxDecoration(
                      color: signalColor,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                    child: Text(
                      statusText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: 0.88,
                    child: Container(
                      width: 150,
                      height: 36,
                      decoration: BoxDecoration(
                        color: widget.color.withValues(alpha: 0.38),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: signalColor, width: 2.0),
                        boxShadow: [
                          BoxShadow(
                            color: signalColor.withValues(alpha: 0.45),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (hasThumb)
                            Opacity(
                              opacity: 0.65,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: widget.thumbnails
                                    .take(4)
                                    .map((bytes) => Expanded(
                                          child: Image.memory(
                                            bytes,
                                            fit: BoxFit.cover,
                                            gaplessPlayback: true,
                                          ),
                                        ))
                                    .toList(),
                              ),
                            )
                          else if (widget.waveform.isNotEmpty)
                            CustomPaint(
                              painter: _MiniWaveformPainter(
                                samples: widget.waveform,
                                color: signalColor.withValues(alpha: 0.75),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            alignment: Alignment.centerLeft,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.black.withValues(alpha: 0.62),
                                  Colors.black.withValues(alpha: 0.18),
                                ],
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(widget.icon, size: 12, color: Colors.white),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    widget.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    overlay.insert(_ghostEntry!);
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final color = widget.color;
    final icon = widget.icon;
    final onTap = widget.onTap;
    final onMoveDeltaPx = widget.onMoveDeltaPx;
    final onTrimStartDeltaPx = widget.onTrimStartDeltaPx;
    final onTrimEndDeltaPx = widget.onTrimEndDeltaPx;
    final thumbnails = widget.thumbnails;
    final waveform = widget.waveform;
    final keyframeRatios = widget.keyframeRatios;
    final tooltipMessage = widget.tooltipMessage;
    final volumeRatio = widget.volumeRatio;
    final isSelected = widget.isSelected;
    final block = GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: (d) => onMoveDeltaPx(d.delta.dx),
      child: Opacity(
        opacity: _isDraggingTrack ? 0.35 : 1.0,
        child: Container(
          decoration: BoxDecoration(
            color: color.withValues(alpha: isSelected ? 0.34 : 0.24),
            borderRadius: BorderRadius.circular(1.5),
            border: Border.all(
              color: _isDraggingTrack
                  ? (_canDrop ? const Color(0xFF10B981) : const Color(0xFFEF4444))
                  : (isSelected ? Colors.white : color.withValues(alpha: 0.85)),
              width: (_isDraggingTrack || isSelected) ? 1.4 : 0.65,
            ),
          ),
        child: Stack(
          children: [
            if (thumbnails.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: waveform.isNotEmpty ? 16 : 0,
                child: ClipRRect(
                  borderRadius: BorderRadius.vertical(
                    top: const Radius.circular(1.0),
                    bottom: Radius.circular(waveform.isNotEmpty ? 0 : 1.0),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: thumbnails
                        .map((bytes) => Expanded(
                              child: Image.memory(
                                bytes,
                                fit: BoxFit.cover,
                                gaplessPlayback: true,
                              ),
                            ))
                        .toList(),
                  ),
                ),
              ),
            if (waveform.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: thumbnails.isNotEmpty ? 15 : null,
                top: thumbnails.isNotEmpty ? null : 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A2E2B),
                    border: thumbnails.isNotEmpty
                        ? const Border(
                            top: BorderSide(color: Color(0xFF0D9488), width: 1.0),
                          )
                        : null,
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CustomPaint(
                        painter: _MiniWaveformPainter(
                          samples: waveform,
                          color: const Color(0xFF2DD4BF),
                        ),
                      ),
                      Align(
                        alignment: Alignment(0, 1.0 - (volumeRatio.clamp(0.0, 1.0) * 1.8)),
                        child: Container(
                          height: 1.0,
                          color: const Color(0xFF99F6E4).withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ...keyframeRatios.map(
              (ratio) => Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: 0,
                child: Align(
                  alignment: Alignment(ratio * 2 - 1, 0),
                  child: Transform.rotate(
                    angle: 0.785398,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBBF24),
                        border: Border.all(color: Colors.black, width: 0.7),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              left: 10,
              right: 10,
              child: ClipRect(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 12) {
                      return const SizedBox.shrink();
                    }
                    if (constraints.maxWidth < 34) {
                      return Center(
                        child: Icon(icon, size: 11, color: color),
                      );
                    }
                    return Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 11, color: color),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white.withValues(alpha: 0.95),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 10,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragUpdate: (d) => onTrimStartDeltaPx(d.delta.dx),
                child: Container(
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.85),
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 10,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragUpdate: (d) => onTrimEndDeltaPx(d.delta.dx),
                child: Container(
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.85),
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
    if (tooltipMessage == null || tooltipMessage!.isEmpty) return block;
    return Tooltip(
      message: tooltipMessage!,
      waitDuration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: const Color(0xFF1E222B),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white24),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      textStyle: const TextStyle(color: Colors.white, fontSize: 11.5, height: 1.35),
      child: block,
    );
  }
}

class _VideoFilmstripRow extends StatelessWidget {
  const _VideoFilmstripRow({
    required this.thumbnails,
    required this.frameCount,
  });

  final List<Uint8List> thumbnails;
  final int frameCount;

  @override
  Widget build(BuildContext context) {
    if (thumbnails.isNotEmpty) {
      return Row(
        children: List.generate(frameCount, (i) {
          final bytes = thumbnails[(i * thumbnails.length) ~/ frameCount];
          return Expanded(
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(
                    color: Colors.black.withValues(alpha: 0.35),
                    width: 0.5,
                  ),
                ),
              ),
              child: Image.memory(
                bytes,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                height: double.infinity,
              ),
            ),
          );
        }),
      );
    }

    return Row(
      children: List.generate(frameCount, (i) {
        return Expanded(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: i.isEven
                    ? const [Color(0xFF2B303C), Color(0xFF1F232D)]
                    : const [Color(0xFF242833), Color(0xFF1B1F28)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border(
                right: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 0.8,
                ),
              ),
            ),
            child: Center(
              child: Icon(
                Icons.movie_filter_outlined,
                size: 13,
                color: EditorTheme.textSecondary.withValues(alpha: 0.45),
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// Filmora-style dense mirrored filled-envelope audio waveform painter with:
/// - dB horizontal reference guides (-3dB, -6dB, -12dB, 0 center line)
/// - Continuous interpolated filled silhouette (sharp peaks, flat silences)
/// - Peak-level color coding (teal normal, amber loud >-3dB, red clipping >-1dB)
/// - Volume-scaled amplitude + horizontal white gain line
class _CapCutWaveformPainter extends CustomPainter {
  _CapCutWaveformPainter({
    required this.samples,
    required this.isMuted,
    this.volume = 1.0,
  });

  final List<double> samples;
  final bool isMuted;
  final double volume;

  double _sampleAt(double pos) {
    final maxIdx = samples.length - 1;
    if (maxIdx <= 0) return samples.first.clamp(0.0, 1.0);
    final clamped = pos.clamp(0.0, maxIdx.toDouble());
    final lo = clamped.floor();
    final hi = clamped.ceil();
    if (lo == hi) return samples[lo].clamp(0.0, 1.0);
    final t = clamped - lo;
    return (samples[lo] * (1.0 - t) + samples[hi] * t).clamp(0.0, 1.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty || size.width <= 0 || size.height <= 0) return;

    final centerY = size.height / 2;
    final maxHalfH = size.height * 0.45;
    final gainScale = isMuted ? 0.18 : volume.clamp(0.0, 2.0);

    // 1. Subtle horizontal dB grid lines (Filmora loudness reference)
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 0.7;
    for (final ratio in [0.25, 0.5, 0.75]) {
      final dy = maxHalfH * ratio;
      canvas.drawLine(Offset(0, centerY - dy), Offset(size.width, centerY - dy), gridPaint);
      canvas.drawLine(Offset(0, centerY + dy), Offset(size.width, centerY + dy), gridPaint);
    }

    // Center zero-crossing axis
    final axisPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 0.8;
    canvas.drawLine(Offset(0, centerY), Offset(size.width, centerY), axisPaint);

    // 2. Build dense pixel-aligned mirrored silhouette path
    final pxStep = size.width > 900 ? 2.5 : 1.75;
    final steps = (size.width / pxStep).ceil().clamp(24, 900);

    final outerPath = Path()..moveTo(0, centerY);
    final innerPath = Path()..moveTo(0, centerY);
    final bottomPts = <Offset>[];
    final innerBottomPts = <Offset>[];
    final peakMarkers = <Offset>[];
    final peakColors = <Color>[];

    for (int i = 0; i <= steps; i++) {
      final x = (i / steps) * size.width;
      final samplePos = (i / steps) * (samples.length - 1);
      final rawAmp = _sampleAt(samplePos);

      // Keep quiet silence nearly flat so silent gaps are obvious at a glance
      final scaledAmp = (rawAmp * gainScale).clamp(0.0, 1.0);
      final halfH = (scaledAmp <= 0.04 ? 0.8 : scaledAmp * maxHalfH)
          .clamp(0.8, maxHalfH);
      final coreH = (halfH * 0.54).clamp(0.5, maxHalfH * 0.62);

      outerPath.lineTo(x, centerY - halfH);
      innerPath.lineTo(x, centerY - coreH);
      bottomPts.add(Offset(x, centerY + halfH));
      innerBottomPts.add(Offset(x, centerY + coreH));

      if (!isMuted && scaledAmp >= 0.72) {
        peakMarkers.add(Offset(x, centerY - halfH));
        peakColors.add(
          scaledAmp >= 0.90
              ? const Color(0xFFEF4444) // Clipping red
              : const Color(0xFFFBBF24), // Loud amber
        );
      }
    }

    for (int i = bottomPts.length - 1; i >= 0; i--) {
      outerPath.lineTo(bottomPts[i].dx, bottomPts[i].dy);
    }
    outerPath.close();

    for (int i = innerBottomPts.length - 1; i >= 0; i--) {
      innerPath.lineTo(innerBottomPts[i].dx, innerBottomPts[i].dy);
    }
    innerPath.close();

    // 3. Fill outer silhouette with Filmora teal-emerald vertical gradient
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final outerFill = Paint()
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isMuted
            ? const [Color(0xFF64748B), Color(0xFF475569), Color(0xFF64748B)]
            : const [Color(0xFF5EEAD4), Color(0xFF0D9488), Color(0xFF5EEAD4)],
      ).createShader(rect);
    canvas.drawPath(outerPath, outerFill);

    // 4. Fill brighter RMS inner core
    final innerFill = Paint()
      ..style = PaintingStyle.fill
      ..color = isMuted
          ? const Color(0xFF94A3B8).withValues(alpha: 0.35)
          : const Color(0xFFCCFBF1).withValues(alpha: 0.72);
    canvas.drawPath(innerPath, innerFill);

    // 5. Crisp peak-outline accent stroke
    final edgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = isMuted
          ? const Color(0xFF94A3B8).withValues(alpha: 0.45)
          : const Color(0xFF2DD4BF).withValues(alpha: 0.95);
    canvas.drawPath(outerPath, edgePaint);

    // 6. Highlight hot/clipping peaks in amber/red (Filmora meter style)
    if (peakMarkers.isNotEmpty) {
      for (int i = 0; i < peakMarkers.length; i++) {
        final top = peakMarkers[i];
        final h = (centerY - top.dy).abs();
        final capPaint = Paint()
          ..color = peakColors[i]
          ..strokeWidth = pxStep.clamp(1.2, 2.2)
          ..strokeCap = StrokeCap.round;
        final capLen = (h * 0.24).clamp(2.0, 6.0);
        canvas.drawLine(top, Offset(top.dx, top.dy + capLen), capPaint);
        canvas.drawLine(
          Offset(top.dx, centerY + h),
          Offset(top.dx, centerY + h - capLen),
          capPaint,
        );
      }
    }

    // 7. Filmora-style horizontal volume gain line (0% bottom .. 100% mid-upper .. 200% top)
    if (!isMuted) {
      final normVol = (volume / 2.0).clamp(0.05, 0.95);
      final gainY = size.height * (1.0 - normVol);
      final gainLinePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 1.0;
      canvas.drawLine(Offset(0, gainY), Offset(size.width, gainY), gainLinePaint);
    }

    // 8. Faint dB micro-labels on left edge when track has enough height
    if (size.height >= 34 && size.width >= 90) {
      final textPainter = TextPainter(
        text: TextSpan(
          text: '0dB',
          style: TextStyle(
            fontSize: 7.5,
            color: Colors.white.withValues(alpha: 0.42),
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, const Offset(4, 2));
    }
  }

  @override
  bool shouldRepaint(covariant _CapCutWaveformPainter oldDelegate) {
    return oldDelegate.isMuted != isMuted ||
        oldDelegate.volume != volume ||
        oldDelegate.samples != samples;
  }
}

class _TimeRulerPainter extends CustomPainter {
  _TimeRulerPainter({
    required this.totalDurationMs,
    required this.zoom,
    required this.labelFormatter,
  });

  final int totalDurationMs;
  final double zoom;
  final String Function(int ms) labelFormatter;

  @override
  void paint(Canvas canvas, Size size) {
    final tickPaint = Paint()
      ..color = EditorTheme.textSecondary.withValues(alpha: 0.45)
      ..strokeWidth = 1.0;

    final minorTickPaint = Paint()
      ..color = EditorTheme.textSecondary.withValues(alpha: 0.22)
      ..strokeWidth = 0.8;

    final majorTicks = (4 * zoom).round().clamp(4, 24);
    final totalSubTicks = majorTicks * 4;

    for (int i = 0; i <= totalSubTicks; i++) {
      final ratio = i / totalSubTicks;
      final x = ratio * size.width;
      final isMajor = i % 4 == 0;
      canvas.drawLine(
        Offset(x, size.height - (isMajor ? 6 : 3)),
        Offset(x, size.height),
        isMajor ? tickPaint : minorTickPaint,
      );

      if (isMajor) {
        final textPainter = TextPainter(
          text: TextSpan(
            text: labelFormatter((ratio * totalDurationMs).round()),
            style: const TextStyle(
              fontSize: 9,
              color: EditorTheme.textSecondary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final dx = (i == totalSubTicks)
            ? x - textPainter.width
            : (i == 0 ? 0.0 : x - textPainter.width / 2);
        textPainter.paint(
          canvas,
          Offset(dx.clamp(0.0, size.width - textPainter.width), 0),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TimeRulerPainter oldDelegate) =>
      oldDelegate.totalDurationMs != totalDurationMs ||
      oldDelegate.zoom != zoom;
}

class _MiniWaveformPainter extends CustomPainter {
  const _MiniWaveformPainter({required this.samples, required this.color});

  final List<double> samples;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty || size.width <= 0 || size.height <= 0) return;
    final midY = size.height / 2;
    final maxHalf = size.height * 0.43;

    // Subtle center baseline
    canvas.drawLine(
      Offset(0, midY),
      Offset(size.width, midY),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..strokeWidth = 0.7,
    );

    final steps = (size.width / 2.2).ceil().clamp(16, 480);
    final path = Path()..moveTo(0, midY);
    final bottom = <Offset>[];
    for (int i = 0; i <= steps; i++) {
      final x = (i / steps) * size.width;
      final pos = (i / steps) * (samples.length - 1);
      final lo = pos.floor();
      final hi = pos.ceil();
      final t = pos - lo;
      final amp = (samples[lo] * (1.0 - t) + samples[hi] * t).clamp(0.04, 1.0);
      final half = (amp <= 0.05 ? 0.7 : amp * maxHalf).clamp(0.7, maxHalf);
      path.lineTo(x, midY - half);
      bottom.add(Offset(x, midY + half));
    }
    for (int i = bottom.length - 1; i >= 0; i--) {
      path.lineTo(bottom[i].dx, bottom[i].dy);
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: 0.62),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = color.withValues(alpha: 0.92),
    );
  }

  @override
  bool shouldRepaint(covariant _MiniWaveformPainter oldDelegate) =>
      oldDelegate.samples != samples || oldDelegate.color != color;
}

class _TransitionPaletteBar extends StatefulWidget {
  const _TransitionPaletteBar();

  @override
  State<_TransitionPaletteBar> createState() => _TransitionPaletteBarState();
}

class _TransitionPaletteBarState extends State<_TransitionPaletteBar> {
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: Scrollbar(
        controller: _scrollCtrl,
        thumbVisibility: true,
        trackVisibility: true,
        thickness: 4,
        radius: const Radius.circular(4),
        child: SingleChildScrollView(
          controller: _scrollCtrl,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 8, right: 6),
          child: Row(
            children: [
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Text(
                  'Drag Transition:',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: EditorTheme.textSecondary,
                  ),
                ),
              ),
              ...TransitionType.values.map((tr) {
                final chip = Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: tr == TransitionType.none
                        ? EditorTheme.surfaceElevated
                        : EditorTheme.accentSoft,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: tr == TransitionType.none
                          ? EditorTheme.border
                          : EditorTheme.accent.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        tr == TransitionType.none
                            ? Icons.block_rounded
                            : Icons.compare_arrows_rounded,
                        size: 11,
                        color: tr == TransitionType.none
                            ? EditorTheme.textSecondary
                            : EditorTheme.accent,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        tr.label,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: tr == TransitionType.none
                              ? EditorTheme.textSecondary
                              : EditorTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                );
                return Draggable<TransitionType>(
                  data: tr,
                  feedback: Material(
                    color: Colors.transparent,
                    child: Opacity(opacity: 0.9, child: chip),
                  ),
                  childWhenDragging: Opacity(opacity: 0.4, child: chip),
                  child: chip,
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

/// InShot / CapCut style timeline scroller:
/// Playhead line stays FIXED in the exact horizontal center while frames/tracks
/// scroll right-to-left underneath it. Two-way synced with playback & scrubbing.
class _CenteredPlayheadScroller extends StatefulWidget {
  const _CenteredPlayheadScroller({
    required this.viewportWidth,
    required this.contentWidth,
    required this.totalDurationMs,
    required this.playheadMs,
    required this.onSeek,
    required this.child,
  });

  final double viewportWidth;
  final double contentWidth;
  final int totalDurationMs;
  final int playheadMs;
  final ValueChanged<int> onSeek;
  final Widget child;

  @override
  State<_CenteredPlayheadScroller> createState() =>
      _CenteredPlayheadScrollerState();
}

class _CenteredPlayheadScrollerState extends State<_CenteredPlayheadScroller> {
  final ScrollController _scrollCtrl = ScrollController();
  bool _isUserDragging = false;
  bool _isSyncing = false;
  DateTime _lastSeekEmit = DateTime.fromMillisecondsSinceEpoch(0);

  double get _targetOffset {
    final safeTotal = widget.totalDurationMs <= 0 ? 1 : widget.totalDurationMs;
    final ratio = (widget.playheadMs / safeTotal).clamp(0.0, 1.0);
    return (ratio * widget.contentWidth).clamp(0.0, widget.contentWidth);
  }

  void _syncToPlayhead() {
    if (_isUserDragging || !_scrollCtrl.hasClients) return;
    final target = _targetOffset.clamp(0.0, _scrollCtrl.position.maxScrollExtent);
    if ((_scrollCtrl.offset - target).abs() > 0.75) {
      _isSyncing = true;
      _scrollCtrl.jumpTo(target);
      _isSyncing = false;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncToPlayhead());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncToPlayhead();
    });
  }

  @override
  void didUpdateWidget(covariant _CenteredPlayheadScroller oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playheadMs != widget.playheadMs ||
        oldWidget.contentWidth != widget.contentWidth ||
        oldWidget.totalDurationMs != widget.totalDurationMs) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncToPlayhead();
      });
    }
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final halfView = widget.viewportWidth / 2.0;

    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollStartNotification &&
                notification.dragDetails != null) {
              _isUserDragging = true;
            } else if (notification is ScrollEndNotification) {
              if (_isUserDragging &&
                  _scrollCtrl.hasClients &&
                  widget.contentWidth > 0) {
                final ratio =
                    (_scrollCtrl.offset / widget.contentWidth).clamp(0.0, 1.0);
                widget.onSeek((ratio * widget.totalDurationMs).round());
              }
              _isUserDragging = false;
            } else if (notification is ScrollUpdateNotification &&
                !_isSyncing &&
                _scrollCtrl.hasClients &&
                widget.contentWidth > 0) {
              if (_isUserDragging || notification.dragDetails != null) {
                final now = DateTime.now();
                if (now.difference(_lastSeekEmit).inMilliseconds >= 50) {
                  _lastSeekEmit = now;
                  final ratio =
                      (_scrollCtrl.offset / widget.contentWidth).clamp(0.0, 1.0);
                  final targetMs = (ratio * widget.totalDurationMs).round();
                  widget.onSeek(targetMs);
                }
              }
            }
            return false;
          },
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: const {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
                PointerDeviceKind.stylus,
              },
            ),
            child: SingleChildScrollView(
              controller: _scrollCtrl,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: halfView),
                child: widget.child,
              ),
            ),
          ),
        ),
        // Fixed Center Playhead Line (InShot / CapCut style!)
        Positioned(
          left: halfView - 5,
          top: 0,
          bottom: 0,
          width: 10,
          child: IgnorePointer(
            child: Column(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: EditorTheme.accent, width: 1.5),
                    boxShadow: const [
                      BoxShadow(color: Colors.black54, blurRadius: 4),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(color: Colors.black87, blurRadius: 3),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
