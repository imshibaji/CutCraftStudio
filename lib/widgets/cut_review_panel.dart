import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../controllers/editor_controller.dart';
import '../theme/editor_theme.dart';

class CutReviewSegment {
  const CutReviewSegment({
    required this.startMs,
    required this.endMs,
    required this.label,
    required this.reason,
  });

  final int startMs;
  final int endMs;
  final String label;
  final String reason;

  int get durationMs => (endMs - startMs).clamp(0, 1 << 30);

  CutReviewSegment copyWith({int? startMs, int? endMs}) => CutReviewSegment(
        startMs: startMs ?? this.startMs,
        endMs: endMs ?? this.endMs,
        label: label,
        reason: reason,
      );
}

/// Shared bottom-docked preview & manual review panel used by both
/// [SilenceDetectorDialog] and [SmartCutDialog].
///
/// Features:
/// - Main HD video + audio remains visible right above this panel (zero Web
///   duplicate HtmlElementView conflict).
/// - "Preview (Without Cuts)" plays real video+audio while automatically
///   skipping every checked segment.
/// - Tapping the play icon on any list item auditions ONLY that cut segment
///   (`[startMs, endMs]`) and auto-pauses at `endMs`.
/// - Exact Filmora-style mirrored filled waveform with dB guides, peak coloring,
///   highlighted cut bands, tap-to-seek, and live playhead.
/// - Inline Start/End ±0.1s nudge buttons, Cancel/Checkbox, + Add, and × remove.
class CutReviewPanel extends StatefulWidget {
  const CutReviewPanel({
    super.key,
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.cutBandColor,
    required this.approveButtonLabel,
    required this.editor,
    required this.videoController,
    required this.onSeekVideo,
    required this.controlsBuilder,
    required this.segments,
    required this.onSegmentsChanged,
    required this.emptyMessage,
    required this.manualLabelPrefix,
    this.extraHeaderBadge,
  });

  final String title;
  final IconData icon;
  final Color accentColor;
  final Color cutBandColor;
  final String approveButtonLabel;
  final EditorController editor;
  final VideoPlayerController? videoController;
  final void Function(int ms) onSeekVideo;
  final Widget controlsBuilder;
  final List<CutReviewSegment> segments;
  final ValueChanged<List<CutReviewSegment>> onSegmentsChanged;
  final String emptyMessage;
  final String manualLabelPrefix;
  final Widget? extraHeaderBadge;

  @override
  State<CutReviewPanel> createState() => _CutReviewPanelState();
}

class _CutReviewPanelState extends State<CutReviewPanel> {
  Set<int> _selectedIndices = {};
  bool _isPreviewPlaying = false;
  bool _isAuditioningCut = false;
  int? _auditionEndMs;
  int? _auditionIndex;
  int _previewPosMs = 0;
  bool _justSkipped = false;
  Timer? _previewTimer;
  int? _lastSkippedEndMs;

  @override
  void initState() {
    super.initState();
    _previewPosMs = widget.editor.playheadMs;
    _selectAll();
  }

  @override
  void didUpdateWidget(covariant CutReviewPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.segments.length != widget.segments.length &&
        _selectedIndices.any((i) => i >= widget.segments.length)) {
      _selectAll();
    } else if (oldWidget.segments != widget.segments &&
        oldWidget.segments.isEmpty &&
        widget.segments.isNotEmpty) {
      _selectAll();
    }
  }

  void _selectAll() {
    _selectedIndices = {for (int i = 0; i < widget.segments.length; i++) i};
  }

  @override
  void dispose() {
    _stopPlayback();
    super.dispose();
  }

  List<CutReviewSegment> _sortedApproved() {
    final out = <CutReviewSegment>[];
    final sorted = _selectedIndices.toList()..sort();
    for (final idx in sorted) {
      if (idx >= 0 && idx < widget.segments.length) {
        out.add(widget.segments[idx]);
      }
    }
    out.sort((a, b) => a.startMs.compareTo(b.startMs));
    return out;
  }

  int _findCutEndAt(int posMs, List<CutReviewSegment> approved) {
    for (final seg in approved) {
      if (posMs >= seg.startMs && posMs < seg.endMs - 20) {
        return seg.endMs;
      }
    }
    return -1;
  }

  void _startWithoutCutsPreview({int? startFromMs}) {
    final vc = widget.videoController;
    final totalMs = widget.editor.currentProject?.totalDurationMs ?? 0;
    if (vc == null || !vc.value.isInitialized || totalMs <= 0) return;

    _stopPlayback();
    final approved = _sortedApproved();
    int targetMs = startFromMs ?? _previewPosMs;
    if (targetMs >= totalMs - 100) targetMs = 0;

    final skipEnd = _findCutEndAt(targetMs, approved);
    if (skipEnd >= 0) {
      targetMs = skipEnd.clamp(0, totalMs);
    }

    _lastSkippedEndMs = null;
    widget.onSeekVideo(targetMs);
    vc.play();

    setState(() {
      _isPreviewPlaying = true;
      _isAuditioningCut = false;
      _auditionIndex = null;
      _auditionEndMs = null;
      _previewPosMs = targetMs;
    });

    _previewTimer = Timer.periodic(const Duration(milliseconds: 55), (_) {
      if (!mounted) return;
      final c = widget.videoController;
      if (c == null || !c.value.isInitialized) {
        _stopPlayback();
        return;
      }
      final posMs = widget.editor.mapSourceToTimeline(
        widget.editor.selectedClipIndex,
        c.value.position.inMilliseconds,
      );
      final durMs = widget.editor.currentProject?.totalDurationMs ?? 0;
      if (posMs >= durMs - 80 || (!c.value.isPlaying && posMs >= durMs - 250)) {
        _stopPlayback();
        if (mounted) setState(() => _previewPosMs = durMs);
        return;
      }

      final active = _sortedApproved();
      final jumpEnd = _findCutEndAt(posMs, active);
      if (jumpEnd >= 0 && _lastSkippedEndMs != jumpEnd) {
        _lastSkippedEndMs = jumpEnd;
        final nextPos = (jumpEnd + 10).clamp(0, durMs);
        widget.onSeekVideo(nextPos);
        setState(() {
          _previewPosMs = nextPos;
          _justSkipped = true;
        });
        Future.delayed(const Duration(milliseconds: 420), () {
          if (mounted) setState(() => _justSkipped = false);
        });
      } else {
        if (jumpEnd < 0) _lastSkippedEndMs = null;
        if ((posMs - _previewPosMs).abs() >= 30) {
          setState(() => _previewPosMs = posMs);
        }
      }
    });
  }

  /// Plays ONLY the selected cut segment so the user can hear what will be removed.
  void _auditionCutSegment(int idx) {
    final vc = widget.videoController;
    if (idx < 0 || idx >= widget.segments.length) return;
    final seg = widget.segments[idx];

    if (_isAuditioningCut && _auditionIndex == idx) {
      _stopPlayback();
      return;
    }

    if (vc == null || !vc.value.isInitialized) {
      setState(() => _previewPosMs = seg.startMs);
      widget.onSeekVideo(seg.startMs);
      return;
    }

    _stopPlayback();
    widget.onSeekVideo(seg.startMs);
    vc.play();

    setState(() {
      _isAuditioningCut = true;
      _isPreviewPlaying = false;
      _auditionIndex = idx;
      _auditionEndMs = seg.endMs;
      _previewPosMs = seg.startMs;
    });

    _previewTimer = Timer.periodic(const Duration(milliseconds: 45), (_) {
      if (!mounted) return;
      final c = widget.videoController;
      if (c == null || !c.value.isInitialized) {
        _stopPlayback();
        return;
      }
      final posMs = widget.editor.mapSourceToTimeline(
        widget.editor.selectedClipIndex,
        c.value.position.inMilliseconds,
      );
      final endLimit = _auditionEndMs ?? seg.endMs;
      if (posMs >= endLimit || !c.value.isPlaying) {
        _stopPlayback();
        if (mounted) setState(() => _previewPosMs = endLimit);
      } else if ((posMs - _previewPosMs).abs() >= 25) {
        setState(() => _previewPosMs = posMs);
      }
    });
  }

  void _stopPlayback() {
    _previewTimer?.cancel();
    _previewTimer = null;
    final vc = widget.videoController;
    if (vc != null && vc.value.isInitialized && vc.value.isPlaying) {
      vc.pause();
    }
    if (mounted && (_isPreviewPlaying || _isAuditioningCut)) {
      setState(() {
        _isPreviewPlaying = false;
        _isAuditioningCut = false;
        _auditionIndex = null;
        _auditionEndMs = null;
        _justSkipped = false;
      });
    } else {
      _isPreviewPlaying = false;
      _isAuditioningCut = false;
      _auditionIndex = null;
      _auditionEndMs = null;
      _justSkipped = false;
    }
  }

  void _nudgeSegment(int idx, {int startDeltaMs = 0, int endDeltaMs = 0}) {
    final totalMs = widget.editor.currentProject?.totalDurationMs ?? 0;
    if (idx < 0 || idx >= widget.segments.length || totalMs <= 0) return;
    final nextList = List<CutReviewSegment>.from(widget.segments);
    final seg = nextList[idx];
    final nextStart = (seg.startMs + startDeltaMs).clamp(0, totalMs - 100);
    final nextEnd = (seg.endMs + endDeltaMs).clamp(nextStart + 100, totalMs);
    nextList[idx] = seg.copyWith(startMs: nextStart, endMs: nextEnd);
    widget.onSegmentsChanged(nextList);
  }

  void _addManualSegment() {
    final totalMs = widget.editor.currentProject?.totalDurationMs ?? 0;
    if (totalMs < 200) return;
    final start = _previewPosMs.clamp(0, totalMs - 200);
    final end = (start + 600).clamp(start + 150, totalMs);
    final nextList = List<CutReviewSegment>.from(widget.segments)
      ..add(
        CutReviewSegment(
          startMs: start,
          endMs: end,
          label: '${widget.manualLabelPrefix} (Manual)',
          reason: 'Manually added',
        ),
      );
    setState(() => _selectedIndices.add(nextList.length - 1));
    widget.onSegmentsChanged(nextList);
  }

  void _removeEntry(int idx) {
    if (idx < 0 || idx >= widget.segments.length) return;
    final nextList = List<CutReviewSegment>.from(widget.segments)..removeAt(idx);
    final rebuilt = <int>{};
    for (final s in _selectedIndices) {
      if (s < idx) rebuilt.add(s);
      if (s > idx) rebuilt.add(s - 1);
    }
    setState(() => _selectedIndices = rebuilt);
    widget.onSegmentsChanged(nextList);
  }

  int get _selectedTotalMs {
    int sum = 0;
    for (final idx in _selectedIndices) {
      if (idx >= 0 && idx < widget.segments.length) {
        sum += widget.segments[idx].durationMs;
      }
    }
    return sum;
  }

  String _fmtMs(int ms) {
    final safe = ms < 0 ? 0 : ms;
    final totalSec = safe ~/ 1000;
    final mins = (totalSec ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    final tenths = ((safe % 1000) ~/ 100).toString();
    return '$mins:$secs.$tenths';
  }

  void _approveAndCut() {
    _stopPlayback();
    final approved = _sortedApproved();
    if (approved.isEmpty) return;
    final savedSec = (_selectedTotalMs / 1000.0).toStringAsFixed(1);
    final raw = approved
        .map((s) => SilenceSegment(startMs: s.startMs, endMs: s.endMs))
        .toList();
    final removed = widget.editor.removeSilenceSegments(raw);
    Navigator.of(context).pop(
      removed > 0
          ? 'Removed $removed segment(s) — saved ${savedSec}s (Undo available)'
          : 'No segments could be removed (check T1 lock)',
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalMs = widget.editor.currentProject?.totalDurationMs ?? 0;
    final waveform = widget.editor.audioWaveform;
    final isLocked = widget.editor.isTrackLocked(1);
    final selectedMs = _selectedTotalMs;
    final newDurationMs = (totalMs - selectedMs).clamp(0, totalMs);
    final allSelected = widget.segments.isNotEmpty &&
        _selectedIndices.length == widget.segments.length;
    final canPlayVideo = widget.videoController != null &&
        widget.videoController!.value.isInitialized;
    final screenH = MediaQuery.of(context).size.height;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: Colors.transparent,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: 640,
            maxHeight: (screenH * 0.64).clamp(380.0, 560.0),
          ),
          margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: EditorTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: EditorTheme.border),
            boxShadow: const [
              BoxShadow(
                color: Colors.black54,
                blurRadius: 24,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Icon(widget.icon, color: widget.accentColor, size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: EditorTheme.textPrimary,
                      ),
                    ),
                  ),
                  if (widget.extraHeaderBadge != null) widget.extraHeaderBadge!,
                  if (_justSkipped)
                    Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: widget.cutBandColor.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'SKIPPED CUT',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Close',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      _stopPlayback();
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(
                      Icons.close_rounded,
                      color: EditorTheme.textSecondary,
                      size: 19,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),

              // Unified Video Preview Bar (Without Cuts)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: EditorTheme.bgDark,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _isPreviewPlaying
                        ? const Color(0xFF2DD4BF).withValues(alpha: 0.65)
                        : EditorTheme.border,
                  ),
                ),
                child: Row(
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isPreviewPlaying
                            ? const Color(0xFF0F766E)
                            : const Color(0xFF14B8A6),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: canPlayVideo
                          ? () {
                              if (_isPreviewPlaying) {
                                _stopPlayback();
                              } else {
                                _startWithoutCutsPreview();
                              }
                            }
                          : null,
                      icon: Icon(
                        _isPreviewPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 17,
                      ),
                      label: Text(
                        _isPreviewPlaying
                            ? 'Pause Preview'
                            : 'Preview (Without Cuts)',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Restart from 00:00',
                      visualDensity: VisualDensity.compact,
                      onPressed: canPlayVideo
                          ? () => _startWithoutCutsPreview(startFromMs: 0)
                          : null,
                      icon: const Icon(Icons.replay_rounded, size: 17),
                    ),
                    const Spacer(),
                    Text(
                      '${_fmtMs(_previewPosMs)} / ${_fmtMs(totalMs)}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: EditorTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              // Filmora-Style Mirrored Filled Waveform with Cut Bands + Tap-to-Seek
              LayoutBuilder(
                builder: (_, box) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) {
                    if (totalMs <= 0 || box.maxWidth <= 0) return;
                    final ratio =
                        (d.localPosition.dx / box.maxWidth).clamp(0.0, 1.0);
                    final targetMs = (ratio * totalMs).round();
                    setState(() => _previewPosMs = targetMs);
                    widget.onSeekVideo(targetMs);
                  },
                  child: Container(
                    height: 54,
                    decoration: BoxDecoration(
                      color: const Color(0xFF06201E),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: EditorTheme.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: waveform.isEmpty
                        ? const Center(
                            child: Text(
                              'Audio waveform unavailable',
                              style: TextStyle(
                                fontSize: 11,
                                color: EditorTheme.textSecondary,
                              ),
                            ),
                          )
                        : CustomPaint(
                            size: Size.infinite,
                            painter: _FilmoraReviewWaveformPainter(
                              waveform: waveform,
                              totalDurationMs: totalMs,
                              segments: widget.segments,
                              selectedIndices: _selectedIndices,
                              cutBandColor: widget.cutBandColor,
                              playheadMs: _previewPosMs,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 6),

              // Tool-specific detector controls (sliders / chips)
              widget.controlsBuilder,
              const SizedBox(height: 5),

              if (isLocked)
                Container(
                  margin: const EdgeInsets.only(bottom: 5),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Text(
                    'Track T1 is locked. Unlock T1 to apply cuts.',
                    style: TextStyle(fontSize: 11, color: Color(0xFFF59E0B)),
                  ),
                ),

              // Summary + Add Manual + All/Clear
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: EditorTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: EditorTheme.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.segments.isEmpty
                            ? '0 cut parts'
                            : '${_selectedIndices.length}/${widget.segments.length} cut • Save ${(selectedMs / 1000).toStringAsFixed(1)}s (${_fmtMs(totalMs)}→${_fmtMs(newDurationMs)})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: _addManualSegment,
                      icon: const Icon(Icons.add_circle_outline, size: 14),
                      label: const Text('Add', style: TextStyle(fontSize: 11)),
                    ),
                    if (widget.segments.isNotEmpty)
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          setState(() {
                            if (allSelected) {
                              _selectedIndices.clear();
                            } else {
                              _selectAll();
                            }
                          });
                        },
                        child: Text(
                          allSelected ? 'Clear' : 'All',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 5),

              // Editable Cut List (with Listen Cut + Start/End ±0.1s + Cancel/Remove)
              Expanded(
                child: widget.segments.isEmpty
                    ? Center(
                        child: Text(
                          widget.emptyMessage,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: EditorTheme.textSecondary,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: widget.segments.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 5),
                        itemBuilder: (_, idx) {
                          final seg = widget.segments[idx];
                          final checked = _selectedIndices.contains(idx);
                          final listeningThis =
                              _isAuditioningCut && _auditionIndex == idx;
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 4),
                            decoration: BoxDecoration(
                              color: checked
                                  ? widget.cutBandColor.withValues(alpha: 0.13)
                                  : EditorTheme.bgDark,
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: listeningThis
                                    ? const Color(0xFF2DD4BF)
                                    : (checked
                                        ? widget.cutBandColor
                                            .withValues(alpha: 0.4)
                                        : EditorTheme.border),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    SizedBox(
                                      width: 28,
                                      height: 28,
                                      child: Checkbox(
                                        value: checked,
                                        visualDensity: VisualDensity.compact,
                                        activeColor: widget.cutBandColor,
                                        onChanged: (v) {
                                          setState(() {
                                            if (v == true) {
                                              _selectedIndices.add(idx);
                                            } else {
                                              _selectedIndices.remove(idx);
                                            }
                                          });
                                        },
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        '#${idx + 1} ${seg.label}  •  ${_fmtMs(seg.startMs)} → ${_fmtMs(seg.endMs)} (${(seg.durationMs / 1000).toStringAsFixed(2)}s)',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    // Audition ONLY this cut segment so user can hear what is removed!
                                    TextButton.icon(
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      onPressed: () => _auditionCutSegment(idx),
                                      icon: Icon(
                                        listeningThis
                                            ? Icons.stop_rounded
                                            : Icons.hearing_rounded,
                                        size: 14,
                                        color: const Color(0xFF2DD4BF),
                                      ),
                                      label: Text(
                                        listeningThis ? 'Stop' : 'Hear',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          color: Color(0xFF2DD4BF),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Cancel / remove entry',
                                      visualDensity: VisualDensity.compact,
                                      constraints: const BoxConstraints(),
                                      padding: const EdgeInsets.all(3),
                                      onPressed: () => _removeEntry(idx),
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: EditorTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsets.only(left: 28, top: 2),
                                  child: Wrap(
                                    spacing: 10,
                                    runSpacing: 2,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      _CutNudgeGroup(
                                        label: 'Start',
                                        onMinus: () => _nudgeSegment(idx,
                                            startDeltaMs: -100),
                                        onPlus: () => _nudgeSegment(idx,
                                            startDeltaMs: 100),
                                      ),
                                      _CutNudgeGroup(
                                        label: 'End',
                                        onMinus: () =>
                                            _nudgeSegment(idx, endDeltaMs: -100),
                                        onPlus: () =>
                                            _nudgeSegment(idx, endDeltaMs: 100),
                                      ),
                                      Text(
                                        seg.reason,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: EditorTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 8),

              // Footer
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      _stopPlayback();
                      Navigator.of(context).pop();
                    },
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: EditorTheme.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                    ),
                    onPressed: (_selectedIndices.isEmpty || isLocked)
                        ? null
                        : _approveAndCut,
                    icon: const Icon(Icons.content_cut_rounded, size: 16),
                    label: Text(
                      _selectedIndices.isEmpty
                          ? widget.approveButtonLabel
                          : '${widget.approveButtonLabel} (${_selectedIndices.length})',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CutNudgeGroup extends StatelessWidget {
  const _CutNudgeGroup({
    required this.label,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label:',
          style: const TextStyle(
            fontSize: 10.5,
            color: EditorTheme.textSecondary,
          ),
        ),
        const SizedBox(width: 3),
        InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: onMinus,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: EditorTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text('-0.1s', style: TextStyle(fontSize: 10)),
          ),
        ),
        const SizedBox(width: 3),
        InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: onPlus,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: EditorTheme.surfaceElevated,
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text('+0.1s', style: TextStyle(fontSize: 10)),
          ),
        ),
      ],
    );
  }
}

/// Exact Filmora-style mirrored filled waveform matching `timeline_strip.dart`,
/// with cut band highlights and a live white playhead cursor.
class _FilmoraReviewWaveformPainter extends CustomPainter {
  const _FilmoraReviewWaveformPainter({
    required this.waveform,
    required this.totalDurationMs,
    required this.segments,
    required this.selectedIndices,
    required this.cutBandColor,
    required this.playheadMs,
  });

  final List<double> waveform;
  final int totalDurationMs;
  final List<CutReviewSegment> segments;
  final Set<int> selectedIndices;
  final Color cutBandColor;
  final int playheadMs;

  double _sampleAt(double pos) {
    final maxIdx = waveform.length - 1;
    if (maxIdx <= 0) return waveform.first.clamp(0.0, 1.0);
    final c = pos.clamp(0.0, maxIdx.toDouble());
    final lo = c.floor();
    final hi = c.ceil();
    if (lo == hi) return waveform[lo].clamp(0.0, 1.0);
    final t = c - lo;
    return (waveform[lo] * (1.0 - t) + waveform[hi] * t).clamp(0.0, 1.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final midY = size.height / 2;
    final maxHalfH = size.height * 0.44;

    // 1. Cut highlight bands behind waveform
    if (totalDurationMs > 0) {
      for (int i = 0; i < segments.length; i++) {
        final seg = segments[i];
        final left = (seg.startMs / totalDurationMs).clamp(0.0, 1.0) * size.width;
        final right = (seg.endMs / totalDurationMs).clamp(0.0, 1.0) * size.width;
        final selected = selectedIndices.contains(i);
        canvas.drawRect(
          Rect.fromLTRB(left, 0, right.clamp(left + 2, size.width), size.height),
          Paint()
            ..color = selected
                ? cutBandColor.withValues(alpha: 0.34)
                : Colors.white.withValues(alpha: 0.08),
        );
      }
    }

    // 2. Subtle horizontal dB guides
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 0.7;
    for (final ratio in [0.35, 0.70]) {
      final dy = maxHalfH * ratio;
      canvas.drawLine(Offset(0, midY - dy), Offset(size.width, midY - dy), gridPaint);
      canvas.drawLine(Offset(0, midY + dy), Offset(size.width, midY + dy), gridPaint);
    }
    canvas.drawLine(
      Offset(0, midY),
      Offset(size.width, midY),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..strokeWidth = 0.8,
    );

    // 3. Dense Filmora mirrored filled silhouette
    if (waveform.isNotEmpty) {
      final steps = (size.width / 2.0).ceil().clamp(24, 600);
      final outerPath = Path()..moveTo(0, midY);
      final innerPath = Path()..moveTo(0, midY);
      final bottom = <Offset>[];
      final innerBottom = <Offset>[];

      for (int i = 0; i <= steps; i++) {
        final x = (i / steps) * size.width;
        final amp = _sampleAt((i / steps) * (waveform.length - 1));
        final halfH = (amp <= 0.04 ? 0.8 : amp * maxHalfH).clamp(0.8, maxHalfH);
        final coreH = (halfH * 0.54).clamp(0.5, maxHalfH * 0.62);
        outerPath.lineTo(x, midY - halfH);
        innerPath.lineTo(x, midY - coreH);
        bottom.add(Offset(x, midY + halfH));
        innerBottom.add(Offset(x, midY + coreH));
      }
      for (int i = bottom.length - 1; i >= 0; i--) {
        outerPath.lineTo(bottom[i].dx, bottom[i].dy);
      }
      outerPath.close();
      for (int i = innerBottom.length - 1; i >= 0; i--) {
        innerPath.lineTo(innerBottom[i].dx, innerBottom[i].dy);
      }
      innerPath.close();

      final rect = Rect.fromLTWH(0, 0, size.width, size.height);
      canvas.drawPath(
        outerPath,
        Paint()
          ..style = PaintingStyle.fill
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF5EEAD4), Color(0xFF0D9488), Color(0xFF5EEAD4)],
          ).createShader(rect),
      );
      canvas.drawPath(
        innerPath,
        Paint()
          ..style = PaintingStyle.fill
          ..color = const Color(0xFFCCFBF1).withValues(alpha: 0.72),
      );
      canvas.drawPath(
        outerPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = const Color(0xFF2DD4BF).withValues(alpha: 0.95),
      );
    }

    // 4. Live playhead cursor
    if (totalDurationMs > 0) {
      final px = (playheadMs / totalDurationMs).clamp(0.0, 1.0) * size.width;
      canvas.drawLine(
        Offset(px, 0),
        Offset(px, size.height),
        Paint()
          ..color = Colors.white
          ..strokeWidth = 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FilmoraReviewWaveformPainter oldDelegate) => true;
}
