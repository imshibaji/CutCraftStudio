import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../controllers/editor_controller.dart';
import '../theme/editor_theme.dart';
import 'cut_review_panel.dart';

/// Filmora-style Auto Silence Detector dialog powered by [CutReviewPanel].
class SilenceDetectorDialog extends StatefulWidget {
  const SilenceDetectorDialog({
    super.key,
    required this.editor,
    required this.videoController,
    required this.onSeekVideo,
  });

  final EditorController editor;
  final VideoPlayerController? videoController;
  final void Function(int ms) onSeekVideo;

  @override
  State<SilenceDetectorDialog> createState() => _SilenceDetectorDialogState();
}

class _SilenceDetectorDialogState extends State<SilenceDetectorDialog> {
  double _threshold = 0.16;
  int _minDurationMs = 500;
  int _paddingMs = 80;
  List<CutReviewSegment> _segments = [];

  @override
  void initState() {
    super.initState();
    _runScan();
  }

  void _runScan() {
    final results = widget.editor.detectSilences(
      threshold: _threshold,
      minDurationMs: _minDurationMs,
      paddingMs: _paddingMs,
    );
    setState(() {
      _segments = results
          .map(
            (s) => CutReviewSegment(
              startMs: s.startMs,
              endMs: s.endMs,
              label: 'Silence',
              reason: '≤ ${(_threshold * 100).round()}% volume',
            ),
          )
          .toList();
    });
  }

  Widget _sliderRow(
    String label,
    String valueLabel,
    double value,
    double min,
    double max,
    int divisions,
    ValueChanged<double> onChanged,
  ) {
    return SizedBox(
      height: 22,
      child: Row(
        children: [
          SizedBox(
            width: 82,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                color: EditorTheme.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2.5,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
              ),
              child: Slider(
                min: min,
                max: max,
                divisions: divisions,
                value: value.clamp(min, max),
                activeColor: EditorTheme.accent,
                onChanged: onChanged,
              ),
            ),
          ),
          SizedBox(
            width: 44,
            child: Text(
              valueLabel,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return CutReviewPanel(
      title: 'Auto Silence Detector',
      icon: Icons.voice_over_off_rounded,
      accentColor: EditorTheme.accent,
      cutBandColor: const Color(0xFFEF4444),
      approveButtonLabel: 'Approve & Cut',
      editor: widget.editor,
      videoController: widget.videoController,
      onSeekVideo: widget.onSeekVideo,
      segments: _segments,
      onSegmentsChanged: (next) => setState(() => _segments = next),
      emptyMessage:
          'No silent gaps found. Raise Threshold or tap "+ Add" to mark manually.',
      manualLabelPrefix: 'Silence',
      controlsBuilder: Column(
        children: [
          _sliderRow(
            'Threshold',
            '${(_threshold * 100).round()}%',
            _threshold,
            0.05,
            0.45,
            40,
            (v) {
              _threshold = v;
              _runScan();
            },
          ),
          _sliderRow(
            'Min Silence',
            '${(_minDurationMs / 1000).toStringAsFixed(2)}s',
            _minDurationMs.toDouble(),
            250,
            2500,
            45,
            (v) {
              _minDurationMs = v.round();
              _runScan();
            },
          ),
          _sliderRow(
            'Padding',
            '${_paddingMs}ms',
            _paddingMs.toDouble(),
            0,
            300,
            30,
            (v) {
              _paddingMs = v.round();
              _runScan();
            },
          ),
        ],
      ),
    );
  }
}
