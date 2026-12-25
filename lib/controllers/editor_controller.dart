import '../services/web_compositor_service.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/device_capabilities.dart';
import '../models/export_preset.dart';
import '../models/timeline_models.dart';
import '../services/project_storage_service.dart';
import '../services/export_delivery_service.dart';
import '../services/video_engine_channel.dart';
import '../services/web_audio_dsp_service.dart';

enum ExportState { idle, exporting, completed, cancelled, error }

class SilenceSegment {
  const SilenceSegment({
    required this.startMs,
    required this.endMs,
  });

  final int startMs;
  final int endMs;

  int get durationMs => (endMs - startMs).clamp(0, 1 << 30);
}

class SoundPatternMatch {
  const SoundPatternMatch({
    required this.startMs,
    required this.endMs,
    required this.label,
    required this.reason,
  });

  final int startMs;
  final int endMs;
  final String label;
  final String reason;
}

class EditorController extends ChangeNotifier {
  DateTime? _lastAutoSavedAt;
  bool _isAutoSaving = false;

  DateTime? get lastAutoSavedAt => _lastAutoSavedAt;
  bool get isAutoSaving => _isAutoSaving;
  EditorController({
    VideoEngineChannel? engine,
    ProjectStorageService? storage,
  })  : _engine = engine ?? VideoEngineChannel(),
        _storage = storage ?? ProjectStorageService();

  final VideoEngineChannel _engine;
  final ProjectStorageService _storage;
  final Uuid _uuid = const Uuid();

  DeviceCapabilities _capabilities = DeviceCapabilities.fallback();
  List<VideoProject> _savedProjects = [];
  VideoProject? _currentProject;
  int _selectedClipIndex = 0;
  int _playheadMs = 0;
  bool _isPlaying = false;
  double _timelineZoom = 1.0; // 0.5x .. 6.0x
  double _videoTrackHeight = 56.0;
  double _audioTrackHeight = 46.0;
  double _overlayTrackHeight = 36.0;
  double _textTrackHeight = 28.0;
  List<Uint8List> _thumbnails = [];
  final Map<String, List<Uint8List>> _sourceThumbnails = {};
  List<double> _audioWaveform = [];
  final Map<String, List<Uint8List>> _overlayThumbnails = {};
  final Map<String, Uint8List> _mediaImageBytes = {};

  void cacheMediaImageBytes(String sourcePath, Uint8List bytes) {
    if (sourcePath.isEmpty || bytes.isEmpty) return;
    _mediaImageBytes[sourcePath] = bytes;
    // Refresh any already-placed image tracks referencing this path
    final p = _currentProject;
    if (p != null) {
      for (final t in p.overlayTracks) {
        if (t.type == OverlayTrackType.image && t.sourcePath == sourcePath) {
          _overlayThumbnails[t.id] = [bytes];
        }
      }
    }
    notifyListeners();
  }
  final Map<String, List<double>> _overlayWaveforms = {};
  final Set<int> _lockedTrackIndices = {};
  final Set<int> _hiddenTrackIndices = {};

  String? _selectedOverlayId;
  // Overlay IDs whose exact cut/trimmed duration must NEVER be overwritten by VideoPlayer full-source duration.
  final Set<String> _preserveOverlayDurationIds = <String>{};
  String? get selectedOverlayId => _selectedOverlayId;

  OverlayTrackItem? get selectedOverlayItem {
    final p = _currentProject;
    if (p == null || _selectedOverlayId == null) return null;
    for (final t in p.overlayTracks) {
      if (t.id == _selectedOverlayId) return t;
    }
    return null;
  }

  void selectOverlayTrack(String? id) {
    _selectedOverlayId = id;
    notifyListeners();
  }

  int overlayLockKey(OverlayTrackItem item) =>
      item.type == OverlayTrackType.audio ? 100 + item.trackIndex : item.trackIndex + 2;

  bool isOverlayTrackLocked(OverlayTrackItem item) =>
      _lockedTrackIndices.contains(overlayLockKey(item));

  bool isTrackLocked(int trackNumber) => _lockedTrackIndices.contains(trackNumber);
  bool isTrackHidden(int trackNumber) => _hiddenTrackIndices.contains(trackNumber);

  void toggleTrackLock(int trackNumber) {
    if (_lockedTrackIndices.contains(trackNumber)) {
      _lockedTrackIndices.remove(trackNumber);
    } else {
      _lockedTrackIndices.add(trackNumber);
    }
    notifyListeners();
  }

  void toggleTrackVisibility(int trackNumber) {
    if (_hiddenTrackIndices.contains(trackNumber)) {
      _hiddenTrackIndices.remove(trackNumber);
    } else {
      _hiddenTrackIndices.add(trackNumber);
    }
    notifyListeners();
  }

  /// True when all main T1 clips are muted (T3 main audio track speaker off).
  bool get isMainAudioMuted {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty) return false;
    return p.clips.every((c) => c.isMuted);
  }

  /// Instantly mutes or unmutes the entire main audio track (T3).
  void toggleMainAudioMute() {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty || isTrackLocked(99)) return;
    final nextMuted = !isMainAudioMuted;
    final nextClips = p.clips.map((c) => c.copyWith(isMuted: nextMuted)).toList();
    _commitProject(p.copyWith(clips: nextClips));
  }

  /// Set of overlay audio track indices (0=A1, 1=A2, ...) where all items are muted.
  Set<int> get mutedAudioTrackIndices {
    final p = _currentProject;
    if (p == null) return const {};
    final indices = p.overlayTracks
        .where((t) => t.type == OverlayTrackType.audio)
        .map((t) => t.trackIndex)
        .toSet();
    final muted = <int>{};
    for (final idx in indices) {
      final items = p.overlayTracks
          .where((t) => t.type == OverlayTrackType.audio && t.trackIndex == idx);
      if (items.isNotEmpty && items.every((t) => t.isMuted)) {
        muted.add(idx);
      }
    }
    return muted;
  }

  /// Instantly mutes or unmutes an audio overlay track (A1=0, A2=1, ...).
  void toggleAudioOverlayTrackMute(int audioTrackIndex) {
    final p = _currentProject;
    if (p == null || isTrackLocked(100 + audioTrackIndex)) return;
    final items = p.overlayTracks
        .where((t) => t.type == OverlayTrackType.audio && t.trackIndex == audioTrackIndex)
        .toList();
    if (items.isEmpty) return;
    final nextMuted = !items.every((t) => t.isMuted);
    final nextOverlays = p.overlayTracks.map((t) {
      if (t.type == OverlayTrackType.audio && t.trackIndex == audioTrackIndex) {
        return t.copyWith(isMuted: nextMuted);
      }
      return t;
    }).toList();
    _commitProject(p.copyWith(overlayTracks: nextOverlays));
  }

  final List<VideoProject> _undoStack = [];
  final List<VideoProject> _redoStack = [];

  // Export state
  ExportPreset _selectedPreset = ExportPreset.defaultPreset;
  int _selectedFps = 30;
  VideoCodec _selectedCodec = VideoCodec.h264;
  ExportQualityProfile _selectedQuality = ExportQualityProfile.balanced;
  bool _optimizeFileSize = true;
  bool _autoSaveToGallery = true;
  String? _gallerySavedPath;
  ExportState _exportState = ExportState.idle;
  double _exportProgress = 0.0;
  String? _exportedFilePath;
  String? _lastWebDownloadUrl;
  bool _exportCancelRequested = false;
  String? get lastWebDownloadUrl => _lastWebDownloadUrl;
  String? _exportError;
  StreamSubscription<ExportProgressEvent>? _exportSub;
  Timer? _simExportTimer;

  // Getters
  DeviceCapabilities get capabilities => _capabilities;
  List<VideoProject> get savedProjects => _savedProjects;
  VideoProject? get currentProject => _currentProject;
  int get selectedClipIndex => _selectedClipIndex;
  int get playheadMs => _playheadMs;
  bool get isPlaying => _isPlaying;
  double get timelineZoom => _timelineZoom;
  double get videoTrackHeight => _videoTrackHeight;
  double get audioTrackHeight => _audioTrackHeight;
  double get overlayTrackHeight => _overlayTrackHeight;
  double get textTrackHeight => _textTrackHeight;
  List<Uint8List> get thumbnails => _thumbnails;
  Map<String, List<Uint8List>> get sourceThumbnails => _sourceThumbnails;
  List<double> get audioWaveform => _audioWaveform;
  Map<String, List<Uint8List>> get overlayThumbnails => _overlayThumbnails;
  Map<String, List<double>> get overlayWaveforms => _overlayWaveforms;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  ExportPreset get selectedPreset => _selectedPreset;
  int get selectedFps => _selectedFps;
  VideoCodec get selectedCodec => _selectedCodec;
  ExportQualityProfile get selectedQuality => _selectedQuality;
  bool get optimizeFileSize => _optimizeFileSize;
  bool get autoSaveToGallery => _autoSaveToGallery;
  String? get gallerySavedPath => _gallerySavedPath;
  ExportState get exportState => _exportState;
  double get exportProgress => _exportProgress;
  String? get exportedFilePath => _exportedFilePath;
  String? get exportError => _exportError;

  VideoClip? get selectedClip {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty) return null;
    final safeIdx = _selectedClipIndex.clamp(0, p.clips.length - 1);
    return p.clips[safeIdx];
  }

  /// Returns the clip currently under the playhead and elapsed ms inside it.
  ({VideoClip clip, int index, int offsetMs})? get activeClipAtPlayhead {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty) return null;
    int elapsed = 0;
    for (int i = 0; i < p.clips.length; i++) {
      final clip = p.clips[i];
      final end = elapsed + clip.effectiveDurationMs;
      if (_playheadMs <= end || i == p.clips.length - 1) {
        return (
          clip: clip,
          index: i,
          offsetMs: (_playheadMs - elapsed).clamp(0, clip.effectiveDurationMs),
        );
      }
      elapsed = end;
    }
    return null;
  }

  /// Maps a timeline timestamp (ms) to the corresponding clip and source video timestamp.
  ({VideoClip clip, int index, int sourceMs, int offsetMs})? mapTimelineToSource(
    int timelineMs,
  ) {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty) return null;
    final clamped = timelineMs.clamp(0, p.totalDurationMs);
    int elapsed = 0;
    for (int i = 0; i < p.clips.length; i++) {
      final clip = p.clips[i];
      final end = elapsed + clip.effectiveDurationMs;
      if (clamped <= end || i == p.clips.length - 1) {
        final offsetMs = (clamped - elapsed).clamp(0, clip.effectiveDurationMs);
        final sourceMs = (clip.trimStartMs + (offsetMs * clip.speed).round())
            .clamp(clip.trimStartMs, clip.trimEndMs);
        return (
          clip: clip,
          index: i,
          sourceMs: sourceMs,
          offsetMs: offsetMs,
        );
      }
      elapsed = end;
    }
    return null;
  }

  /// Maps a clip index and raw source video timestamp back to timeline time (ms).
  int mapSourceToTimeline(int clipIndex, int sourceMs) {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty) return 0;
    final safeIdx = clipIndex.clamp(0, p.clips.length - 1);
    int elapsed = 0;
    for (int i = 0; i < safeIdx; i++) {
      elapsed += p.clips[i].effectiveDurationMs;
    }
    final clip = p.clips[safeIdx];
    final clampedSource = sourceMs.clamp(clip.trimStartMs, clip.trimEndMs);
    final offsetMs =
        ((clampedSource - clip.trimStartMs) / clip.speed).round();
    return (elapsed + offsetMs).clamp(0, p.totalDurationMs);
  }

  /// Returns the next remaining clip right after [clipIndex] (skips deleted gaps).
  ({int nextClipIndex, int nextSourceMs, int nextTimelineMs})? nextClipAfter(
    int clipIndex,
  ) {
    final p = _currentProject;
    if (p == null || clipIndex < 0 || clipIndex + 1 >= p.clips.length) {
      return null;
    }
    final nextIdx = clipIndex + 1;
    int timelineStart = 0;
    for (int i = 0; i < nextIdx; i++) {
      timelineStart += p.clips[i].effectiveDurationMs;
    }
    return (
      nextClipIndex: nextIdx,
      nextSourceMs: p.clips[nextIdx].trimStartMs,
      nextTimelineMs: timelineStart,
    );
  }

  double get estimatedExportSizeMb {
    final duration = _currentProject?.totalDuration ?? Duration.zero;
    return _selectedPreset.estimateFileSizeMb(
      duration: duration,
      fps: _selectedFps,
      codec: _selectedCodec,
    );
  }

  Future<void> initialize() async {
    _capabilities = await _engine.getDeviceCapabilities();
    _savedProjects = await _storage.loadProjects();
    if (!_capabilities.supportsPresetHeight(_selectedPreset.height)) {
      _selectedPreset = ExportPreset.all.firstWhere(
        (p) => p.height <= _capabilities.maxSupportedHeight,
        orElse: () => ExportPreset.all.first,
      );
    }
    notifyListeners();
  }

  Future<void> _loadOverlayMediaPreviews(String overlayId, String path, OverlayTrackType type) async {
    if (path.isEmpty) {
      // Provide deterministic waveform preview for quick BGM stubs
      if (type == OverlayTrackType.audio) {
        _overlayWaveforms[overlayId] = List<double>.generate(
          60,
          (i) => (0.28 + 0.55 * (((i * 19 + overlayId.hashCode.abs()) % 100) / 100.0)).clamp(0.15, 0.95),
        );
        notifyListeners();
      }
      return;
    }
    try {
      if (type == OverlayTrackType.image) {
        final cached = _mediaImageBytes[path];
        if (cached != null) {
          _overlayThumbnails[overlayId] = [cached];
          notifyListeners();
        }
        return;
      }
      if (type == OverlayTrackType.video) {
        final thumbs = await _engine.generateThumbnails(path: path, count: 8);
        if (thumbs.isNotEmpty) {
          _overlayThumbnails[overlayId] = thumbs;
        }
      }
      final wave = await _engine.extractAudioWaveform(path: path, sampleCount: 64);
      if (wave.isNotEmpty) {
        _overlayWaveforms[overlayId] = wave;
      } else if (type == OverlayTrackType.audio || type == OverlayTrackType.video) {
        _overlayWaveforms[overlayId] = List<double>.generate(
          64,
          (i) => (0.24 + 0.58 * (((i * 19 + overlayId.hashCode.abs()) % 100) / 100.0))
              .clamp(0.12, 0.95),
        );
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _loadTimelineMediaPreviews(String path) async {
    final results = await Future.wait([
      _engine.generateThumbnails(path: path, count: 16),
      _engine.extractAudioWaveform(path: path, sampleCount: 120),
    ]);
    _thumbnails = results[0] as List<Uint8List>;
    if (_thumbnails.isNotEmpty && path.isNotEmpty) {
      _sourceThumbnails[path] = _thumbnails;
    }
    _audioWaveform = results[1] as List<double>;
  }

  Future<VideoProject> createProjectFromVideo(String path, {String? name}) async {
    final meta = await _engine.getMediaMetadata(path);
    final initialDuration = meta.durationMs > 0 ? meta.durationMs : 10000;
    final clip = VideoClip(
      id: _uuid.v4(),
      sourcePath: path,
      sourceDurationMs: initialDuration,
      trimStartMs: 0,
      trimEndMs: initialDuration,
    );
    final project = VideoProject(
      id: _uuid.v4(),
      name: name ?? 'Draft ${DateTime.now().month}/${DateTime.now().day}',
      clips: [clip],
      overlays: const [],
      adjustments: const ColorAdjustments(),
      aspectRatio: CanvasAspectRatio.original,
      updatedAtIso: DateTime.now().toIso8601String(),
    );

    _openProjectInternal(project);
    await _storage.saveProject(project);
    _savedProjects = await _storage.loadProjects();
    notifyListeners();

    // Load real video frames & waveform asynchronously without blocking editor launch
    unawaited(
      _loadTimelineMediaPreviews(path).then((_) => notifyListeners()),
    );
    return project;
  }

  void _reloadAllOverlayPreviews(VideoProject project) {
    for (final item in project.overlayTracks) {
      unawaited(
        _loadOverlayMediaPreviews(item.id, item.sourcePath, item.type),
      );
    }
  }

  Future<void> openProject(VideoProject project) async {
    final normalized = _normalizeNonOverlappingTracks(project);
    _openProjectInternal(normalized);
    if (!identical(normalized, project)) {
      unawaited(_storage.saveProject(normalized));
    }
    notifyListeners();
    if (project.clips.isNotEmpty) {
      await _loadTimelineMediaPreviews(project.clips.first.sourcePath);
      notifyListeners();
    }
    // Always reload video frames, audio waveforms, and image previews for T2+ tracks
    _reloadAllOverlayPreviews(project);
  }

  /// Syncs the REAL video duration reported by VideoPlayerController once
  /// initialized (eliminates any hardcoded 15s fallback on Web & Desktop).
  void syncActualVideoDuration(int actualDurationMs, {String? sourcePath}) {
    final p = _currentProject;
    if (p == null || actualDurationMs <= 500) return;

    bool anyChanged = false;
    final nextClips = p.clips.map((clip) {
      // ONLY update clips that actually belong to [sourcePath] — never overwrite
      // another video's duration when switching clips during playback!
      if (sourcePath != null && clip.sourcePath != sourcePath) return clip;
      if (clip.sourceDurationMs == actualDurationMs) return clip;
      final wasFullLength =
          clip.trimStartMs == 0 && (clip.trimEndMs == clip.sourceDurationMs);
      final nextTrimEnd = wasFullLength
          ? actualDurationMs
          : clip.trimEndMs.clamp(500, actualDurationMs);
      anyChanged = true;
      return clip.copyWith(
        sourceDurationMs: actualDurationMs,
        trimStartMs: clip.trimStartMs.clamp(0, nextTrimEnd - 500),
        trimEndMs: nextTrimEnd,
      );
    }).toList();
    if (!anyChanged) return;
    _currentProject = p.copyWith(clips: nextClips);
    _storage.saveProject(_currentProject!);
    notifyListeners();
  }

  void setTimelineZoom(double zoom) {
    _timelineZoom = zoom.clamp(0.5, 6.0);
    notifyListeners();
  }

  void zoomTimelineIn() => setTimelineZoom(_timelineZoom + 0.5);
  void zoomTimelineOut() => setTimelineZoom(_timelineZoom - 0.5);
  void fitTimeline() => setTimelineZoom(1.0);

  void _openProjectInternal(VideoProject project) {
    _currentProject = project;
    _selectedClipIndex = 0;
    _playheadMs = 0;
    _isPlaying = false;
    _timelineZoom = 1.0;
    _undoStack.clear();
    _redoStack.clear();
    _thumbnails = [];
    _audioWaveform = [];
    _overlayThumbnails.clear();
    _overlayWaveforms.clear();
  }

  void _commitProject(VideoProject next) {
    if (_currentProject != null) {
      _undoStack.add(_currentProject!);
      if (_undoStack.length > 40) _undoStack.removeAt(0);
    }
    _redoStack.clear();
    _currentProject = next;
    _storage.saveProject(next);
    _lastAutoSavedAt = DateTime.now();
    notifyListeners();
    saveCurrentProjectNow(refreshList: false, notify: false);
  }


  /// Persists the active project immediately with a fresh timestamp.
  /// Safe to call periodically, on app lifecycle pause, and before exit.
  Future<void> saveCurrentProjectNow({bool refreshList = true, bool notify = false}) async {
    final p = _currentProject;
    if (p == null || _isAutoSaving) return;
    _isAutoSaving = true;
    try {
      final stamped = p.copyWith(updatedAtIso: DateTime.now().toIso8601String());
      _currentProject = stamped;
      await _storage.saveProject(stamped);
      if (refreshList) {
        _savedProjects = await _storage.loadProjects();
      }
      _lastAutoSavedAt = DateTime.now();
      if (notify) notifyListeners();
    } catch (_) {
    } finally {
      _isAutoSaving = false;
    }
  }

  void undo() {
    if (!canUndo || _currentProject == null) return;
    _redoStack.add(_currentProject!);
    _currentProject = _undoStack.removeLast();
    notifyListeners();
  }

  void redo() {
    if (!canRedo || _currentProject == null) return;
    _undoStack.add(_currentProject!);
    _currentProject = _redoStack.removeLast();
    notifyListeners();
  }

  void selectClip(int index) {
    if (_currentProject == null) return;
    _selectedOverlayId = null;
    _selectedClipIndex = index.clamp(0, _currentProject!.clips.length - 1);
    notifyListeners();
  }

  DateTime _lastPlayheadNotifyAt = DateTime.fromMillisecondsSinceEpoch(0);
  String _exportCustomFileName = '';

  String get exportCustomFileName => _exportCustomFileName;

  void setExportCustomFileName(String name) {
    _exportCustomFileName = name;
  }

  String generateDefaultExportBaseName() {
    final seq = (DateTime.now().millisecondsSinceEpoch % 10000000).toString().padLeft(7, '0');
    return 'VDP_$seq';
  }

  String get resolvedExportBaseName {
    final cleaned = _exportCustomFileName
        .trim()
        .replaceAll(RegExp(r'\.(mp4|mov|webm)$', caseSensitive: false), '')
        .replaceAll(RegExp(r'[^A-Za-z0-9_\- ]'), '_')
        .trim();
    return cleaned.isNotEmpty ? cleaned : generateDefaultExportBaseName();
  }

  /// Frees cached thumbnails/waveforms in RAM without touching project edits.
  void clearMemoryCaches() {
    _sourceThumbnails.clear();
    _overlayThumbnails.clear();
    _overlayWaveforms.clear();
    notifyListeners();
  }

  void setPlayhead(int ms, {bool throttle = false}) {
    final maxMs = _currentProject?.totalDurationMs ?? 0;
    final clamped = ms.clamp(0, maxMs);
    if (throttle) {
      final now = DateTime.now();
      final elapsedMs = now.difference(_lastPlayheadNotifyAt).inMilliseconds;
      final atEdge = clamped == 0 || clamped == maxMs;
      if (!atEdge && elapsedMs < 40 && (clamped - _playheadMs).abs() < 55) {
        _playheadMs = clamped;
        return;
      }
      _lastPlayheadNotifyAt = now;
    }
    _playheadMs = clamped;
    notifyListeners();
  }

  void setPlaying(bool playing) {
    _isPlaying = playing;
    notifyListeners();
  }

  void updateAspectRatio(CanvasAspectRatio ratio) {
    final p = _currentProject;
    if (p == null) return;
    _commitProject(p.copyWith(aspectRatio: ratio));
  }

  /// Applies color filter, gradient & manual adjustments ONLY to the selected clip.
  void updateColorAdjustments(ColorAdjustments adjustments) {
    final p = _currentProject;
    final clip = selectedClip;
    if (p == null || clip == null) return;
    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[_selectedClipIndex] = clip.copyWith(adjustments: adjustments);
    _commitProject(p.copyWith(clips: nextClips));
  }

  void applyFilterPreset(String presetName) {
    final clip = selectedClip;
    if (clip == null) return;
    final current = clip.adjustments;
    final base = current.copyWith(filterPreset: presetName);

    switch (presetName) {
      case 'vivid':
        updateColorAdjustments(base.copyWith(brightness: 0.04, contrast: 1.15, saturation: 1.40));
      case 'cinema':
        updateColorAdjustments(base.copyWith(brightness: -0.04, contrast: 1.22, saturation: 0.82));
      case 'mono':
        updateColorAdjustments(base.copyWith(brightness: 0.02, contrast: 1.20, saturation: 0.0));
      case 'warm':
        updateColorAdjustments(base.copyWith(brightness: 0.05, contrast: 1.08, saturation: 1.25));
      case 'cool':
        updateColorAdjustments(base.copyWith(brightness: 0.0, contrast: 1.12, saturation: 0.90));
      case 'vintage':
        updateColorAdjustments(base.copyWith(brightness: -0.02, contrast: 0.92, saturation: 0.65));
      case 'cyberpunk':
        updateColorAdjustments(base.copyWith(brightness: 0.02, contrast: 1.28, saturation: 1.65));
      case 'dramatic':
        updateColorAdjustments(base.copyWith(brightness: -0.08, contrast: 1.38, saturation: 0.95));
      case 'fade':
        updateColorAdjustments(base.copyWith(brightness: 0.08, contrast: 0.82, saturation: 0.78));
      default:
        updateColorAdjustments(base.copyWith(brightness: 0.0, contrast: 1.0, saturation: 1.0, filterPreset: 'none'));
    }
  }

  void updateColorGradient(ColorGradientPreset preset, {double? opacity}) {
    final clip = selectedClip;
    if (clip == null) return;
    updateColorAdjustments(
      clip.adjustments.copyWith(
        gradientPreset: preset,
        gradientOpacity:
            (opacity ?? clip.adjustments.gradientOpacity).clamp(0.0, 0.65),
      ),
    );
  }

  double _presetPitchSemitones(AudioEffectType effect) => switch (effect) {
        AudioEffectType.male => -4.0,
        AudioEffectType.monster => -8.5,
        AudioEffectType.cave => -1.0,
        AudioEffectType.robot => -1.0,
        AudioEffectType.alien => 3.0,
        AudioEffectType.female => 4.5,
        AudioEffectType.baby => 6.5,
        AudioEffectType.chipmunk => 7.5,
        AudioEffectType.helium => 10.5,
        _ => 0.0,
      };

  void updateSelectedClipAudioEffect(AudioEffectType effect) {
    final p = _currentProject;
    final clip = selectedClip;
    if (p == null || clip == null) return;
    final nextClip = clip.copyWith(audioEffect: effect);
    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[_selectedClipIndex] = nextClip;
    WebAudioDspService.apply(
      dsp: nextClip.audioDsp,
      effectivePitchSemitones: nextClip.audioDsp.pitchSemitones.abs() > 0.1
          ? nextClip.audioDsp.pitchSemitones
          : _presetPitchSemitones(effect),
    );
    _commitProject(p.copyWith(clips: nextClips));
  }

  void updateSelectedClipDenoise(double strength) {
    final p = _currentProject;
    final clip = selectedClip;
    if (p == null || clip == null) return;
    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[_selectedClipIndex] =
        clip.copyWith(denoiseStrength: strength.clamp(0.0, 1.0));
    _commitProject(p.copyWith(clips: nextClips));
  }

  void updateSelectedClipVolume(double volume) {
    final p = _currentProject;
    final clip = selectedClip;
    if (p == null || clip == null) return;
    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[_selectedClipIndex] = clip.copyWith(
      volume: volume.clamp(0.0, 2.0),
      isMuted: volume <= 0.001,
    );
    _commitProject(p.copyWith(clips: nextClips));
  }

  void updateSelectedClipTransition(TransitionType type, {int? durationMs}) {
    applyTransitionToClip(_selectedClipIndex, type, durationMs: durationMs);
  }

  /// Directly drops a transition onto a specific clip / cut seam index.
  void applyTransitionToClip(
    int clipIndex,
    TransitionType type, {
    int? durationMs,
  }) {
    final p = _currentProject;
    if (p == null || clipIndex < 0 || clipIndex >= p.clips.length) return;
    final clip = p.clips[clipIndex];
    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[clipIndex] = clip.copyWith(
      transitionIn: type,
      transitionDurationMs:
          (durationMs ?? clip.transitionDurationMs).clamp(200, 1500),
    );
    _selectedClipIndex = clipIndex;
    _commitProject(p.copyWith(clips: nextClips));
  }

  void updateSelectedClipTrim({int? startMs, int? endMs}) {
    final p = _currentProject;
    final clip = selectedClip;
    if (p == null || clip == null) return;

    const minClipMs = 150;
    final nextStart =
        (startMs ?? clip.trimStartMs).clamp(0, clip.trimEndMs - minClipMs);
    final nextEnd = (endMs ?? clip.trimEndMs)
        .clamp(nextStart + minClipMs, clip.sourceDurationMs);
    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[_selectedClipIndex] = clip.copyWith(
      trimStartMs: nextStart,
      trimEndMs: nextEnd,
    );
    _commitProject(p.copyWith(clips: nextClips));
    final maxMs = _currentProject?.totalDurationMs ?? 0;
    if (_playheadMs > maxMs) _playheadMs = maxMs;
  }

  void trimSelectedClipByDelta({int startDeltaMs = 0, int endDeltaMs = 0}) {
    final clip = selectedClip;
    if (clip == null) return;
    updateSelectedClipTrim(
      startMs: clip.trimStartMs + startDeltaMs,
      endMs: clip.trimEndMs + endDeltaMs,
    );
  }

  void updateSelectedClipSpeed(double speed) {
    final p = _currentProject;
    final clip = selectedClip;
    if (p == null || clip == null) return;

    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[_selectedClipIndex] = clip.copyWith(speed: speed.clamp(0.25, 4.0));
    _commitProject(p.copyWith(clips: nextClips));
  }

  void toggleMuteSelectedClip() {
    final p = _currentProject;
    final clip = selectedClip;
    if (p == null || clip == null) return;

    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[_selectedClipIndex] = clip.copyWith(isMuted: !clip.isMuted);
    _commitProject(p.copyWith(clips: nextClips));
  }

  /// Splits the clip at the exact playhead cursor position (minimum 150ms per piece).
  /// Returns true if a cut was created.
  int _nextUnusedTrackIndex(VideoProject p, OverlayTrackType type) {
    final isAudio = type == OverlayTrackType.audio;
    final existing = p.overlayTracks
        .where((t) => (t.type == OverlayTrackType.audio) == isAudio)
        .map((t) => t.trackIndex);
    if (existing.isEmpty) return 0;
    final maxIdx = existing.reduce((a, b) => a > b ? a : b);
    return (maxIdx + 1).clamp(0, 19);
  }

  /// Splits ALL timeline tracks (T1 main clips, T2+ overlay video/image/audio/detached audio,
  /// and text overlays) spanning the exact playhead position (minimum 150ms per piece).
  /// Returns true if at least one item on any track was cut.
  bool splitClipAtPlayhead() {
    final p = _currentProject;
    if (p == null) return false;

    const minMarginMs = 150;
    bool didSplit = false;
    final splitParentIdMap = <String, String>{};

    // 1. Split T1 main video clip spanning playhead (skip if T1 is locked)
    final nextClips = List<VideoClip>.from(p.clips);
    int elapsed = 0;
    for (int i = 0; !isTrackLocked(1) && i < nextClips.length; i++) {
      final clip = nextClips[i];
      final clipEnd = elapsed + clip.effectiveDurationMs;
      if (_playheadMs > elapsed + minMarginMs &&
          _playheadMs < clipEnd - minMarginMs) {
        final relativeOffset = ((_playheadMs - elapsed) * clip.speed).round();
        final splitSourceMs = (clip.trimStartMs + relativeOffset).clamp(
          clip.trimStartMs + minMarginMs,
          clip.trimEndMs - minMarginMs,
        );
        final secondId = _uuid.v4();
        splitParentIdMap[clip.id] = secondId;

        final first = clip.copyWith(trimEndMs: splitSourceMs);
        final second = VideoClip(
          id: secondId,
          sourcePath: clip.sourcePath,
          sourceDurationMs: clip.sourceDurationMs,
          trimStartMs: splitSourceMs,
          trimEndMs: clip.trimEndMs,
          speed: clip.speed,
          volume: clip.volume,
          isMuted: clip.isMuted,
          audioEffect: clip.audioEffect,
          denoiseStrength: clip.denoiseStrength,
          transitionIn: TransitionType.none,
          transitionDurationMs: clip.transitionDurationMs,
          adjustments: clip.adjustments,
          audioDsp: clip.audioDsp,
          chromaKey: clip.chromaKey,
          isAudioDetached: clip.isAudioDetached,
        );

        nextClips
          ..removeAt(i)
          ..insertAll(i, [first, second]);
        _selectedClipIndex = i + 1;
        didSplit = true;
        break;
      }
      elapsed = clipEnd;
    }

    // 2. Split EVERY T2+ overlay video/image/audio/detached-audio track spanning playhead
    final nextOverlayTracks = <OverlayTrackItem>[];
    for (final item in p.overlayTracks) {
      if (!isOverlayTrackLocked(item) && !(item.type == OverlayTrackType.audio && item.detachedFromClipId != null && isTrackLocked(99)) &&
          _playheadMs > item.startTimeMs + minMarginMs &&
          _playheadMs < item.endTimeMs - minMarginMs) {
        final secondId = _uuid.v4();
        splitParentIdMap[item.id] = secondId;

        final cutOffsetMs = _playheadMs - item.startTimeMs;
        final first = item.copyWith(endTimeMs: _playheadMs);
        final second = item.copyWith(
          id: secondId,
          startTimeMs: _playheadMs,
          endTimeMs: item.endTimeMs,
          sourceStartMs: item.sourceStartMs + cutOffsetMs,
        );
        if (_overlayThumbnails.containsKey(item.id)) {
          _overlayThumbnails[secondId] = List<Uint8List>.from(_overlayThumbnails[item.id]!);
        }
        if (_overlayWaveforms.containsKey(item.id)) {
          _overlayWaveforms[secondId] = List<double>.from(_overlayWaveforms[item.id]!);
        }
        _preserveOverlayDurationIds.add(first.id);
        _preserveOverlayDurationIds.add(second.id);
        nextOverlayTracks.add(first);
        nextOverlayTracks.add(second);
        didSplit = true;
      } else {
        nextOverlayTracks.add(item);
      }
    }

    // Re-link second halves of detached audio tracks to the second half of their parent clip/overlay
    final relinkedOverlays = nextOverlayTracks.map((item) {
      final parentId = item.detachedFromClipId;
      if (parentId != null &&
          splitParentIdMap.containsKey(parentId) &&
          item.startTimeMs >= _playheadMs) {
        return item.copyWith(detachedFromClipId: splitParentIdMap[parentId]);
      }
      return item;
    }).toList();

    // 3. Split EVERY text overlay spanning playhead
    final nextTextOverlays = <TextOverlay>[];
    for (final ov in p.overlays) {
      if (_playheadMs > ov.startTimeMs + minMarginMs &&
          _playheadMs < ov.endTimeMs - minMarginMs) {
        nextTextOverlays.add(ov.copyWith(endTimeMs: _playheadMs));
        nextTextOverlays.add(ov.copyWith(
          id: _uuid.v4(),
          startTimeMs: _playheadMs,
          endTimeMs: ov.endTimeMs,
        ));
        didSplit = true;
      } else {
        nextTextOverlays.add(ov);
      }
    }

    if (!didSplit) return false;
    _commitProject(
      p.copyWith(
        clips: nextClips,
        overlayTracks: relinkedOverlays,
        overlays: nextTextOverlays,
      ),
    );
    return true;
  }

  /// Deletes the currently selected cut segment from the timeline.
  /// Supports multiple cuts & undo/redo; keeps at least 1 clip in project.
  bool deleteSelectedClip() {
    final p = _currentProject;
    if (p == null || p.clips.length <= 1 || isTrackLocked(1)) return false;

    final removeIdx = _selectedClipIndex.clamp(0, p.clips.length - 1);
    int removedStartMs = 0;
    for (int i = 0; i < removeIdx; i++) {
      removedStartMs += p.clips[i].effectiveDurationMs;
    }

    final nextClips = List<VideoClip>.from(p.clips)..removeAt(removeIdx);
    _selectedClipIndex = removeIdx.clamp(0, nextClips.length - 1);
    _commitProject(p.copyWith(clips: nextClips));
    final maxMs = _currentProject?.totalDurationMs ?? 0;
    _playheadMs = removedStartMs.clamp(0, maxMs);
    notifyListeners();
    return true;
  }

  bool get canDeleteSelectedClip =>
      (_currentProject?.clips.length ?? 0) > 1;

  /// Detects silent audio intervals across T1 video clips using the normalized
  /// audio waveform envelope (`0.0..1.0`). Returns timeline-relative ranges.
  List<SilenceSegment> detectSilences({
    double threshold = 0.16,
    int minDurationMs = 500,
    int paddingMs = 80,
  }) {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty || _audioWaveform.isEmpty) {
      return const [];
    }

    final results = <SilenceSegment>[];
    final binCount = _audioWaveform.length;
    int timelineElapsed = 0;

    for (final clip in p.clips) {
      final clipEffDur = clip.effectiveDurationMs;
      final sourceDur = clip.sourceDurationMs;
      if (sourceDur <= 0 || clipEffDur <= 0) {
        timelineElapsed += clipEffDur;
        continue;
      }

      final binSourceMs = sourceDur / binCount;
      int? rawSilentStartTimeline;
      int? rawSilentEndTimeline;

      for (int i = 0; i < binCount; i++) {
        final binSrcStart = i * binSourceMs;
        final binSrcEnd = (i + 1) * binSourceMs;
        if (binSrcEnd <= clip.trimStartMs) continue;
        if (binSrcStart >= clip.trimEndMs) break;

        final clampedSrcStart = binSrcStart.clamp(
          clip.trimStartMs.toDouble(),
          clip.trimEndMs.toDouble(),
        );
        final clampedSrcEnd = binSrcEnd.clamp(
          clip.trimStartMs.toDouble(),
          clip.trimEndMs.toDouble(),
        );

        final segTimelineStart =
            timelineElapsed + ((clampedSrcStart - clip.trimStartMs) / clip.speed).round();
        final segTimelineEnd =
            timelineElapsed + ((clampedSrcEnd - clip.trimStartMs) / clip.speed).round();

        final isQuiet = _audioWaveform[i] <= threshold;
        if (isQuiet) {
          rawSilentStartTimeline ??= segTimelineStart;
          rawSilentEndTimeline = segTimelineEnd;
        } else if (rawSilentStartTimeline != null && rawSilentEndTimeline != null) {
          final paddedStart = rawSilentStartTimeline + paddingMs;
          final paddedEnd = rawSilentEndTimeline - paddingMs;
          if (paddedEnd - paddedStart >= minDurationMs) {
            results.add(SilenceSegment(startMs: paddedStart, endMs: paddedEnd));
          }
          rawSilentStartTimeline = null;
          rawSilentEndTimeline = null;
        }
      }

      if (rawSilentStartTimeline != null && rawSilentEndTimeline != null) {
        final paddedStart = rawSilentStartTimeline + paddingMs;
        final paddedEnd = rawSilentEndTimeline - paddingMs;
        if (paddedEnd - paddedStart >= minDurationMs) {
          results.add(SilenceSegment(startMs: paddedStart, endMs: paddedEnd));
        }
      }

      timelineElapsed += clipEffDur;
    }

    return results;
  }

  /// Detects unwanted sound patterns locally from the audio waveform envelope:
  /// - Loud spikes (cough/shout/pop above [spikeThreshold])
  /// - Sharp transients (clap/click/mic bump with sudden jump between bins)
  /// - Soft sustained hum/mumble (low-mid band below 0.28 above 0.08)
  List<SoundPatternMatch> detectSoundPatterns({
    bool detectLoudSpikes = true,
    bool detectSharpTransients = true,
    bool detectSoftHum = false,
    double spikeThreshold = 0.72,
    int paddingMs = 80,
  }) {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty || _audioWaveform.isEmpty) {
      return const [];
    }

    final matches = <SoundPatternMatch>[];
    final binCount = _audioWaveform.length;
    int timelineElapsed = 0;

    for (final clip in p.clips) {
      final clipEffDur = clip.effectiveDurationMs;
      final sourceDur = clip.sourceDurationMs;
      if (sourceDur <= 0 || clipEffDur <= 0) {
        timelineElapsed += clipEffDur;
        continue;
      }

      final binSourceMs = sourceDur / binCount;
      double? prevAmp;
      int? humStart;
      int? humEnd;

      for (int i = 0; i < binCount; i++) {
        final binSrcStart = i * binSourceMs;
        final binSrcEnd = (i + 1) * binSourceMs;
        if (binSrcEnd <= clip.trimStartMs) {
          prevAmp = _audioWaveform[i];
          continue;
        }
        if (binSrcStart >= clip.trimEndMs) break;

        final clampedSrcStart = binSrcStart.clamp(
          clip.trimStartMs.toDouble(),
          clip.trimEndMs.toDouble(),
        );
        final clampedSrcEnd = binSrcEnd.clamp(
          clip.trimStartMs.toDouble(),
          clip.trimEndMs.toDouble(),
        );

        final segStart =
            timelineElapsed + ((clampedSrcStart - clip.trimStartMs) / clip.speed).round();
        final segEnd =
            timelineElapsed + ((clampedSrcEnd - clip.trimStartMs) / clip.speed).round();
        final amp = _audioWaveform[i];

        if (detectLoudSpikes && amp >= spikeThreshold) {
          final start = (segStart - paddingMs).clamp(timelineElapsed, timelineElapsed + clipEffDur);
          final end = (segEnd + paddingMs).clamp(start + 120, timelineElapsed + clipEffDur);
          matches.add(
            SoundPatternMatch(
              startMs: start,
              endMs: end,
              label: 'Loud Spike / Cough',
              reason: 'Peak ${(amp * 100).round()}% >= ${(spikeThreshold * 100).round()}%',
            ),
          );
        } else if (detectSharpTransients &&
            prevAmp != null &&
            (amp - prevAmp) >= 0.34 &&
            amp >= (spikeThreshold * 0.72)) {
          final start = (segStart - paddingMs).clamp(timelineElapsed, timelineElapsed + clipEffDur);
          final end = (segEnd + paddingMs).clamp(start + 120, timelineElapsed + clipEffDur);
          matches.add(
            SoundPatternMatch(
              startMs: start,
              endMs: end,
              label: 'Clap / Click / Bump',
              reason: 'Sharp jump +${((amp - prevAmp) * 100).round()}%',
            ),
          );
        }

        if (detectSoftHum && amp >= 0.08 && amp <= 0.26) {
          humStart ??= segStart;
          humEnd = segEnd;
        } else if (humStart != null && humEnd != null) {
          if (humEnd - humStart >= 450) {
            matches.add(
              SoundPatternMatch(
                startMs: humStart,
                endMs: humEnd,
                label: 'Soft Hum / Mumble',
                reason: 'Low sustained noise',
              ),
            );
          }
          humStart = null;
          humEnd = null;
        }

        prevAmp = amp;
      }

      if (humStart != null && humEnd != null && humEnd - humStart >= 450) {
        matches.add(
          SoundPatternMatch(
            startMs: humStart,
            endMs: humEnd,
            label: 'Soft Hum / Mumble',
            reason: 'Low sustained noise',
          ),
        );
      }

      timelineElapsed += clipEffDur;
    }

    matches.sort((a, b) => a.startMs.compareTo(b.startMs));
    return matches;
  }

  /// Ripple-deletes all approved [segments] from T1 clips in a single undoable
  /// commit. Preserves sourceStart/trim continuity, FX, speed, and auto-saves.
  int removeSilenceSegments(List<SilenceSegment> segments) {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty || segments.isEmpty || isTrackLocked(1)) {
      return 0;
    }

    // Sort & merge overlapping silence ranges
    final sorted = List<SilenceSegment>.from(segments)
      ..sort((a, b) => a.startMs.compareTo(b.startMs));
    final merged = <SilenceSegment>[];
    for (final seg in sorted) {
      if (seg.endMs <= seg.startMs) continue;
      if (merged.isEmpty || seg.startMs > merged.last.endMs) {
        merged.add(seg);
      } else {
        final prev = merged.removeLast();
        merged.add(
          SilenceSegment(
            startMs: prev.startMs,
            endMs: seg.endMs > prev.endMs ? seg.endMs : prev.endMs,
          ),
        );
      }
    }
    if (merged.isEmpty) return 0;

    final nextClips = <VideoClip>[];
    int timelineElapsed = 0;

    for (final clip in p.clips) {
      final clipStart = timelineElapsed;
      final clipEnd = timelineElapsed + clip.effectiveDurationMs;

      // Gather silent intervals overlapping this clip
      int cursor = clipStart;
      bool isFirstPiece = true;
      for (final seg in merged) {
        if (seg.endMs <= clipStart) continue;
        if (seg.startMs >= clipEnd) break;

        final cutStart = seg.startMs.clamp(clipStart, clipEnd);
        final cutEnd = seg.endMs.clamp(clipStart, clipEnd);

        if (cutStart > cursor) {
          final keepStartSrc =
              clip.trimStartMs + ((cursor - clipStart) * clip.speed).round();
          final keepEndSrc =
              clip.trimStartMs + ((cutStart - clipStart) * clip.speed).round();
          if (keepEndSrc - keepStartSrc >= 100) {
            nextClips.add(
              VideoClip(
                id: _uuid.v4(),
                sourcePath: clip.sourcePath,
                sourceDurationMs: clip.sourceDurationMs,
                trimStartMs: keepStartSrc,
                trimEndMs: keepEndSrc,
                speed: clip.speed,
                volume: clip.volume,
                isMuted: clip.isMuted,
                audioEffect: clip.audioEffect,
                denoiseStrength: clip.denoiseStrength,
                transitionIn: isFirstPiece ? clip.transitionIn : TransitionType.none,
                transitionDurationMs: clip.transitionDurationMs,
                adjustments: clip.adjustments,
                audioDsp: clip.audioDsp,
                chromaKey: clip.chromaKey,
                isAudioDetached: clip.isAudioDetached,
              ),
            );
            isFirstPiece = false;
          }
        }
        if (cutEnd > cursor) {
          cursor = cutEnd;
        }
      }

      if (cursor < clipEnd) {
        final keepStartSrc =
            clip.trimStartMs + ((cursor - clipStart) * clip.speed).round();
        final keepEndSrc = clip.trimEndMs;
        if (keepEndSrc - keepStartSrc >= 100) {
          nextClips.add(
            VideoClip(
              id: _uuid.v4(),
              sourcePath: clip.sourcePath,
              sourceDurationMs: clip.sourceDurationMs,
              trimStartMs: keepStartSrc,
              trimEndMs: keepEndSrc,
              speed: clip.speed,
              volume: clip.volume,
              isMuted: clip.isMuted,
              audioEffect: clip.audioEffect,
              denoiseStrength: clip.denoiseStrength,
              transitionIn: isFirstPiece ? clip.transitionIn : TransitionType.none,
              transitionDurationMs: clip.transitionDurationMs,
              adjustments: clip.adjustments,
              audioDsp: clip.audioDsp,
              chromaKey: clip.chromaKey,
              isAudioDetached: clip.isAudioDetached,
            ),
          );
        }
      }

      timelineElapsed = clipEnd;
    }

    // Never leave the project completely empty
    if (nextClips.isEmpty) {
      nextClips.add(p.clips.first);
      return 0;
    }

    _selectedClipIndex = _selectedClipIndex.clamp(0, nextClips.length - 1);
    _commitProject(p.copyWith(clips: nextClips));
    final maxMs = _currentProject?.totalDurationMs ?? 0;
    _playheadMs = _playheadMs.clamp(0, maxMs);
    notifyListeners();
    return merged.length;
  }

  MaskOverlay? addMaskOverlay({
    MaskEffectType effectType = MaskEffectType.blur,
  }) {
    final p = _currentProject;
    if (p == null) return null;
    final total = p.totalDurationMs;
    final start = _playheadMs.clamp(0, total > 500 ? total - 500 : 0);
    final end = (start + 4000).clamp(start + 500, total > 500 ? total : 4000);
    final mask = MaskOverlay(
      id: _uuid.v4(),
      startTimeMs: start,
      endTimeMs: end,
      effectType: effectType,
    );
    _commitProject(p.copyWith(masks: [...p.masks, mask]));
    return mask;
  }

  void updateMaskOverlay(MaskOverlay updated) {
    final p = _currentProject;
    if (p == null) return;
    final next = p.masks.map((m) => m.id == updated.id ? updated : m).toList();
    _currentProject = p.copyWith(masks: next);
    notifyListeners();
  }

  void addOrUpdateMaskKeyframe(String maskId) {
    final p = _currentProject;
    if (p == null) return;
    final idx = p.masks.indexWhere((m) => m.id == maskId);
    if (idx < 0) return;
    final mask = p.masks[idx];
    final current = mask.sampleAt(_playheadMs);
    final nextKf = MaskKeyframe(
      timeMs: _playheadMs,
      xRatio: mask.keyframes.isEmpty ? mask.xRatio : current.xRatio,
      yRatio: mask.keyframes.isEmpty ? mask.yRatio : current.yRatio,
      widthRatio: mask.keyframes.isEmpty ? mask.widthRatio : current.widthRatio,
      heightRatio: mask.keyframes.isEmpty ? mask.heightRatio : current.heightRatio,
    );
    final nextList = List<MaskKeyframe>.from(mask.keyframes)
      ..removeWhere((k) => (k.timeMs - _playheadMs).abs() <= 80)
      ..add(nextKf)
      ..sort((a, b) => a.timeMs.compareTo(b.timeMs));
    final nextMasks = List<MaskOverlay>.from(p.masks);
    nextMasks[idx] = mask.copyWith(keyframes: nextList);
    _commitProject(p.copyWith(masks: nextMasks));
  }

  void removeMaskOverlay(String maskId) {
    final p = _currentProject;
    if (p == null) return;
    _commitProject(
      p.copyWith(masks: p.masks.where((m) => m.id != maskId).toList()),
    );
  }

  void addTextOverlay(String text) {
    final p = _currentProject;
    if (p == null || text.trim().isEmpty) return;
    final start = _playheadMs;
    final end = (start + 3500).clamp(start + 1000, p.totalDurationMs);
    final safeTrackIdx = _resolveNonOverlappingTextTrackIndex(
      p,
      preferredTrackIndex: 0,
      startTimeMs: start,
      endTimeMs: end,
    );
    final overlay = TextOverlay(
      id: _uuid.v4(),
      text: text.trim(),
      startTimeMs: start,
      endTimeMs: end,
      trackIndex: safeTrackIdx,
    );
    _commitProject(p.copyWith(overlays: [...p.overlays, overlay]));
  }

  // Track height vertical resize controls
  void resizeVideoTrackHeight(double delta) {
    _videoTrackHeight = (_videoTrackHeight + delta).clamp(36.0, 120.0);
    notifyListeners();
  }

  void resizeAudioTrackHeight(double delta) {
    _audioTrackHeight = (_audioTrackHeight + delta).clamp(30.0, 100.0);
    notifyListeners();
  }

  void resizeOverlayTrackHeight(double delta) {
    _overlayTrackHeight = (_overlayTrackHeight + delta).clamp(26.0, 90.0);
    notifyListeners();
  }

  void resizeTextTrackHeight(double delta) {
    _textTrackHeight = (_textTrackHeight + delta).clamp(22.0, 72.0);
    notifyListeners();
  }

  // Pro Audio DSP (5-Band EQ, Reverb, Echo/Delay, Compressor, Noise Gate)
  void updateSelectedClipAudioDsp(AudioDspConfig dsp) {
    final p = _currentProject;
    final clip = selectedClip;
    if (p == null || clip == null) return;
    final nextClip = clip.copyWith(audioDsp: dsp);
    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[_selectedClipIndex] = nextClip;
    WebAudioDspService.apply(
      dsp: dsp,
      effectivePitchSemitones: dsp.pitchSemitones.abs() > 0.1
          ? dsp.pitchSemitones
          : _presetPitchSemitones(nextClip.audioEffect),
    );
    _commitProject(p.copyWith(clips: nextClips));
  }

  void applyEqPreset(String presetName) {
    final clip = selectedClip;
    if (clip == null) return;
    final cur = clip.audioDsp;
    switch (presetName) {
      case 'vocal':
        updateSelectedClipAudioDsp(cur.copyWith(
          eqPreset: 'vocal',
          eq60Hz: -2.0,
          eq230Hz: 1.0,
          eq910Hz: 2.5,
          eq3600Hz: 4.0,
          eq14000Hz: 2.0,
        ));
      case 'bass':
        updateSelectedClipAudioDsp(cur.copyWith(
          eqPreset: 'bass',
          eq60Hz: 7.0,
          eq230Hz: 4.5,
          eq910Hz: -0.5,
          eq3600Hz: 0.0,
          eq14000Hz: 1.0,
        ));
      case 'podcast':
        updateSelectedClipAudioDsp(cur.copyWith(
          eqPreset: 'podcast',
          eq60Hz: -3.0,
          eq230Hz: 2.0,
          eq910Hz: 3.0,
          eq3600Hz: 3.5,
          eq14000Hz: 1.0,
          compressorThresholdDb: -20.0,
          compressorRatio: 3.5,
        ));
      case 'warm':
        updateSelectedClipAudioDsp(cur.copyWith(
          eqPreset: 'warm',
          eq60Hz: 3.0,
          eq230Hz: 3.0,
          eq910Hz: 0.5,
          eq3600Hz: -1.5,
          eq14000Hz: -2.0,
        ));
      case 'bright':
        updateSelectedClipAudioDsp(cur.copyWith(
          eqPreset: 'bright',
          eq60Hz: -1.0,
          eq230Hz: 0.0,
          eq910Hz: 1.0,
          eq3600Hz: 4.5,
          eq14000Hz: 6.0,
        ));
      default:
        updateSelectedClipAudioDsp(cur.copyWith(
          eqPreset: 'flat',
          eq60Hz: 0.0,
          eq230Hz: 0.0,
          eq910Hz: 0.0,
          eq3600Hz: 0.0,
          eq14000Hz: 0.0,
        ));
    }
  }

  // Individual FX Removal / Reset (for Applied FX Inspector)
  void resetSelectedClipFilter() {
    final clip = selectedClip;
    if (clip == null) return;
    updateColorAdjustments(clip.adjustments.copyWith(
      filterPreset: 'none',
      brightness: 0.0,
      contrast: 1.0,
      saturation: 1.0,
    ));
  }

  void resetSelectedClipGradient() {
    final clip = selectedClip;
    if (clip == null) return;
    updateColorAdjustments(clip.adjustments.copyWith(
      gradientPreset: ColorGradientPreset.none,
    ));
  }

  void resetSelectedClipSpeed() => updateSelectedClipSpeed(1.0);
  void resetSelectedClipAudioFx() => updateSelectedClipAudioEffect(AudioEffectType.none);
  void resetSelectedClipDenoise() => updateSelectedClipDenoise(0.0);
  void resetSelectedClipDsp() => updateSelectedClipAudioDsp(const AudioDspConfig());
  void resetSelectedClipTransition() => updateSelectedClipTransition(TransitionType.none);

  /// Ensures no two [TextOverlay] items overlap in time on the same [trackIndex].
  int _resolveNonOverlappingTextTrackIndex(
    VideoProject p, {
    required int preferredTrackIndex,
    required int startTimeMs,
    required int endTimeMs,
    String? excludeId,
  }) {
    var candidate = preferredTrackIndex < 0 ? 0 : preferredTrackIndex;
    while (true) {
      final hasOverlap = p.overlays.any((o) {
        if (excludeId != null && o.id == excludeId) return false;
        if (o.trackIndex != candidate) return false;
        return startTimeMs < o.endTimeMs && endTimeMs > o.startTimeMs;
      });
      if (!hasOverlap) return candidate;
      candidate++;
    }
  }

  // Text Overlay Editing, Moving & Resizing on Timeline + Canvas
  void updateTextOverlay(TextOverlay updated) {
    final p = _currentProject;
    if (p == null) return;
    final safeTrackIdx = _resolveNonOverlappingTextTrackIndex(
      p,
      preferredTrackIndex: updated.trackIndex,
      startTimeMs: updated.startTimeMs,
      endTimeMs: updated.endTimeMs,
      excludeId: updated.id,
    );
    final resolved = updated.trackIndex == safeTrackIdx
        ? updated
        : updated.copyWith(trackIndex: safeTrackIdx);
    final next = p.overlays.map((o) => o.id == resolved.id ? resolved : o).toList();
    _commitProject(p.copyWith(overlays: next));
  }

  void shiftTextOverlay(String id, int deltaMs) {
    final p = _currentProject;
    if (p == null || deltaMs == 0) return;
    const maxTimelineMs = 36000000;
    final next = p.overlays.map((o) {
      if (o.id != id) return o;
      final dur = (o.endTimeMs - o.startTimeMs).clamp(300, maxTimelineMs);
      final nextStart = (o.startTimeMs + deltaMs).clamp(0, maxTimelineMs - dur);
      final nextEnd = nextStart + dur;
      final safeTrackIdx = _resolveNonOverlappingTextTrackIndex(
        p,
        preferredTrackIndex: o.trackIndex,
        startTimeMs: nextStart,
        endTimeMs: nextEnd,
        excludeId: o.id,
      );
      return o.copyWith(
        startTimeMs: nextStart,
        endTimeMs: nextEnd,
        trackIndex: safeTrackIdx,
      );
    }).toList();
    _commitProject(p.copyWith(overlays: next));
  }

  void trimTextOverlay(String id, {int startDeltaMs = 0, int endDeltaMs = 0}) {
    final p = _currentProject;
    if (p == null) return;
    const maxTimelineMs = 36000000;
    final next = p.overlays.map((o) {
      if (o.id != id) return o;
      final nextStart = (o.startTimeMs + startDeltaMs).clamp(0, o.endTimeMs - 300);
      final nextEnd = (o.endTimeMs + endDeltaMs).clamp(nextStart + 300, maxTimelineMs);
      final safeTrackIdx = _resolveNonOverlappingTextTrackIndex(
        p,
        preferredTrackIndex: o.trackIndex,
        startTimeMs: nextStart,
        endTimeMs: nextEnd,
        excludeId: o.id,
      );
      return o.copyWith(
        startTimeMs: nextStart,
        endTimeMs: nextEnd,
        trackIndex: safeTrackIdx,
      );
    }).toList();
    _commitProject(p.copyWith(overlays: next));
  }

  /// Ensures no two items of the same track type (video/audio/image) ever overlap
  /// in time on the same [trackIndex]. If the target slot is free, keeps it;
  /// otherwise moves the item up to the next free higher track.
  int _resolveNonOverlappingTrackIndex(
    VideoProject p, {
    required OverlayTrackType type,
    required int preferredTrackIndex,
    required int startTimeMs,
    required int endTimeMs,
    String? excludeId,
  }) {
    var candidate = preferredTrackIndex < 0 ? 0 : preferredTrackIndex;
    while (true) {
      final hasOverlap = p.overlayTracks.any((t) {
        if (excludeId != null && t.id == excludeId) return false;
        if (t.type != type) return false;
        if (t.trackIndex != candidate) return false;
        return startTimeMs < t.endTimeMs && endTimeMs > t.startTimeMs;
      });
      if (!hasOverlap) return candidate;
      candidate++;
    }
  }

  /// Resolves overlaps across all overlay tracks when opening a saved project.
  VideoProject _normalizeNonOverlappingTracks(VideoProject p) {
    final placed = <OverlayTrackItem>[];
    bool changed = false;
    for (final item in p.overlayTracks) {
      var candidate = item.trackIndex < 0 ? 0 : item.trackIndex;
      while (placed.any((t) =>
          t.type == item.type &&
          t.trackIndex == candidate &&
          item.startTimeMs < t.endTimeMs &&
          item.endTimeMs > t.startTimeMs)) {
        candidate++;
      }
      if (candidate != item.trackIndex) {
        changed = true;
        placed.add(item.copyWith(trackIndex: candidate));
      } else {
        placed.add(item);
      }
    }
    final placedText = <TextOverlay>[];
    bool textChanged = false;
    for (final ov in p.overlays) {
      var candidate = ov.trackIndex < 0 ? 0 : ov.trackIndex;
      while (placedText.any((o) =>
          o.trackIndex == candidate &&
          ov.startTimeMs < o.endTimeMs &&
          ov.endTimeMs > o.startTimeMs)) {
        candidate++;
      }
      if (candidate != ov.trackIndex) {
        textChanged = true;
        placedText.add(ov.copyWith(trackIndex: candidate));
      } else {
        placedText.add(ov);
      }
    }
    if (!changed && !textChanged) return p;
    return p.copyWith(
      overlayTracks: changed ? placed : p.overlayTracks,
      overlays: textChanged ? placedText : p.overlays,
    );
  }

  // Multi-Line Overlay Video / Audio Track Management
  void addOverlayTrack({
    required OverlayTrackType type,
    required String label,
    String sourcePath = '',
  }) {
    final p = _currentProject;
    if (p == null) return;
    final start = _playheadMs;
    final defaultDur = type == OverlayTrackType.audio ? 6000 : 4000;
    final end = (start + defaultDur).clamp(start + 500, p.totalDurationMs);
    final sameTypeCount = p.overlayTracks.where((t) => t.type == type).length;
    final nextIdx = _nextUnusedTrackIndex(p, type);
    final item = OverlayTrackItem(
      id: _uuid.v4(),
      type: type,
      label: label.trim().isEmpty
          ? (type == OverlayTrackType.video
              ? 'Overlay Video ${sameTypeCount + 1}'
              : type == OverlayTrackType.image
                  ? 'Overlay Image ${sameTypeCount + 1}'
                  : 'Audio Track ${sameTypeCount + 1}')
          : label.trim(),
      sourcePath: sourcePath,
      startTimeMs: start,
      endTimeMs: end,
      trackIndex: nextIdx,
    );
    _commitProject(p.copyWith(overlayTracks: [...p.overlayTracks, item]));
  }

  void updateOverlayTrackAdjustments(String id, ColorAdjustments adj) {
    final p = _currentProject;
    if (p == null) return;
    final next = p.overlayTracks.map((t) {
      if (t.id != id || isOverlayTrackLocked(t)) return t;
      return t.copyWith(adjustments: adj);
    }).toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  void updateOverlayTrackAudioEffect(String id, AudioEffectType effect) {
    final p = _currentProject;
    if (p == null) return;
    OverlayTrackItem? changedItem;
    final next = p.overlayTracks.map((t) {
      if (t.id != id || isOverlayTrackLocked(t)) return t;
      changedItem = t.copyWith(audioEffect: effect);
      return changedItem!;
    }).toList();
    if (changedItem != null) {
      WebAudioDspService.apply(
        dsp: changedItem!.audioDsp,
        effectivePitchSemitones: changedItem!.audioDsp.pitchSemitones.abs() > 0.1
            ? changedItem!.audioDsp.pitchSemitones
            : _presetPitchSemitones(effect),
      );
      _commitProject(p.copyWith(overlayTracks: next));
    }
  }

  void updateOverlayTrackAudioDsp(String id, AudioDspConfig dsp) {
    final p = _currentProject;
    if (p == null) return;
    OverlayTrackItem? changedItem;
    final next = p.overlayTracks.map((t) {
      if (t.id != id || isOverlayTrackLocked(t)) return t;
      changedItem = t.copyWith(audioDsp: dsp);
      return changedItem!;
    }).toList();
    if (changedItem != null) {
      WebAudioDspService.apply(
        dsp: dsp,
        effectivePitchSemitones: dsp.pitchSemitones.abs() > 0.1
            ? dsp.pitchSemitones
            : _presetPitchSemitones(changedItem!.audioEffect),
      );
      _commitProject(p.copyWith(overlayTracks: next));
    }
  }

  void updateOverlayTrack(OverlayTrackItem updated) {
    final p = _currentProject;
    if (p == null) return;
    final existingIdx = p.overlayTracks.indexWhere((t) => t.id == updated.id);
    if (existingIdx < 0 || isOverlayTrackLocked(p.overlayTracks[existingIdx])) return;
    final safeTrackIdx = _resolveNonOverlappingTrackIndex(
      p,
      type: updated.type,
      preferredTrackIndex: updated.trackIndex,
      startTimeMs: updated.startTimeMs,
      endTimeMs: updated.endTimeMs,
      excludeId: updated.id,
    );
    final resolved = safeTrackIdx == updated.trackIndex
        ? updated
        : updated.copyWith(trackIndex: safeTrackIdx);
    final next = p.overlayTracks
        .map((t) => t.id == resolved.id ? resolved : t)
        .toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  /// Deletes ONLY the single overlay/audio segment with [id], keeping sibling split segments intact.
  void removeOverlayTrack(String id) {
    final p = _currentProject;
    if (p == null) return;
    final idx = p.overlayTracks.indexWhere((t) => t.id == id);
    if (idx < 0 || isOverlayTrackLocked(p.overlayTracks[idx])) return;
    _overlayThumbnails.remove(id);
    _overlayWaveforms.remove(id);
    if (_selectedOverlayId == id) {
      _selectedOverlayId = null;
    }
    _commitProject(
      p.copyWith(
        overlayTracks: p.overlayTracks.where((t) => t.id != id).toList(),
      ),
    );
  }

  /// Deletes ONLY the currently selected segment (either a single split overlay segment or a T1 clip segment).
  bool deleteSelectedItem() {
    if (_selectedOverlayId != null) {
      final item = selectedOverlayItem;
      if (item == null || isOverlayTrackLocked(item)) return false;
      removeOverlayTrack(item.id);
      return true;
    }
    return deleteSelectedClip();
  }

  void shiftOverlayTrack(String id, int deltaMs) {
    final p = _currentProject;
    if (p == null || deltaMs == 0) return;
    const maxTimelineMs = 36000000;
    bool changed = false;
    final next = p.overlayTracks.map((t) {
      if (t.id != id || isOverlayTrackLocked(t)) return t;
      final dur = (t.endTimeMs - t.startTimeMs).clamp(300, maxTimelineMs);
      final nextStart = (t.startTimeMs + deltaMs).clamp(0, maxTimelineMs - dur);
      if (nextStart == t.startTimeMs) return t;
      changed = true;
      return t.copyWith(startTimeMs: nextStart, endTimeMs: nextStart + dur);
    }).toList();
    if (changed) {
      _commitProject(p.copyWith(overlayTracks: next));
    }
  }

  void trimOverlayTrack(String id, {int startDeltaMs = 0, int endDeltaMs = 0}) {
    final p = _currentProject;
    if (p == null) return;
    _preserveOverlayDurationIds.add(id);
    const maxTimelineMs = 36000000;
    final next = p.overlayTracks.map((t) {
      if (t.id != id || isOverlayTrackLocked(t)) return t;
      final nextStart = (t.startTimeMs + startDeltaMs).clamp(0, t.endTimeMs - 300);
      final nextEnd = (t.endTimeMs + endDeltaMs).clamp(nextStart + 300, maxTimelineMs);
      final appliedStartDelta = nextStart - t.startTimeMs;
      final nextSourceStart = (t.sourceStartMs + appliedStartDelta).clamp(0, 36000000);
      return t.copyWith(
        startTimeMs: nextStart,
        endTimeMs: nextEnd,
        sourceStartMs: nextSourceStart,
      );
    }).toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  // Media Library (import audio/video & drop directly to timeline)
  void addMediaLibraryItem({
    required String name,
    required OverlayTrackType type,
    required String sourcePath,
    int durationMs = 5000,
  }) {
    final p = _currentProject;
    if (p == null) return;
    final item = MediaLibraryItem(
      id: _uuid.v4(),
      name: name.trim().isEmpty
          ? (type == OverlayTrackType.video ? 'Imported Video' : 'Imported Audio')
          : name.trim(),
      type: type,
      sourcePath: sourcePath,
      durationMs: durationMs.clamp(500, 600000),
    );
    _commitProject(p.copyWith(mediaLibrary: [...p.mediaLibrary, item]));
  }

  void removeMediaLibraryItem(String id) {
    final p = _currentProject;
    if (p == null) return;
    _commitProject(
      p.copyWith(
        mediaLibrary: p.mediaLibrary.where((m) => m.id != id).toList(),
      ),
    );
  }

  void insertMediaItemToTimeline(
    MediaLibraryItem item, {
    int? targetTrackIndex,
  }) {
    final p = _currentProject;
    if (p == null) return;
    final start = _playheadMs;
    // Load FULL real length of imported media (never truncate to old timeline length!)
    final end = start + (item.durationMs > 500 ? item.durationMs : 5000);
    final nextIdx = targetTrackIndex ?? _nextUnusedTrackIndex(p, item.type);
    final trackItem = OverlayTrackItem(
      id: _uuid.v4(),
      type: item.type,
      label: item.name,
      sourcePath: item.sourcePath,
      startTimeMs: start,
      endTimeMs: end,
      volume: item.type == OverlayTrackType.audio ? 0.35 : 1.0,
      scale: 1.0,
      xRatio: 0.5,
      yRatio: 0.5,
      trackIndex: nextIdx.clamp(0, 19),
    );
    if (item.type == OverlayTrackType.image &&
        _mediaImageBytes.containsKey(item.sourcePath)) {
      _overlayThumbnails[trackItem.id] = [_mediaImageBytes[item.sourcePath]!];
    }
    _commitProject(p.copyWith(overlayTracks: [...p.overlayTracks, trackItem]));
    unawaited(_loadOverlayMediaPreviews(trackItem.id, trackItem.sourcePath, trackItem.type));
  }

  /// Syncs true duration ONLY for freshly imported full-length tracks using a
  /// placeholder duration. NEVER overwrites cut, split, trimmed, detached, or
  /// T1-demoted clips back to the full source video duration.
  void syncOverlayMediaDuration(String overlayId, int actualDurationMs) {
    final p = _currentProject;
    if (p == null || actualDurationMs <= 500) return;
    bool changed = false;
    final next = p.overlayTracks.map((t) {
      if (t.id != overlayId) return t;
      // Preserve exact cut/trimmed/demoted/detached/split duration
      final isProtected = _preserveOverlayDurationIds.contains(t.id) ||
          t.sourceStartMs > 0 ||
          t.detachedFromClipId != null ||
          t.label.startsWith('From T1');
      if (isProtected) return t;

      final currentDur = t.endTimeMs - t.startTimeMs;
      if ((currentDur - actualDurationMs).abs() < 200) return t;
      // If clip is shorter than source and NOT a fresh placeholder, assume it was intentionally cut/trimmed.
      final looksLikeFreshPlaceholder =
          currentDur == 5000 || currentDur == 8000 || currentDur == 10000;
      if (currentDur < actualDurationMs && !looksLikeFreshPlaceholder) {
        return t;
      }
      changed = true;
      return t.copyWith(endTimeMs: t.startTimeMs + actualDurationMs);
    }).toList();
    if (changed) {
      _currentProject = p.copyWith(overlayTracks: next);
      _storage.saveProject(_currentProject!);
      notifyListeners();
    }
  }

  // Detach / Attach Audio between Video Track (V1) and Audio Track (A1+)
  void detachAudioFromSelectedClip() {
    final p = _currentProject;
    final clip = selectedClip;
    if (p == null || clip == null || clip.isAudioDetached || isTrackLocked(1) || isTrackLocked(99)) return;

    int startMs = 0;
    for (int i = 0; i < _selectedClipIndex; i++) {
      startMs += p.clips[i].effectiveDurationMs;
    }
    final endMs = startMs + clip.effectiveDurationMs;
    final audioTrack = OverlayTrackItem(
      id: _uuid.v4(),
      type: OverlayTrackType.audio,
      label: 'Clip ${_selectedClipIndex + 1} Audio',
      sourcePath: clip.sourcePath,
      startTimeMs: startMs,
      endTimeMs: endMs,
      volume: clip.volume,
      isMuted: clip.isMuted,
      trackIndex: _nextUnusedTrackIndex(p, OverlayTrackType.audio),
      detachedFromClipId: clip.id,
    );

    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[_selectedClipIndex] = clip.copyWith(
      isAudioDetached: true,
    );
    _commitProject(p.copyWith(
      clips: nextClips,
      overlayTracks: [...p.overlayTracks, audioTrack],
    ));
    _overlayWaveforms[audioTrack.id] = List<double>.from(_audioWaveform);
    notifyListeners();
  }

  void attachAudioToSelectedClip() {
    final p = _currentProject;
    final clip = selectedClip;
    if (p == null || clip == null || !clip.isAudioDetached || isTrackLocked(1)) return;

    final removedIds = p.overlayTracks
        .where((t) => t.detachedFromClipId == clip.id)
        .map((t) => t.id)
        .toList();
    for (final id in removedIds) {
      _overlayWaveforms.remove(id);
    }
    final nextOverlays = p.overlayTracks
        .where((t) => t.detachedFromClipId != clip.id)
        .toList();
    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[_selectedClipIndex] = clip.copyWith(
      isAudioDetached: false,
      isMuted: false,
    );
    _commitProject(p.copyWith(clips: nextClips, overlayTracks: nextOverlays));
  }

  // Multi-Track Mixer controls (V1 main + V2/V3/A1/A2 layers)
  void setMainTrackVolume(double volume) {
    final p = _currentProject;
    if (p == null) return;
    final nextClips = p.clips
        .map((c) => c.copyWith(
              volume: volume.clamp(0.0, 2.0),
              isMuted: c.isAudioDetached ? true : volume <= 0.01,
            ))
        .toList();
    _commitProject(p.copyWith(clips: nextClips));
  }

  void toggleMainTrackMute() {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty) return;
    final anyUnmuted = p.clips.any((c) => !c.isMuted && !c.isAudioDetached);
    final nextClips = p.clips
        .map((c) => c.copyWith(isMuted: c.isAudioDetached ? true : anyUnmuted))
        .toList();
    _commitProject(p.copyWith(clips: nextClips));
  }

  void setTrackVolume(OverlayTrackType type, int trackIndex, double volume) {
    final p = _currentProject;
    if (p == null) return;
    final next = p.overlayTracks.map((t) {
      if (t.type != type || t.trackIndex != trackIndex) return t;
      return t.copyWith(
        volume: volume.clamp(0.0, 2.0),
        isMuted: volume <= 0.01,
      );
    }).toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  void toggleTrackMute(OverlayTrackType type, int trackIndex) {
    final p = _currentProject;
    if (p == null) return;
    final matching = p.overlayTracks.where(
      (t) => t.type == type && t.trackIndex == trackIndex,
    );
    final anyUnmuted = matching.any((t) => !t.isMuted);
    final next = p.overlayTracks.map((t) {
      if (t.type != type || t.trackIndex != trackIndex) return t;
      return t.copyWith(isMuted: anyUnmuted);
    }).toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  // Timeline Audio Volume Match / Ducking (balances BGM against main voice)
  void matchBackgroundAudioVolume({double bgmVolume = 0.25, double voiceVolume = 1.0}) {
    final p = _currentProject;
    if (p == null) return;
    final nextClips = p.clips
        .map((c) => c.copyWith(volume: voiceVolume.clamp(0.0, 2.0), isMuted: false))
        .toList();
    final nextOverlays = p.overlayTracks.map((t) {
      if (t.type != OverlayTrackType.audio) return t;
      return t.copyWith(volume: bgmVolume.clamp(0.0, 2.0), isMuted: bgmVolume <= 0.01);
    }).toList();
    _commitProject(p.copyWith(clips: nextClips, overlayTracks: nextOverlays));
  }

  void adjustOverlayVolume(String id, double volume) {
    final p = _currentProject;
    if (p == null) return;
    final next = p.overlayTracks.map((t) {
      if (t.id != id) return t;
      return t.copyWith(volume: volume.clamp(0.0, 2.0), isMuted: volume <= 0.01);
    }).toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  // Overlay Video Match (fit canvas / match selected main clip duration)
  void matchOverlayToCanvas(String id) {
    final p = _currentProject;
    if (p == null) return;
    final next = p.overlayTracks.map((t) {
      if (t.id != id) return t;
      return t.copyWith(scale: 1.0, xRatio: 0.5, yRatio: 0.5, opacity: 1.0);
    }).toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  void matchOverlayToSelectedClip(String id) {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty) return;
    final safeIdx = _selectedClipIndex.clamp(0, p.clips.length - 1);
    int startMs = 0;
    for (int i = 0; i < safeIdx; i++) {
      startMs += p.clips[i].effectiveDurationMs;
    }
    final endMs = startMs + p.clips[safeIdx].effectiveDurationMs;
    final next = p.overlayTracks.map((t) {
      if (t.id != id) return t;
      return t.copyWith(startTimeMs: startMs, endTimeMs: endMs);
    }).toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  // Chroma Key (Green Screen or any selected color -> transparent)
  void updateSelectedClipChromaKey(ChromaKeyConfig chromaKey) {
    final p = _currentProject;
    final clip = selectedClip;
    if (p == null || clip == null) return;
    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[_selectedClipIndex] = clip.copyWith(chromaKey: chromaKey);
    _commitProject(p.copyWith(clips: nextClips));
  }

  void resetSelectedClipChromaKey() =>
      updateSelectedClipChromaKey(const ChromaKeyConfig());

  void updateOverlayChromaKey(String id, ChromaKeyConfig chromaKey) {
    final p = _currentProject;
    if (p == null) return;
    final next = p.overlayTracks
        .map((t) => t.id == id ? t.copyWith(chromaKey: chromaKey) : t)
        .toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  // Keyframing for Overlay Video Position / Scale / Opacity
  void addKeyframeToOverlayAtPlayhead(String id) {
    final p = _currentProject;
    if (p == null) return;
    final next = p.overlayTracks.map((t) {
      if (t.id != id) return t;
      final clampedTime = _playheadMs.clamp(t.startTimeMs, t.endTimeMs);
      final filtered = t.keyframes
          .where((k) => (k.timeMs - clampedTime).abs() > 80)
          .toList();
      filtered.add(KeyframePoint(
        timeMs: clampedTime,
        xRatio: t.xRatio,
        yRatio: t.yRatio,
        scale: t.scale,
        opacity: t.opacity,
      ));
      filtered.sort((a, b) => a.timeMs.compareTo(b.timeMs));
      return t.copyWith(keyframes: filtered);
    }).toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  void clearOverlayKeyframes(String id) {
    final p = _currentProject;
    if (p == null) return;
    final next = p.overlayTracks
        .map((t) => t.id == id ? t.copyWith(keyframes: const []) : t)
        .toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  // Detach / Attach Audio on T2+ overlay video tracks
  void detachAudioFromOverlay(String overlayId) {
    final p = _currentProject;
    if (p == null) return;
    final idx = p.overlayTracks.indexWhere((t) => t.id == overlayId);
    if (idx < 0) return;
    final ov = p.overlayTracks[idx];
    if (ov.type != OverlayTrackType.video || ov.isAudioDetached) return;

    final nextAudioIdx = _nextUnusedTrackIndex(p, OverlayTrackType.audio);

    final audioItem = OverlayTrackItem(
      id: _uuid.v4(),
      type: OverlayTrackType.audio,
      label: '${ov.label} Audio',
      sourcePath: ov.sourcePath,
      startTimeMs: ov.startTimeMs,
      endTimeMs: ov.endTimeMs,
      volume: ov.volume,
      isMuted: ov.isMuted,
      trackIndex: nextAudioIdx,
      detachedFromClipId: ov.id,
    );

    final next = List<OverlayTrackItem>.from(p.overlayTracks);
    next[idx] = ov.copyWith(isAudioDetached: true);
    next.add(audioItem);
    if (_overlayWaveforms.containsKey(ov.id)) {
      _overlayWaveforms[audioItem.id] = List<double>.from(_overlayWaveforms[ov.id]!);
    }
    _commitProject(p.copyWith(overlayTracks: next));
  }

  void attachAudioToOverlay(String overlayId) {
    final p = _currentProject;
    if (p == null) return;
    final idx = p.overlayTracks.indexWhere((t) => t.id == overlayId);
    if (idx < 0) return;
    final ov = p.overlayTracks[idx];
    if (!ov.isAudioDetached) return;

    final removedIds = p.overlayTracks
        .where((t) => t.detachedFromClipId == ov.id)
        .map((t) => t.id)
        .toList();
    for (final id in removedIds) {
      _overlayWaveforms.remove(id);
    }
    final next = p.overlayTracks
        .where((t) => t.detachedFromClipId != ov.id)
        .map((t) => t.id == ov.id ? t.copyWith(isAudioDetached: false, isMuted: false) : t)
        .toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  // Drag-and-drop vertical track layer swap (T2..T7)
  void swapTrackLayers(int fromTrackIndex, int toTrackIndex) {
    final p = _currentProject;
    if (p == null || fromTrackIndex == toTrackIndex) return;
    if (isTrackLocked(fromTrackIndex + 2) || isTrackLocked(toTrackIndex + 2)) return;
    final next = p.overlayTracks.map((t) {
      if (t.type == OverlayTrackType.audio) return t;
      if (t.trackIndex == fromTrackIndex) {
        return t.copyWith(trackIndex: toTrackIndex.clamp(0, 19));
      }
      if (t.trackIndex == toTrackIndex) {
        return t.copyWith(trackIndex: fromTrackIndex.clamp(0, 19));
      }
      return t;
    }).toList();
    _commitProject(p.copyWith(overlayTracks: next));
  }

  /// Returns true only if [targetTrackIndex] has NO overlapping item of the same [type].
  bool isOverlayTrackSlotFree(
    VideoProject p, {
    required OverlayTrackType type,
    required int targetTrackIndex,
    required int startTimeMs,
    required int endTimeMs,
    String? excludeId,
  }) {
    if (targetTrackIndex < 0 || targetTrackIndex > 19) return false;
    return !p.overlayTracks.any((t) {
      if (excludeId != null && t.id == excludeId) return false;
      if (t.type != type) return false;
      if (t.trackIndex != targetTrackIndex) return false;
      return startTimeMs < t.endTimeMs && endTimeMs > t.startTimeMs;
    });
  }

  /// Returns true only if [targetTrackIndex] has NO overlapping [TextOverlay].
  bool isTextTrackSlotFree(
    VideoProject p, {
    required int targetTrackIndex,
    required int startTimeMs,
    required int endTimeMs,
    String? excludeId,
  }) {
    if (targetTrackIndex < 0 || targetTrackIndex > 19) return false;
    return !p.overlays.any((o) {
      if (excludeId != null && o.id == excludeId) return false;
      if (o.trackIndex != targetTrackIndex) return false;
      return startTimeMs < o.endTimeMs && endTimeMs > o.startTimeMs;
    });
  }

  /// Moves a video/image/audio overlay item to [targetTrackIndex].
  /// If overlapping item(s) exist at that same time on [targetTrackIndex],
  /// SWAPS their track placement cleanly instead of blocking.
  bool moveOverlayTrackToTrack(String id, int targetTrackIndex) {
    final p = _currentProject;
    if (p == null) return false;
    final idx = p.overlayTracks.indexWhere((t) => t.id == id);
    if (idx < 0) return false;
    final item = p.overlayTracks[idx];
    if (isOverlayTrackLocked(item)) return false;
    final clamped = targetTrackIndex.clamp(0, 19);
    if (clamped == item.trackIndex) return false;
    if (isTrackLocked(item.type == OverlayTrackType.audio ? 100 + clamped : clamped + 2)) {
      return false;
    }
    final oldTrack = item.trackIndex;
    final next = p.overlayTracks.map((t) {
      if (t.id == item.id) {
        return t.copyWith(trackIndex: clamped);
      }
      if (t.type == item.type &&
          t.trackIndex == clamped &&
          item.startTimeMs < t.endTimeMs &&
          item.endTimeMs > t.startTimeMs) {
        return t.copyWith(trackIndex: oldTrack);
      }
      return t;
    }).toList();
    _commitProject(p.copyWith(overlayTracks: next));
    return true;
  }

  /// Moves a video/image/audio overlay item to [targetTrackIndex] at [targetStartTimeMs].
  /// Moves smoothly into free space, OR swaps track placement with overlapping item(s).
  bool moveOverlayTrackToTrackAndTime(
    String id,
    int targetTrackIndex,
    int targetStartTimeMs,
  ) {
    final p = _currentProject;
    if (p == null) return false;
    final idx = p.overlayTracks.indexWhere((t) => t.id == id);
    if (idx < 0) return false;
    final item = p.overlayTracks[idx];
    if (isOverlayTrackLocked(item)) return false;
    final clampedTrack = targetTrackIndex.clamp(0, 19);
    if (isTrackLocked(item.type == OverlayTrackType.audio ? 100 + clampedTrack : clampedTrack + 2)) {
      return false;
    }
    const maxTimelineMs = 36000000;
    final dur = (item.endTimeMs - item.startTimeMs).clamp(300, maxTimelineMs);
    final nextStart = targetStartTimeMs.clamp(0, maxTimelineMs - dur);
    final nextEnd = nextStart + dur;
    if (clampedTrack == item.trackIndex && nextStart == item.startTimeMs) return false;
    final oldTrack = item.trackIndex;
    final next = p.overlayTracks.map((t) {
      if (t.id == item.id) {
        return t.copyWith(
          trackIndex: clampedTrack,
          startTimeMs: nextStart,
          endTimeMs: nextEnd,
        );
      }
      if (clampedTrack != oldTrack &&
          t.type == item.type &&
          t.trackIndex == clampedTrack &&
          nextStart < t.endTimeMs &&
          nextEnd > t.startTimeMs) {
        return t.copyWith(trackIndex: oldTrack);
      }
      return t;
    }).toList();
    _commitProject(p.copyWith(overlayTracks: next));
    return true;
  }

  /// Moves a text overlay to [targetTrackIndex] at [targetStartTimeMs].
  /// Moves smoothly into free space, OR swaps track placement with overlapping text(s).
  bool moveTextOverlayToTrackAndTime(
    String id,
    int targetTrackIndex,
    int targetStartTimeMs,
  ) {
    final p = _currentProject;
    if (p == null) return false;
    final idx = p.overlays.indexWhere((o) => o.id == id);
    if (idx < 0) return false;
    final item = p.overlays[idx];
    final clampedTrack = targetTrackIndex.clamp(0, 19);
    const maxTimelineMs = 36000000;
    final dur = (item.endTimeMs - item.startTimeMs).clamp(300, maxTimelineMs);
    final nextStart = targetStartTimeMs.clamp(0, maxTimelineMs - dur);
    final nextEnd = nextStart + dur;
    if (clampedTrack == item.trackIndex && nextStart == item.startTimeMs) return false;
    final oldTrack = item.trackIndex;
    final next = p.overlays.map((o) {
      if (o.id == item.id) {
        return o.copyWith(
          trackIndex: clampedTrack,
          startTimeMs: nextStart,
          endTimeMs: nextEnd,
        );
      }
      if (clampedTrack != oldTrack &&
          o.trackIndex == clampedTrack &&
          nextStart < o.endTimeMs &&
          nextEnd > o.startTimeMs) {
        return o.copyWith(trackIndex: oldTrack);
      }
      return o;
    }).toList();
    _commitProject(p.copyWith(overlays: next));
    return true;
  }

  bool moveOverlayTrackByDelta(String id, int trackDelta) {
    final p = _currentProject;
    if (p == null || trackDelta == 0) return false;
    final idx = p.overlayTracks.indexWhere((t) => t.id == id);
    if (idx < 0) return false;
    final item = p.overlayTracks[idx];
    return moveOverlayTrackToTrack(id, item.trackIndex + trackDelta);
  }

  /// Moves a text overlay to [targetTrackIndex], swapping placement if occupied.
  bool moveTextOverlayToTrack(String id, int targetTrackIndex) {
    final p = _currentProject;
    if (p == null) return false;
    final idx = p.overlays.indexWhere((o) => o.id == id);
    if (idx < 0) return false;
    final item = p.overlays[idx];
    final clamped = targetTrackIndex.clamp(0, 19);
    if (clamped == item.trackIndex) return false;
    final oldTrack = item.trackIndex;
    final next = p.overlays.map((o) {
      if (o.id == item.id) {
        return o.copyWith(trackIndex: clamped);
      }
      if (o.trackIndex == clamped &&
          item.startTimeMs < o.endTimeMs &&
          item.endTimeMs > o.startTimeMs) {
        return o.copyWith(trackIndex: oldTrack);
      }
      return o;
    }).toList();
    _commitProject(p.copyWith(overlays: next));
    return true;
  }

  bool moveTextOverlayByDelta(String id, int trackDelta) {
    final p = _currentProject;
    if (p == null || trackDelta == 0) return false;
    final idx = p.overlays.indexWhere((o) => o.id == id);
    if (idx < 0) return false;
    return moveTextOverlayToTrack(id, p.overlays[idx].trackIndex + trackDelta);
  }

  // Reorder track layer stacking (moves ONLY when the destination track slot is free)
  bool moveTrackLayerUp(String id) => moveOverlayTrackByDelta(id, 1);

  bool moveTrackLayerDown(String id) => moveOverlayTrackByDelta(id, -1);

  /// Moves a video/image overlay item from T2+ straight into Main Track T1:
  /// - position == 'start'    : inserts at the very beginning of T1
  /// - position == 'playhead' : splits the T1 clip under playhead & inserts inside
  /// - position == 'end'      : appends at the very end of T1
  bool promoteOverlayToMainTrack(String overlayId, {String position = 'playhead'}) {
    final p = _currentProject;
    if (p == null) return false;
    final idx = p.overlayTracks.indexWhere((t) => t.id == overlayId);
    if (idx < 0) return false;
    final ov = p.overlayTracks[idx];
    if (ov.type == OverlayTrackType.audio || ov.sourcePath.trim().isEmpty) return false;
    if (isOverlayTrackLocked(ov) || isTrackLocked(1)) return false;

    final dur = (ov.endTimeMs - ov.startTimeMs).clamp(500, 36000000);
    final newClip = VideoClip(
      id: _uuid.v4(),
      sourcePath: ov.sourcePath,
      sourceDurationMs: ov.sourceStartMs + dur,
      trimStartMs: ov.sourceStartMs,
      trimEndMs: ov.sourceStartMs + dur,
      volume: ov.volume,
      isMuted: ov.isMuted,
      adjustments: ov.adjustments,
      audioEffect: ov.audioEffect,
      audioDsp: ov.audioDsp,
      denoiseStrength: ov.denoiseStrength,
      chromaKey: ov.chromaKey,
      isAudioDetached: ov.isAudioDetached,
    );

    final nextClips = List<VideoClip>.from(p.clips);
    if (position == 'start') {
      nextClips.insert(0, newClip);
    } else if (position == 'end' || nextClips.isEmpty) {
      nextClips.add(newClip);
    } else {
      // Split-insert right inside the clip at playhead
      int cursor = 0;
      int insertAt = nextClips.length;
      for (int i = 0; i < nextClips.length; i++) {
        final c = nextClips[i];
        final cDur = c.effectiveDurationMs;
        if (_playheadMs <= cursor + 120) {
          insertAt = i;
          break;
        }
        if (_playheadMs >= cursor + cDur - 120) {
          insertAt = i + 1;
          cursor += cDur;
          continue;
        }
        if (_playheadMs > cursor && _playheadMs < cursor + cDur) {
          final offsetInClip = ((_playheadMs - cursor) * c.speed).round();
          final splitPoint = (c.trimStartMs + offsetInClip)
              .clamp(c.trimStartMs + 250, c.trimEndMs - 250);
          final left = c.copyWith(trimEndMs: splitPoint);
          final right = c.copyWith(id: _uuid.v4(), trimStartMs: splitPoint);
          nextClips.removeAt(i);
          nextClips.insert(i, right);
          nextClips.insert(i, newClip);
          nextClips.insert(i, left);
          insertAt = -1;
          break;
        }
        cursor += cDur;
      }
      if (insertAt >= 0) {
        nextClips.insert(insertAt.clamp(0, nextClips.length), newClip);
      }
    }

    // Preserve the promoted clip's real extracted frames for T1 rendering!
    final ovThumbs = _overlayThumbnails[overlayId];
    if (ovThumbs != null && ovThumbs.isNotEmpty) {
      _sourceThumbnails[ov.sourcePath] = ovThumbs;
    } else if (_thumbnails.isNotEmpty && p.clips.isNotEmpty) {
      _sourceThumbnails.putIfAbsent(p.clips.first.sourcePath, () => _thumbnails);
    }
    final nextOverlays = List<OverlayTrackItem>.from(p.overlayTracks)..removeAt(idx);
    _selectedOverlayId = null;
    _commitProject(p.copyWith(clips: nextClips, overlayTracks: nextOverlays));
    return true;
  }

  /// Moves a Main Track (T1) clip earlier (left) by swapping order with the previous clip.
  bool moveMainClipEarlier(int clipIndex) {
    final p = _currentProject;
    if (p == null || p.clips.length <= 1 || isTrackLocked(1)) return false;
    if (clipIndex <= 0 || clipIndex >= p.clips.length) return false;
    final nextClips = List<VideoClip>.from(p.clips);
    final tmp = nextClips[clipIndex - 1];
    nextClips[clipIndex - 1] = nextClips[clipIndex];
    nextClips[clipIndex] = tmp;
    _selectedClipIndex = clipIndex - 1;
    _commitProject(p.copyWith(clips: nextClips));
    return true;
  }

  /// Moves a Main Track (T1) clip later (right) by swapping order with the next clip.
  bool moveMainClipLater(int clipIndex) {
    final p = _currentProject;
    if (p == null || p.clips.length <= 1 || isTrackLocked(1)) return false;
    if (clipIndex < 0 || clipIndex >= p.clips.length - 1) return false;
    final nextClips = List<VideoClip>.from(p.clips);
    final tmp = nextClips[clipIndex + 1];
    nextClips[clipIndex + 1] = nextClips[clipIndex];
    nextClips[clipIndex] = tmp;
    _selectedClipIndex = clipIndex + 1;
    _commitProject(p.copyWith(clips: nextClips));
    return true;
  }

  /// Swaps an overlay clip (video/image/audio) earlier or later with its neighbor
  /// on the exact SAME track, preserving each clip's own duration with zero overlap.
  bool swapOverlayWithNeighbor(String overlayId, {required bool moveEarlier}) {
    final p = _currentProject;
    if (p == null) return false;
    final idx = p.overlayTracks.indexWhere((t) => t.id == overlayId);
    if (idx < 0) return false;
    final item = p.overlayTracks[idx];
    if (isOverlayTrackLocked(item)) return false;

    final siblings = p.overlayTracks
        .where((t) => t.type == item.type && t.trackIndex == item.trackIndex)
        .toList()
      ..sort((a, b) => a.startTimeMs.compareTo(b.startTimeMs));

    final pos = siblings.indexWhere((t) => t.id == item.id);
    final neighborPos = moveEarlier ? pos - 1 : pos + 1;
    if (pos < 0 || neighborPos < 0 || neighborPos >= siblings.length) return false;

    final left = moveEarlier ? siblings[neighborPos] : siblings[pos];
    final right = moveEarlier ? siblings[pos] : siblings[neighborPos];
    final leftDur = (left.endTimeMs - left.startTimeMs).clamp(300, 36000000);
    final rightDur = (right.endTimeMs - right.startTimeMs).clamp(300, 36000000);
    final anchorStart = left.startTimeMs;
    final gap = (right.startTimeMs - left.endTimeMs).clamp(0, 36000000);

    // Swap their order in time cleanly while keeping any gap intact
    final newRightStart = anchorStart;
    final newRightEnd = newRightStart + rightDur;
    final newLeftStart = newRightEnd + gap;
    final newLeftEnd = newLeftStart + leftDur;

    final next = p.overlayTracks.map((t) {
      if (t.id == right.id) {
        return t.copyWith(startTimeMs: newRightStart, endTimeMs: newRightEnd);
      }
      if (t.id == left.id) {
        return t.copyWith(startTimeMs: newLeftStart, endTimeMs: newLeftEnd);
      }
      return t;
    }).toList();
    _commitProject(p.copyWith(overlayTracks: next));
    return true;
  }

  /// Swaps a TextOverlay earlier or later with its neighbor on the exact SAME text track.
  bool swapTextWithNeighbor(String overlayId, {required bool moveEarlier}) {
    final p = _currentProject;
    if (p == null) return false;
    final idx = p.overlays.indexWhere((o) => o.id == overlayId);
    if (idx < 0) return false;
    final item = p.overlays[idx];

    final siblings = p.overlays
        .where((o) => o.trackIndex == item.trackIndex)
        .toList()
      ..sort((a, b) => a.startTimeMs.compareTo(b.startTimeMs));

    final pos = siblings.indexWhere((o) => o.id == item.id);
    final neighborPos = moveEarlier ? pos - 1 : pos + 1;
    if (pos < 0 || neighborPos < 0 || neighborPos >= siblings.length) return false;

    final left = moveEarlier ? siblings[neighborPos] : siblings[pos];
    final right = moveEarlier ? siblings[pos] : siblings[neighborPos];
    final leftDur = (left.endTimeMs - left.startTimeMs).clamp(300, 36000000);
    final rightDur = (right.endTimeMs - right.startTimeMs).clamp(300, 36000000);
    final anchorStart = left.startTimeMs;
    final gap = (right.startTimeMs - left.endTimeMs).clamp(0, 36000000);

    final newRightStart = anchorStart;
    final newRightEnd = newRightStart + rightDur;
    final newLeftStart = newRightEnd + gap;
    final newLeftEnd = newLeftStart + leftDur;

    final next = p.overlays.map((o) {
      if (o.id == right.id) {
        return o.copyWith(startTimeMs: newRightStart, endTimeMs: newRightEnd);
      }
      if (o.id == left.id) {
        return o.copyWith(startTimeMs: newLeftStart, endTimeMs: newLeftEnd);
      }
      return o;
    }).toList();
    _commitProject(p.copyWith(overlays: next));
    return true;
  }

  /// Inserts ANY imported MediaLibraryItem (video/image) directly into Main Track (T1)
  /// at 'start', 'playhead' (split-ripple insert inside the clip seam), or 'end'.
  /// Extracts & caches real thumbnail frames for the new sourcePath immediately.
  Future<void> insertMediaIntoMainTrack(
    MediaLibraryItem item, {
    required String position,
  }) async {
    final p = _currentProject;
    if (p == null || item.type == OverlayTrackType.audio || item.sourcePath.trim().isEmpty) return;
    if (isTrackLocked(1)) return;

    int dur = item.durationMs > 500 ? item.durationMs : 5000;
    try {
      final meta = await _engine.getMediaMetadata(item.sourcePath);
      if (meta.durationMs > 500) dur = meta.durationMs;
    } catch (_) {}

    final newClip = VideoClip(
      id: _uuid.v4(),
      sourcePath: item.sourcePath,
      sourceDurationMs: dur,
      trimStartMs: 0,
      trimEndMs: dur,
      volume: 1.0,
    );

    final nextClips = List<VideoClip>.from(p.clips);
    if (position == 'start') {
      nextClips.insert(0, newClip);
      _selectedClipIndex = 0;
    } else if (position == 'end' || nextClips.isEmpty) {
      nextClips.add(newClip);
      _selectedClipIndex = nextClips.length - 1;
    } else {
      int cursor = 0;
      int insertAt = nextClips.length;
      for (int i = 0; i < nextClips.length; i++) {
        final c = nextClips[i];
        final cDur = c.effectiveDurationMs;
        if (_playheadMs <= cursor + 120) {
          insertAt = i;
          break;
        }
        if (_playheadMs >= cursor + cDur - 120) {
          insertAt = i + 1;
          cursor += cDur;
          continue;
        }
        if (_playheadMs > cursor && _playheadMs < cursor + cDur) {
          final offsetInClip = ((_playheadMs - cursor) * c.speed).round();
          final splitPoint = (c.trimStartMs + offsetInClip)
              .clamp(c.trimStartMs + 250, c.trimEndMs - 250);
          final left = c.copyWith(trimEndMs: splitPoint);
          final right = c.copyWith(id: _uuid.v4(), trimStartMs: splitPoint);
          nextClips.removeAt(i);
          nextClips.insert(i, right);
          nextClips.insert(i, newClip);
          nextClips.insert(i, left);
          _selectedClipIndex = i + 1;
          insertAt = -1;
          break;
        }
        cursor += cDur;
      }
      if (insertAt >= 0) {
        final safeIdx = insertAt.clamp(0, nextClips.length);
        nextClips.insert(safeIdx, newClip);
        _selectedClipIndex = safeIdx;
      }
    }

    _commitProject(p.copyWith(clips: nextClips));

    // Extract & cache this new clip's own real frames into _sourceThumbnails!
    if (!_sourceThumbnails.containsKey(item.sourcePath)) {
      try {
        final frames = await _engine.generateThumbnails(path: item.sourcePath, count: 10);
        if (frames.isNotEmpty) {
          _sourceThumbnails[item.sourcePath] = frames;
          notifyListeners();
        }
      } catch (_) {}
    }
  }

  /// Inserts ANY imported MediaLibraryItem onto a chosen overlay/audio track
  /// at 'start' (0ms), 'playhead', or 'end' (after existing clips on that track).
  void insertMediaItemAtPosition(
    MediaLibraryItem item, {
    required String position,
    int? targetTrackIndex,
  }) {
    final p = _currentProject;
    if (p == null) return;
    final dur = item.durationMs > 500 ? item.durationMs : 4000;
    final preferredTrack = targetTrackIndex ?? _nextUnusedTrackIndex(p, item.type);

    int startMs;
    if (position == 'start') {
      startMs = 0;
    } else if (position == 'end') {
      final sameTrack = p.overlayTracks
          .where((t) => t.type == item.type && t.trackIndex == preferredTrack);
      int lastEnd = p.totalDurationMs;
      for (final t in sameTrack) {
        if (t.endTimeMs > lastEnd) lastEnd = t.endTimeMs;
      }
      startMs = lastEnd;
    } else {
      startMs = _playheadMs;
    }
    final endMs = startMs + dur;

    final safeTrackIdx = _resolveNonOverlappingTrackIndex(
      p,
      type: item.type,
      preferredTrackIndex: preferredTrack,
      startTimeMs: startMs,
      endTimeMs: endMs,
    );

    final trackItem = OverlayTrackItem(
      id: _uuid.v4(),
      type: item.type,
      label: item.name,
      sourcePath: item.sourcePath,
      startTimeMs: startMs,
      endTimeMs: endMs,
      trackIndex: safeTrackIdx,
      volume: item.type == OverlayTrackType.audio ? 0.35 : 1.0,
    );
    _commitProject(p.copyWith(overlayTracks: [...p.overlayTracks, trackItem]));
    if (item.sourcePath.isNotEmpty) {
      unawaited(_loadOverlayMediaPreviews(trackItem.id, item.sourcePath, item.type));
    }
  }

  /// Lifts a clip off Main Track T1 up onto a target overlay track (0=T2, 1=T3, ...).
  /// Returns the actual non-overlapping track index used, or null if blocked.
  int? demoteMainClipToTrack(int clipIndex, {int preferredTrackIndex = 0}) {
    final p = _currentProject;
    if (p == null || p.clips.length <= 1) return null;
    if (clipIndex < 0 || clipIndex >= p.clips.length || isTrackLocked(1)) return null;
    final clip = p.clips[clipIndex];
    int startMs = 0;
    for (int i = 0; i < clipIndex; i++) {
      startMs += p.clips[i].effectiveDurationMs;
    }
    final endMs = startMs + clip.effectiveDurationMs;
    final clampedPref = preferredTrackIndex < 0 ? 0 : preferredTrackIndex;
    final safeTrackIdx = _resolveNonOverlappingTrackIndex(
      p,
      type: OverlayTrackType.video,
      preferredTrackIndex: clampedPref,
      startTimeMs: startMs,
      endTimeMs: endMs,
    );
    final cutDurMs = clip.effectiveDurationMs;
    final labelSec = (cutDurMs / 1000.0).toStringAsFixed(1);
    final newOv = OverlayTrackItem(
      id: _uuid.v4(),
      type: OverlayTrackType.video,
      label: 'From T1 (${labelSec}s)',
      sourcePath: clip.sourcePath,
      startTimeMs: startMs,
      endTimeMs: endMs,
      sourceStartMs: clip.trimStartMs,
      trackIndex: safeTrackIdx,
      volume: clip.volume,
      isMuted: clip.isMuted,
      chromaKey: clip.chromaKey,
      adjustments: clip.adjustments,
      audioEffect: clip.audioEffect,
      audioDsp: clip.audioDsp,
      denoiseStrength: clip.denoiseStrength,
      isAudioDetached: clip.isAudioDetached,
    );

    // Slice exact thumbnail frames for this cut range [trimStartMs, trimEndMs]
    final srcThumbs = _sourceThumbnails[clip.sourcePath] ?? _thumbnails;
    bool hasSlicedThumbs = false;
    if (srcThumbs.isNotEmpty && clip.sourceDurationMs > 0) {
      final startIdx = ((clip.trimStartMs / clip.sourceDurationMs) * srcThumbs.length)
          .floor()
          .clamp(0, srcThumbs.length - 1);
      final endIdx = ((clip.trimEndMs / clip.sourceDurationMs) * srcThumbs.length)
          .ceil()
          .clamp(startIdx + 1, srcThumbs.length);
      _overlayThumbnails[newOv.id] = srcThumbs.sublist(startIdx, endIdx);
      hasSlicedThumbs = true;
    }

    final nextClips = List<VideoClip>.from(p.clips)..removeAt(clipIndex);
    _selectedClipIndex = _selectedClipIndex.clamp(0, nextClips.length - 1);
    _preserveOverlayDurationIds.add(newOv.id);
    _selectedOverlayId = newOv.id;
    _commitProject(p.copyWith(
      clips: nextClips,
      overlayTracks: [...p.overlayTracks, newOv],
    ));
    if (clip.sourcePath.isNotEmpty && !hasSlicedThumbs) {
      unawaited(_loadOverlayMediaPreviews(newOv.id, clip.sourcePath, OverlayTrackType.video));
    }
    return safeTrackIdx;
  }

  /// Lifts a clip off Main Track T1 up onto the next free overlay track (T2+).
  bool demoteMainClipToOverlay(int clipIndex, {int preferredTrackIndex = 0}) {
    return demoteMainClipToTrack(clipIndex, preferredTrackIndex: preferredTrackIndex) != null;
  }

  /// Swaps / flips a Main Track (T1) clip directly with a visual overlay clip (T2+),
  /// exchanging their positions and preserving both clips' exact cut durations and frames.
  bool swapMainClipWithOverlay(int clipIndex, String overlayId) {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty) return false;
    if (clipIndex < 0 || clipIndex >= p.clips.length) return false;
    final ovIdx = p.overlayTracks.indexWhere((t) => t.id == overlayId);
    if (ovIdx < 0) return false;
    final ov = p.overlayTracks[ovIdx];
    if (ov.type == OverlayTrackType.audio || ov.sourcePath.trim().isEmpty) return false;
    if (isTrackLocked(1) || isOverlayTrackLocked(ov)) return false;

    final clip = p.clips[clipIndex];
    final ovDur = (ov.endTimeMs - ov.startTimeMs).clamp(500, 36000000);
    final newMainClip = VideoClip(
      id: _uuid.v4(),
      sourcePath: ov.sourcePath,
      sourceDurationMs: ov.sourceStartMs + ovDur,
      trimStartMs: ov.sourceStartMs,
      trimEndMs: ov.sourceStartMs + ovDur,
      volume: ov.volume,
      isMuted: ov.isMuted,
      adjustments: ov.adjustments,
      audioEffect: ov.audioEffect,
      audioDsp: ov.audioDsp,
      denoiseStrength: ov.denoiseStrength,
      chromaKey: ov.chromaKey,
      isAudioDetached: ov.isAudioDetached,
    );

    final clipDur = clip.effectiveDurationMs;
    final newOvStart = ov.startTimeMs;
    final newOvEnd = newOvStart + clipDur;
    final newOverlay = ov.copyWith(
      label: 'From T1 (${(clipDur / 1000.0).toStringAsFixed(1)}s)',
      sourcePath: clip.sourcePath,
      startTimeMs: newOvStart,
      endTimeMs: newOvEnd,
      sourceStartMs: clip.trimStartMs,
      volume: clip.volume,
      isMuted: clip.isMuted,
      chromaKey: clip.chromaKey,
      isAudioDetached: clip.isAudioDetached,
    );

    // Swap cached thumbnail frames cleanly
    final oldOvThumbs = _overlayThumbnails[ov.id];
    if (oldOvThumbs != null && oldOvThumbs.isNotEmpty) {
      _sourceThumbnails[ov.sourcePath] = oldOvThumbs;
    }
    final srcThumbs = _sourceThumbnails[clip.sourcePath] ?? _thumbnails;
    if (srcThumbs.isNotEmpty && clip.sourceDurationMs > 0) {
      final startIdx = ((clip.trimStartMs / clip.sourceDurationMs) * srcThumbs.length)
          .floor()
          .clamp(0, srcThumbs.length - 1);
      final endIdx = ((clip.trimEndMs / clip.sourceDurationMs) * srcThumbs.length)
          .ceil()
          .clamp(startIdx + 1, srcThumbs.length);
      _overlayThumbnails[newOverlay.id] = srcThumbs.sublist(startIdx, endIdx);
    }

    final nextClips = List<VideoClip>.from(p.clips);
    nextClips[clipIndex] = newMainClip;
    final nextOverlays = List<OverlayTrackItem>.from(p.overlayTracks);
    nextOverlays[ovIdx] = newOverlay;

    _preserveOverlayDurationIds.add(newOverlay.id);
    _selectedClipIndex = clipIndex;
    _selectedOverlayId = newOverlay.id;
    _commitProject(p.copyWith(clips: nextClips, overlayTracks: nextOverlays));
    return true;
  }

  /// Flips the selected T1 clip with a visual clip on target overlay track (0=T2, 1=T3, ...).
  /// Prefers a clip overlapping the selected T1 clip's time range; falls back to the first clip on that track.
  bool swapMainTrackWithOverlayTrack(int clipIndex, int overlayTrackIndex) {
    final p = _currentProject;
    if (p == null || p.clips.isEmpty) return false;
    if (clipIndex < 0 || clipIndex >= p.clips.length) return false;
    int startMs = 0;
    for (int i = 0; i < clipIndex; i++) {
      startMs += p.clips[i].effectiveDurationMs;
    }
    final endMs = startMs + p.clips[clipIndex].effectiveDurationMs;

    final candidates = p.overlayTracks
        .where((t) =>
            (t.type == OverlayTrackType.video || t.type == OverlayTrackType.image) &&
            t.trackIndex == overlayTrackIndex)
        .toList();
    if (candidates.isEmpty) return false;

    final overlapping = candidates.where(
      (t) => startMs < t.endTimeMs && endMs > t.startTimeMs,
    );
    final chosen = overlapping.isNotEmpty ? overlapping.first : candidates.first;
    return swapMainClipWithOverlay(clipIndex, chosen.id);
  }

  // Timeline Marker Points
  void addMarkerAtPlayhead() {
    final p = _currentProject;
    if (p == null) return;
    // Toggle off if already near playhead (within 150ms)
    final existingIdx = p.markersMs.indexWhere((m) => (m - _playheadMs).abs() < 150);
    if (existingIdx >= 0) {
      final next = List<int>.from(p.markersMs)..removeAt(existingIdx);
      _commitProject(p.copyWith(markersMs: next));
      return;
    }
    final next = List<int>.from(p.markersMs)..add(_playheadMs)..sort();
    _commitProject(p.copyWith(markersMs: next));
  }

  void removeMarkerAt(int markerMs) {
    final p = _currentProject;
    if (p == null) return;
    final next = p.markersMs.where((m) => m != markerMs).toList();
    _commitProject(p.copyWith(markersMs: next));
  }

  void clearMarkers() {
    final p = _currentProject;
    if (p == null || p.markersMs.isEmpty) return;
    _commitProject(p.copyWith(markersMs: const []));
  }

  void removeTextOverlay(String overlayId) {
    final p = _currentProject;
    if (p == null) return;
    _commitProject(
      p.copyWith(
        overlays: p.overlays.where((o) => o.id != overlayId).toList(),
      ),
    );
  }

  Future<void> deleteSavedProject(String projectId) async {
    await _storage.deleteProject(projectId);
    _savedProjects = await _storage.loadProjects();
    notifyListeners();
  }

  // Export configuration
  void selectExportPreset(ExportPreset preset) {
    _selectedPreset = preset;
    notifyListeners();
  }

  void selectExportFps(int fps) {
    _selectedFps = fps;
    notifyListeners();
  }

  void selectExportCodec(VideoCodec codec) {
    _selectedCodec = codec;
    notifyListeners();
  }

  void selectExportQuality(ExportQualityProfile quality) {
    _selectedQuality = quality;
    notifyListeners();
  }

  void setOptimizeFileSize(bool enabled) {
    _optimizeFileSize = enabled;
    notifyListeners();
  }

  void setAutoSaveToGallery(bool enabled) {
    _autoSaveToGallery = enabled;
    notifyListeners();
  }

  Future<void> startExport() async {
    final project = _currentProject;
    if (project == null) return;

    _exportState = ExportState.exporting;
    _exportProgress = 0.0;
    _exportError = null;
    _exportedFilePath = null;
    _gallerySavedPath = null;
    _lastWebDownloadUrl = null;
    _exportCancelRequested = false;
    notifyListeners();

    final config = ExportConfig(
      preset: _selectedPreset,
      fps: _selectedFps,
      codec: _selectedCodec,
      quality: _selectedQuality,
      optimizeFileSize: _optimizeFileSize,
    );

    if (!_capabilities.isNativeEngineAvailable) {
      _startSimulatedExport(config);
      return;
    }

    _exportSub?.cancel();
    _exportSub = _engine.exportProgressStream.listen((event) {
      _exportProgress = event.progress;
      if (event.status == 'completed') {
        _exportState = ExportState.completed;
        _exportedFilePath = event.outputPath;
        _exportSub?.cancel();
        final outPath = event.outputPath;
        if (_autoSaveToGallery && outPath != null && outPath.isNotEmpty) {
          ExportDeliveryService.saveToGallery(outPath).then((saved) {
            if (saved != null && saved.isNotEmpty) {
              _gallerySavedPath = saved;
              notifyListeners();
            }
          });
        }
      } else if (event.status == 'cancelled') {
        _exportState = ExportState.cancelled;
        _exportSub?.cancel();
      } else if (event.status == 'error') {
        _exportState = ExportState.error;
        _exportError = event.errorMessage ?? 'Export failed';
        _exportSub?.cancel();
      }
      notifyListeners();
    });

    try {
      final path = await _engine.exportVideo(
        project: project,
        config: config,
        customFileName: resolvedExportBaseName,
      );
      _exportedFilePath ??= path;
    } catch (e) {
      _exportState = ExportState.error;
      _exportError = e.toString();
      _exportSub?.cancel();
      notifyListeners();
    }
  }

  void _startSimulatedExport(ExportConfig config) {
    _simExportTimer?.cancel();
    final activeProj = _currentProject;
    if (kIsWeb && activeProj != null) {
      // Real multi-track Canvas + MediaRecorder compositing (T1 + T2+ video/image + filters + transitions + text!)
      unawaited(() async {
        final result = await WebCompositorService.renderCompositeVideo(
          project: activeProj,
          config: config,
          imageBytesByPath: _mediaImageBytes,
          isCancelled: () => _exportCancelRequested,
          customFileName: resolvedExportBaseName,
          onProgress: (p) {
            _exportProgress = p.clamp(0.0, 1.0);
            notifyListeners();
          },
        );
        if (_exportCancelRequested) return;
        if (result.success) {
          _lastWebDownloadUrl = result.downloadUrl;
          _exportedFilePath = 'Downloads/${result.fileName}';
          _exportState = ExportState.completed;
          _exportProgress = 1.0;
        } else {
          _exportState = ExportState.error;
          _exportError = result.errorMessage ?? 'Web composite render failed';
        }
        notifyListeners();
      }());
      return;
    }

    _simExportTimer =
        Timer.periodic(const Duration(milliseconds: 120), (timer) {
      _exportProgress = (_exportProgress + 0.05).clamp(0.0, 1.0);
      if (_exportProgress >= 1.0) {
        timer.cancel();
        final outName = '$resolvedExportBaseName.mp4';
        _exportState = ExportState.completed;
        _exportedFilePath = 'Downloads/$outName';
      }
      notifyListeners();
    });
  }

  Future<void> cancelExport() async {
    _exportCancelRequested = true;
    _simExportTimer?.cancel();
    _exportSub?.cancel();
    await _engine.cancelExport();
    _exportState = ExportState.cancelled;
    notifyListeners();
  }


  /// Relinks a missing/moved/expired media path to a newly imported video file
  /// while keeping all cuts, trims, FX, audio settings, masks, and keyframes intact.
  Future<void> relinkMediaPath(String oldPath, String newPath) async {
    final p = _currentProject;
    if (p == null || newPath.isEmpty) return;

    final updatedClips = p.clips
        .map((c) => c.sourcePath == oldPath ? c.copyWith(sourcePath: newPath) : c)
        .toList();
    final updatedOverlays = p.overlayTracks
        .map((o) => o.sourcePath == oldPath ? o.copyWith(sourcePath: newPath) : o)
        .toList();
    final updatedLibrary = p.mediaLibrary
        .map(
          (m) => m.sourcePath == oldPath
              ? MediaLibraryItem(
                  id: m.id,
                  name: newPath.split(RegExp(r'[/\\]')).last,
                  type: m.type,
                  sourcePath: newPath,
                  durationMs: m.durationMs,
                )
              : m,
        )
        .toList();

    _commitProject(
      p.copyWith(
        clips: updatedClips,
        overlayTracks: updatedOverlays,
        mediaLibrary: updatedLibrary,
        updatedAtIso: DateTime.now().toIso8601String(),
      ),
    );

    if (updatedClips.isNotEmpty && updatedClips.first.sourcePath == newPath) {
      _thumbnails = [];
      _audioWaveform = [];
      notifyListeners();
      _engine.generateThumbnails(path: newPath, count: 14).then((frames) {
        if (frames.isNotEmpty) {
          _thumbnails = frames;
          notifyListeners();
        }
      }).catchError((_) {});
      _engine.extractAudioWaveform(path: newPath, sampleCount: 96).then((peaks) {
        if (peaks.isNotEmpty) {
          _audioWaveform = peaks;
          notifyListeners();
        }
      }).catchError((_) {});
    }

    // Reload frames & waveforms for any T2+ overlay tracks referencing the relinked media
    for (final item in updatedOverlays) {
      if (item.sourcePath == newPath) {
        _overlayThumbnails.remove(item.id);
        _overlayWaveforms.remove(item.id);
        unawaited(
          _loadOverlayMediaPreviews(item.id, item.sourcePath, item.type),
        );
      }
    }

    await saveCurrentProjectNow(refreshList: true, notify: true);
  }

  void resetExportState() {
    _exportState = ExportState.idle;
    _exportProgress = 0.0;
    _exportError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _exportSub?.cancel();
    _simExportTimer?.cancel();
    super.dispose();
  }
}
