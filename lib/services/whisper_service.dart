import 'dart:convert';

import 'package:flutter/services.dart';

import '../config/app_meta.dart';
import '../widgets/cut_review_panel.dart';
import 'whisper_service_io.dart'
    if (dart.library.html) 'whisper_service_web.dart' as platform;

class WhisperModelSpec {
  const WhisperModelSpec({
    required this.id,
    required this.label,
    required this.filename,
    required this.sizeLabel,
    required this.downloadUrl,
    required this.note,
  });

  final String id;
  final String label;
  final String filename;
  final String sizeLabel;
  final String downloadUrl;
  final String note;

  static const List<WhisperModelSpec> all = [
    WhisperModelSpec(
      id: 'tiny-q5_1',
      label: 'Whisper Tiny (q5)',
      filename: 'ggml-tiny-q5_1.bin',
      sizeLabel: '~32 MB',
      downloadUrl:
          'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-tiny-q5_1.bin',
      note: 'Fastest • best for English fillers (um, uh, like)',
    ),
    WhisperModelSpec(
      id: 'base-q5_1',
      label: 'Whisper Base (q5)',
      filename: 'ggml-base-q5_1.bin',
      sizeLabel: '~60 MB',
      downloadUrl:
          'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base-q5_1.bin',
      note: 'Balanced • English, Hindi & Bengali',
    ),
    WhisperModelSpec(
      id: 'small-q5_1',
      label: 'Whisper Small (q5)',
      filename: 'ggml-small-q5_1.bin',
      sizeLabel: '~190 MB',
      downloadUrl:
          'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small-q5_1.bin',
      note: 'Highest accuracy for Bengali & regional speech',
    ),
  ];
}

class WhisperWordToken {
  const WhisperWordToken({
    required this.word,
    required this.startMs,
    required this.endMs,
  });

  final String word;
  final int startMs;
  final int endMs;
}

class WhisperTranscribeResult {
  const WhisperTranscribeResult({
    required this.tokens,
    this.statusMessage,
    this.isNativeEngineMissing = false,
  });

  final List<WhisperWordToken> tokens;
  final String? statusMessage;
  final bool isNativeEngineMissing;
}

/// On-demand offline Whisper model manager & word-level Smart Cut matcher.
/// Keeps app installer lightweight by downloading quantized GGML models only
/// when the user enables Offline Word Cut.
class WhisperService {
  WhisperService._();

  static const MethodChannel _channel =
      MethodChannel(AppMeta.methodChannelName);

  static bool get supportsLocalModelDownload =>
      platform.supportsLocalModelDownload;

  static Future<bool> isModelDownloaded(WhisperModelSpec model) =>
      platform.isModelDownloaded(model.filename);

  static Future<String?> getModelPath(WhisperModelSpec model) =>
      platform.getModelPath(model.filename);

  static Future<String?> downloadModel(
    WhisperModelSpec model, {
    required void Function(double progress) onProgress,
  }) =>
      platform.downloadModel(
        url: model.downloadUrl,
        filename: model.filename,
        onProgress: onProgress,
      );

  /// Calls the native `whisper.cpp` bridge when compiled into the platform
  /// runner. Returns a graceful status message if not yet linked.
  static Future<WhisperTranscribeResult> transcribeAudio({
    required String sourcePath,
    required WhisperModelSpec model,
    String language = 'auto',
  }) async {
    try {
      final modelPath = await getModelPath(model);
      final raw = await _channel.invokeMethod<dynamic>('transcribeWhisper', {
        'sourcePath': sourcePath,
        'modelPath': modelPath,
        'modelId': model.id,
        'language': language,
      });
      if (raw is List) {
        final tokens = <WhisperWordToken>[];
        for (final entry in raw) {
          if (entry is Map) {
            final word = (entry['word'] ?? '').toString().trim();
            final startMs = ((entry['startMs'] as num?) ?? 0).round();
            final endMs = ((entry['endMs'] as num?) ?? startMs + 200).round();
            if (word.isNotEmpty && endMs > startMs) {
              tokens.add(
                WhisperWordToken(word: word, startMs: startMs, endMs: endMs),
              );
            }
          }
        }
        return WhisperTranscribeResult(
          tokens: tokens,
          statusMessage: 'Detected ${tokens.length} spoken word token(s).',
        );
      }
      return const WhisperTranscribeResult(
        tokens: [],
        statusMessage: 'No speech tokens returned.',
      );
    } on MissingPluginException {
      return WhisperTranscribeResult(
        tokens: const [],
        isNativeEngineMissing: true,
        statusMessage:
            'Model ready! Native whisper.cpp bridge is not linked in this build yet. '
            'Paste Whisper JSON / SRT / VTT below to cut custom words immediately.',
      );
    } on PlatformException catch (e) {
      return WhisperTranscribeResult(
        tokens: const [],
        isNativeEngineMissing: e.code == 'UNIMPLEMENTED',
        statusMessage: e.message ?? 'Whisper transcription unavailable.',
      );
    } catch (e) {
      return WhisperTranscribeResult(
        tokens: const [],
        statusMessage: 'Whisper scan failed: $e',
      );
    }
  }

  /// Parses Whisper JSON word arrays OR standard SRT/VTT cue transcripts into
  /// word-level timestamps so custom words can be cut immediately.
  static List<WhisperWordToken> parseTranscript(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return const [];

    // 1. Try Whisper JSON format: [{"word": "...", "start": 1.2, "end": 1.5}]
    if (trimmed.startsWith('[') || trimmed.startsWith('{')) {
      try {
        final decoded = jsonDecode(trimmed);
        final list = decoded is List
            ? decoded
            : (decoded is Map && decoded['words'] is List
                ? decoded['words'] as List
                : const []);
        final out = <WhisperWordToken>[];
        for (final item in list) {
          if (item is Map) {
            final word = (item['word'] ?? item['text'] ?? '').toString().trim();
            final s = (item['startMs'] as num?)?.round() ??
                (((item['start'] as num?) ?? 0) * 1000).round();
            final e = (item['endMs'] as num?)?.round() ??
                (((item['end'] as num?) ?? (s / 1000 + 0.25)) * 1000).round();
            if (word.isNotEmpty && e > s) {
              out.add(WhisperWordToken(word: word, startMs: s, endMs: e));
            }
          }
        }
        if (out.isNotEmpty) return out;
      } catch (_) {
        // Fall through to SRT/VTT parser
      }
    }

    // 2. Parse SRT / VTT cues and estimate proportional word sub-windows
    final rangeRegex = RegExp(
      r'(\d{1,2}:\d{2}(?::\d{2})?[.,]\d{1,3})\s*-->\s*(\d{1,2}:\d{2}(?::\d{2})?[.,]\d{1,3})',
    );
    final lines = trimmed.split('\n');
    final tokens = <WhisperWordToken>[];
    int i = 0;
    while (i < lines.length) {
      final m = rangeRegex.firstMatch(lines[i]);
      if (m != null) {
        final startMs = _parseTimeMs(m.group(1)!);
        final endMs = _parseTimeMs(m.group(2)!);
        i++;
        final buf = StringBuffer();
        while (i < lines.length &&
            lines[i].trim().isNotEmpty &&
            !rangeRegex.hasMatch(lines[i])) {
          buf.write('${lines[i].trim()} ');
          i++;
        }
        final cue = buf.toString().trim();
        if (startMs != null && endMs != null && endMs > startMs && cue.isNotEmpty) {
          final words = cue.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
          final dur = endMs - startMs;
          for (int w = 0; w < words.length; w++) {
            final ws = startMs + ((dur * w) / words.length).round();
            final we = startMs + ((dur * (w + 1)) / words.length).round();
            tokens.add(
              WhisperWordToken(
                word: words[w],
                startMs: ws,
                endMs: we > ws ? we : ws + 120,
              ),
            );
          }
        }
      } else {
        i++;
      }
    }
    return tokens;
  }

  static List<CutReviewSegment> matchKeywordsToCutSegments({
    required List<WhisperWordToken> tokens,
    required List<String> keywords,
    int paddingMs = 60,
    int maxDurationMs = 0,
  }) {
    final cleanedKw = keywords
        .map((k) => _normalizeWord(k))
        .where((k) => k.isNotEmpty)
        .toSet()
        .toList();
    if (cleanedKw.isEmpty || tokens.isEmpty) return const [];

    final cuts = <CutReviewSegment>[];
    for (int i = 0; i < tokens.length; i++) {
      final tok = tokens[i];
      final norm = _normalizeWord(tok.word);
      if (norm.isEmpty) continue;
      for (final kw in cleanedKw) {
        if (kw == norm || (kw.length >= 3 && norm.contains(kw))) {
          final start = (tok.startMs - paddingMs).clamp(0, maxDurationMs > 0 ? maxDurationMs : 1 << 30);
          final rawEnd = tok.endMs + paddingMs;
          final end = (maxDurationMs > 0 ? rawEnd.clamp(start + 120, maxDurationMs) : rawEnd);
          cuts.add(
            CutReviewSegment(
              startMs: start,
              endMs: end,
              label: 'Word: "${tok.word}"',
              reason: 'Matched "$kw"',
            ),
          );
          break;
        }
      }
    }
    cuts.sort((a, b) => a.startMs.compareTo(b.startMs));
    return cuts;
  }

  static String _normalizeWord(String raw) {
    return raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[.,!?;:()\[\]{}]'), '')
        .replaceAll('"', '')
        .replaceAll("'", '');
  }

  static int? _parseTimeMs(String raw) {
    final cleaned = raw.trim().replaceAll(',', '.');
    final parts = cleaned.split(':');
    if (parts.length < 2 || parts.length > 3) return null;
    try {
      int h = 0;
      int m = 0;
      double s = 0;
      if (parts.length == 3) {
        h = int.parse(parts[0]);
        m = int.parse(parts[1]);
        s = double.parse(parts[2]);
      } else {
        m = int.parse(parts[0]);
        s = double.parse(parts[1]);
      }
      return (h * 3600 + m * 60) * 1000 + (s * 1000).round();
    } catch (_) {
      return null;
    }
  }
}
