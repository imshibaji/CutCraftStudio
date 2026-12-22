import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../controllers/editor_controller.dart';
import '../services/whisper_service.dart';
import '../theme/editor_theme.dart';
import 'cut_review_panel.dart';

enum _SmartCutMode { sound, whisper }

/// Smart Cut dialog powered by the shared [CutReviewPanel].
/// Modes:
/// 1) Sound / Noise (100% offline waveform spike/clap/hum detection)
/// 2) Whisper Words (on-demand offline GGML model download + custom word
///    quick-removal via native whisper.cpp bridge or pasted JSON/SRT/VTT)
class SmartCutDialog extends StatefulWidget {
  const SmartCutDialog({
    super.key,
    required this.editor,
    required this.videoController,
    required this.onSeekVideo,
  });

  final EditorController editor;
  final VideoPlayerController? videoController;
  final void Function(int ms) onSeekVideo;

  @override
  State<SmartCutDialog> createState() => _SmartCutDialogState();
}

class _SmartCutDialogState extends State<SmartCutDialog> {
  _SmartCutMode _mode = _SmartCutMode.sound;

  // Sound / Noise detector settings
  bool _detectLoudSpikes = true;
  bool _detectSharpTransients = true;
  bool _detectSoftHum = false;
  double _spikeThreshold = 0.72;

  // Whisper offline custom-word settings
  WhisperModelSpec _selectedModel = WhisperModelSpec.all[1]; // base-q5_1
  bool _isModelReady = false;
  bool _isDownloading = false;
  bool _isTranscribing = false;
  double _downloadProgress = 0.0;
  String? _whisperStatus;
  List<WhisperWordToken> _whisperTokens = const [];
  final TextEditingController _keywordsCtrl =
      TextEditingController(text: 'um, uh, ah, মানে, আসলে, হুম');
  final TextEditingController _transcriptCtrl = TextEditingController();
  static const List<String> _quickWords = [
    'um',
    'uh',
    'ah',
    'like',
    'actually',
    'মানে',
    'আসলে',
    'হুম',
  ];

  List<CutReviewSegment> _segments = [];

  @override
  void initState() {
    super.initState();
    _runSoundScan();
    _checkModelReady();
  }

  @override
  void dispose() {
    _keywordsCtrl.dispose();
    _transcriptCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkModelReady() async {
    final ready = await WhisperService.isModelDownloaded(_selectedModel);
    if (!mounted) return;
    setState(() => _isModelReady = ready);
  }

  void _runSoundScan() {
    final matches = widget.editor.detectSoundPatterns(
      detectLoudSpikes: _detectLoudSpikes,
      detectSharpTransients: _detectSharpTransients,
      detectSoftHum: _detectSoftHum,
      spikeThreshold: _spikeThreshold,
      paddingMs: 80,
    );
    setState(() {
      _segments = matches
          .map(
            (m) => CutReviewSegment(
              startMs: m.startMs,
              endMs: m.endMs,
              label: m.label,
              reason: m.reason,
            ),
          )
          .toList();
    });
  }

  List<String> _parsedKeywords() => _keywordsCtrl.text
      .split(RegExp(r'[,\n;]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  void _runWordMatch() {
    final totalMs = widget.editor.currentProject?.totalDurationMs ?? 0;
    final tokens = _whisperTokens.isNotEmpty
        ? _whisperTokens
        : WhisperService.parseTranscript(_transcriptCtrl.text);
    final cuts = WhisperService.matchKeywordsToCutSegments(
      tokens: tokens,
      keywords: _parsedKeywords(),
      paddingMs: 60,
      maxDurationMs: totalMs,
    );
    setState(() => _segments = cuts);
  }

  Future<void> _downloadSelectedModel() async {
    if (_isDownloading) return;
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
      _whisperStatus = 'Downloading ${_selectedModel.label} (${_selectedModel.sizeLabel})...';
    });
    final err = await WhisperService.downloadModel(
      _selectedModel,
      onProgress: (p) {
        if (mounted) setState(() => _downloadProgress = p);
      },
    );
    if (!mounted) return;
    setState(() {
      _isDownloading = false;
      _isModelReady = err == null;
      _whisperStatus = err ?? '${_selectedModel.label} downloaded & cached offline!';
    });
  }

  Future<void> _runWhisperScan() async {
    if (_isTranscribing) return;
    final clips = widget.editor.currentProject?.clips ?? const [];
    if (clips.isEmpty) return;

    setState(() {
      _isTranscribing = true;
      _whisperStatus = 'Scanning audio with ${_selectedModel.label}...';
    });

    final result = await WhisperService.transcribeAudio(
      sourcePath: clips.first.sourcePath,
      model: _selectedModel,
    );
    if (!mounted) return;
    setState(() {
      _isTranscribing = false;
      _whisperTokens = result.tokens;
      _whisperStatus = result.statusMessage;
    });
    _runWordMatch();
  }

  void _toggleQuickWord(String word) {
    final current = _parsedKeywords().map((w) => w.toLowerCase()).toList();
    if (current.contains(word.toLowerCase())) {
      current.remove(word.toLowerCase());
    } else {
      current.add(word);
    }
    _keywordsCtrl.text = current.join(', ');
    _runWordMatch();
  }

  @override
  Widget build(BuildContext context) {
    final activeKw = _parsedKeywords().map((e) => e.toLowerCase()).toSet();

    return CutReviewPanel(
      title: _mode == _SmartCutMode.sound
          ? 'Smart Cut — Sound / Noise'
          : 'Smart Cut — Offline Whisper Words',
      icon: _mode == _SmartCutMode.sound
          ? Icons.auto_fix_high_rounded
          : Icons.record_voice_over_rounded,
      accentColor: const Color(0xFFA78BFA),
      cutBandColor: const Color(0xFFF59E0B),
      approveButtonLabel: 'Approve & Remove',
      editor: widget.editor,
      videoController: widget.videoController,
      onSeekVideo: widget.onSeekVideo,
      segments: _segments,
      onSegmentsChanged: (next) => setState(() => _segments = next),
      emptyMessage: _mode == _SmartCutMode.sound
          ? 'No sound spikes found. Lower Spike Threshold or enable more detectors.'
          : 'Add custom words, run Whisper (or paste JSON/SRT/VTT), and matching words appear here.',
      manualLabelPrefix: _mode == _SmartCutMode.sound ? 'Noise Cut' : 'Word Cut',
      controlsBuilder: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Compact mode switch
          Row(
            children: [
              ChoiceChip(
                label: const Text('Sound / Noise', style: TextStyle(fontSize: 10.5)),
                selected: _mode == _SmartCutMode.sound,
                visualDensity: VisualDensity.compact,
                onSelected: (_) {
                  setState(() => _mode = _SmartCutMode.sound);
                  _runSoundScan();
                },
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Whisper Words', style: TextStyle(fontSize: 10.5)),
                selected: _mode == _SmartCutMode.whisper,
                visualDensity: VisualDensity.compact,
                onSelected: (_) {
                  setState(() => _mode = _SmartCutMode.whisper);
                  _runWordMatch();
                },
              ),
            ],
          ),
          const SizedBox(height: 4),

          if (_mode == _SmartCutMode.sound) ...[
            Wrap(
              spacing: 6,
              runSpacing: 2,
              children: [
                FilterChip(
                  label: const Text('Loud Spike / Cough',
                      style: TextStyle(fontSize: 10.5)),
                  selected: _detectLoudSpikes,
                  visualDensity: VisualDensity.compact,
                  onSelected: (v) {
                    _detectLoudSpikes = v;
                    _runSoundScan();
                  },
                ),
                FilterChip(
                  label: const Text('Clap / Click / Bump',
                      style: TextStyle(fontSize: 10.5)),
                  selected: _detectSharpTransients,
                  visualDensity: VisualDensity.compact,
                  onSelected: (v) {
                    _detectSharpTransients = v;
                    _runSoundScan();
                  },
                ),
                FilterChip(
                  label: const Text('Soft Hum / Mumble',
                      style: TextStyle(fontSize: 10.5)),
                  selected: _detectSoftHum,
                  visualDensity: VisualDensity.compact,
                  onSelected: (v) {
                    _detectSoftHum = v;
                    _runSoundScan();
                  },
                ),
              ],
            ),
            SizedBox(
              height: 22,
              child: Row(
                children: [
                  const SizedBox(
                    width: 96,
                    child: Text(
                      'Spike Threshold',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: EditorTheme.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 2.5,
                        thumbShape:
                            const RoundSliderThumbShape(enabledThumbRadius: 5.5),
                        overlayShape:
                            const RoundSliderOverlayShape(overlayRadius: 10),
                      ),
                      child: Slider(
                        min: 0.40,
                        max: 0.95,
                        divisions: 55,
                        value: _spikeThreshold,
                        activeColor: const Color(0xFFA78BFA),
                        onChanged: (v) {
                          _spikeThreshold = v;
                          _runSoundScan();
                        },
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${(_spikeThreshold * 100).round()}%',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            // Whisper model picker + download / scan controls
            Row(
              children: [
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: Container(
                      height: 30,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: EditorTheme.bgDark,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: EditorTheme.border),
                      ),
                      child: DropdownButton<WhisperModelSpec>(
                        value: _selectedModel,
                        isExpanded: true,
                        dropdownColor: EditorTheme.surface,
                        style: const TextStyle(
                          fontSize: 11,
                          color: EditorTheme.textPrimary,
                        ),
                        items: WhisperModelSpec.all
                            .map(
                              (m) => DropdownMenuItem(
                                value: m,
                                child: Text('${m.label} (${m.sizeLabel})'),
                              ),
                            )
                            .toList(),
                        onChanged: (_isDownloading || _isTranscribing)
                            ? null
                            : (m) {
                                if (m == null) return;
                                setState(() => _selectedModel = m);
                                _checkModelReady();
                              },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (!_isModelReady && WhisperService.supportsLocalModelDownload)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: _isDownloading ? null : _downloadSelectedModel,
                    icon: const Icon(Icons.download_rounded, size: 14),
                    label: Text(
                      _isDownloading
                          ? '${(_downloadProgress * 100).round()}%'
                          : 'Download',
                      style: const TextStyle(fontSize: 10.5),
                    ),
                  )
                else
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: _isTranscribing ? null : _runWhisperScan,
                    icon: const Icon(Icons.mic_rounded, size: 14),
                    label: Text(
                      _isTranscribing ? 'Scanning...' : 'Scan Audio',
                      style: const TextStyle(fontSize: 10.5),
                    ),
                  ),
              ],
            ),
            if (_isDownloading)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: LinearProgressIndicator(
                  value: _downloadProgress > 0 ? _downloadProgress : null,
                  minHeight: 3,
                ),
              ),
            if (_whisperStatus != null)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  _whisperStatus!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFFFBBF24),
                  ),
                ),
              ),
            const SizedBox(height: 4),
            TextField(
              controller: _keywordsCtrl,
              style: const TextStyle(fontSize: 11.5),
              decoration: InputDecoration(
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                hintText: 'Custom words to cut (comma separated)',
                hintStyle: const TextStyle(fontSize: 10.5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: (_) => _runWordMatch(),
            ),
            const SizedBox(height: 3),
            Wrap(
              spacing: 4,
              runSpacing: 2,
              children: _quickWords.map((w) {
                return ChoiceChip(
                  label: Text(w, style: const TextStyle(fontSize: 9.5)),
                  selected: activeKw.contains(w.toLowerCase()),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  onSelected: (_) => _toggleQuickWord(w),
                );
              }).toList(),
            ),
            const SizedBox(height: 4),
            TextField(
              controller: _transcriptCtrl,
              maxLines: 2,
              style: const TextStyle(fontSize: 10.5),
              decoration: InputDecoration(
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                hintText: 'Optional: paste Whisper JSON / SRT / VTT timestamps',
                hintStyle: const TextStyle(fontSize: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: (_) => _runWordMatch(),
            ),
          ],
        ],
      ),
    );
  }
}
