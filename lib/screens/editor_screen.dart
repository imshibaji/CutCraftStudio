import 'dart:math' as math;
import 'dart:async';
import '../services/audio_picker_service.dart';
import '../services/cache_manager_service.dart';
import '../services/keep_awake_service.dart';
import '../services/media_picker_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../controllers/editor_controller.dart';
import '../models/timeline_models.dart';
import '../services/video_player_factory.dart';
import '../services/web_audio_dsp_service.dart';
import '../services/voice_changer_service.dart';
import '../theme/editor_theme.dart';
import '../widgets/background_export_bar.dart';
import '../widgets/export_sheet.dart';
import '../widgets/mask_editor_sheet.dart';
import '../widgets/mask_overlay_layer.dart';
import '../widgets/silence_detector_dialog.dart';
import '../widgets/smart_cut_dialog.dart';
import '../widgets/timeline_strip.dart';


part 'editor/editor_playback_sync.dart';
part 'editor/editor_sheets_visual.dart';
part 'editor/editor_sheets_audio.dart';
part 'editor/editor_sheets_overlays.dart';
part 'editor/editor_toolbar_fx.dart';
part 'editor/editor_preview_canvas.dart';
part 'editor/editor_widgets.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> with WidgetsBindingObserver {
  VideoPlayerController? _videoController;
  String? _loadedPath;
  bool _isVideoReady = false;
  bool _hasMissingMedia = false;
  String? _missingMediaPath;
  int _playingClipIndex = 0;
  int? _selectedTargetTrack;
  bool _isSkippingGap = false;
  bool _isScrubSeeking = false;
  int? _pendingScrubSourceMs;
  Timer? _scrubResetTimer;
  final ScrollController _timelineVerticalScrollCtrl = ScrollController();
  Timer? _autoSaveTimer;
  EditorController? _editorRef;
  bool _isExiting = false;
  DateTime _lastGapSeekAt = DateTime.fromMillisecondsSinceEpoch(0);
  final ScrollController _toolbarScrollCtrl = ScrollController();
  final Map<String, VideoPlayerController> _overlayVideoControllers = {};
  final Set<String> _initializingOverlays = {};
  final Set<String> _overlaySeeking = {};
  final Map<String, DateTime> _lastOverlaySeekAt = {};
  String _lastDspSyncKey = '';
  bool _clearingCache = false;

  Future<void> _clearCacheWithToast(EditorController editor) async {
    if (_clearingCache) return;
    _updateState(() => _clearingCache = true);
    editor.clearMemoryCaches();
    final res = await CacheManagerService.clearAllCaches();
    if (!mounted) return;
    _updateState(() => _clearingCache = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Cache cleared! ${CacheManagerService.formatBytes(res.freedBytes)} freed.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }


  Future<void> _saveProjectWithToast(EditorController editor) async {
    await editor.saveCurrentProjectNow(refreshList: true, notify: true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Project saved (all tracks & layers)!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _exitWithSave(EditorController editor) async {
    if (_isExiting) return;
    _isExiting = true;
    await editor.saveCurrentProjectNow(refreshList: true, notify: false);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _updateState(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final clip = context.read<EditorController>().selectedClip;
    if (clip != null && clip.sourcePath != _loadedPath) {
      _initVideoPlayer(clip.sourcePath);
    }
  }


  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _editorRef?.saveCurrentProjectNow(refreshList: true);
    }
  }

  Future<void> _saveAndExit() async {
    if (_isExiting) return;
    _isExiting = true;
    await _editorRef?.saveCurrentProjectNow(refreshList: true);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _toolbarScrollCtrl.dispose();
    for (final vc in _overlayVideoControllers.values) {
      vc.dispose();
    }
    _overlayVideoControllers.clear();
    _scrubResetTimer?.cancel();
    _timelineVerticalScrollCtrl.dispose();
    KeepAwakeService.setEnabled(false);
    super.dispose();
  }

  Color? _filterOverlayTint(ColorAdjustments adj) {
    switch (adj.filterPreset) {
      case 'vivid':
        return const Color(0xFFFF6D00).withValues(alpha: 0.12);
      case 'cinema':
        return const Color(0xFF004D40).withValues(alpha: 0.22);
      case 'mono':
        return const Color(0xFF808080).withValues(alpha: 0.48);
      case 'warm':
        return const Color(0xFFFFA726).withValues(alpha: 0.22);
      case 'cool':
        return const Color(0xFF29B6F6).withValues(alpha: 0.22);
      case 'vintage':
        return const Color(0xFF8D6E63).withValues(alpha: 0.28);
      case 'cyberpunk':
        return const Color(0xFFE040FB).withValues(alpha: 0.24);
      case 'dramatic':
        return const Color(0xFF000000).withValues(alpha: 0.26);
      case 'fade':
        return const Color(0xFFFFFFFF).withValues(alpha: 0.22);
      default:
        return null;
    }
  }


  @override
  Widget build(BuildContext context) {
    final editor = context.watch<EditorController>();
    _editorRef = editor;
    final project = editor.currentProject;

    if (project != null) {
      _ensureOverlayVideoControllers(project);
    }
    if (project == null) {
      return const Scaffold(
        body: Center(child: Text('No active project')),
      );
    }

    final vc = _videoController;
    final aspectRatio = project.aspectRatio.value ??
        ((_isVideoReady && vc != null && vc.value.isInitialized)
            ? vc.value.aspectRatio
            : 9 / 16);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _exitWithSave(editor);
      },
      child: CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.delete): () =>
            _handleDeleteSelected(editor),
        const SingleActivator(LogicalKeyboardKey.backspace): () =>
            _handleDeleteSelected(editor),
        const SingleActivator(LogicalKeyboardKey.space): () =>
            _togglePlayPause(editor),
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () =>
            _saveProjectWithToast(editor),
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): () =>
            _saveProjectWithToast(editor),
        const SingleActivator(LogicalKeyboardKey.keyS): () =>
            _handleSplit(editor),
        const SingleActivator(LogicalKeyboardKey.keyB, control: true): () =>
            _handleSplit(editor),
        const SingleActivator(LogicalKeyboardKey.keyB, meta: true): () =>
            _handleSplit(editor),
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
            editor.undo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): editor.undo,
        const SingleActivator(LogicalKeyboardKey.keyZ,
            control: true, shift: true): editor.redo,
        const SingleActivator(LogicalKeyboardKey.keyZ,
            meta: true, shift: true): editor.redo,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true):
            editor.redo,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
      appBar: AppBar(
        title: Text(
          project.name,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'Clear Cache',
            onPressed: _clearingCache ? null : () => _clearCacheWithToast(editor),
            icon: _clearingCache
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cleaning_services_rounded),
          ),
          IconButton(
            tooltip: 'Save Project (Ctrl+S)',
            onPressed: () => _saveProjectWithToast(editor),
            icon: const Icon(Icons.save_rounded),
          ),
          IconButton(
            tooltip: 'Undo',
            onPressed: editor.canUndo ? editor.undo : null,
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'Redo',
            onPressed: editor.canRedo ? editor.redo : null,
            icon: const Icon(Icons.redo_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10, left: 4),
            child: FilledButton(
              onPressed: () => _openExportSheet(editor),
              style: FilledButton.styleFrom(
                backgroundColor: EditorTheme.accent,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: const Text('Export'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const BackgroundExportBar(),
          Expanded(
            child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;

          final timeline = TimelineStrip(
            clips: project.clips,
            selectedClipIndex: editor.selectedClipIndex,
            playheadMs: editor.playheadMs,
            totalDurationMs: project.totalDurationMs,
            timelineZoom: editor.timelineZoom,
            thumbnails: editor.thumbnails,
            audioWaveform: editor.audioWaveform,
            canDeleteSelected: editor.canDeleteSelectedClip,
            onClipSelected: editor.selectClip,
            onSeek: (ms) => _seekTo(editor, ms),
            onZoomIn: editor.zoomTimelineIn,
            onZoomOut: editor.zoomTimelineOut,
            onFitZoom: editor.fitTimeline,
            onTrimDelta: ({int startDeltaMs = 0, int endDeltaMs = 0}) =>
                editor.trimSelectedClipByDelta(
              startDeltaMs: startDeltaMs,
              endDeltaMs: endDeltaMs,
            ),
            onSplitAtPlayhead: () => _handleSplit(editor),
            onDeleteSelected: () => _handleDeleteSelected(editor),
            onMoveClipEarlier: () => editor.moveMainClipEarlier(editor.selectedClipIndex),
            onMoveClipLater: () => editor.moveMainClipLater(editor.selectedClipIndex),
            onDemoteClipToTrack: (targetTrackIdx) {
              if (project.clips.length <= 1) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('T1-এ অন্তত ১টি ক্লিপ থাকতে হবে — আগে Cut/Split করুন বা অন্য ক্লিপ অ্যাড করুন'),
                    duration: Duration(milliseconds: 1800),
                  ),
                );
                return;
              }
              if (editor.isTrackLocked(1)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('T1 ট্র্যাকটি লক করা আছে — আগে আনলক করুন'),
                    duration: Duration(milliseconds: 1500),
                  ),
                );
                return;
              }
              final actualIdx = editor.demoteMainClipToTrack(
                editor.selectedClipIndex,
                preferredTrackIndex: targetTrackIdx,
              );
              if (actualIdx != null && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      actualIdx == targetTrackIdx
                          ? 'ক্লিপটি T1 থেকে T${actualIdx + 2}-এ শিফট করা হয়েছে'
                          : 'T${targetTrackIdx + 2} ব্যস্ত থাকায় ক্লিপটি T${actualIdx + 2}-এ রাখা হয়েছে',
                    ),
                    duration: const Duration(milliseconds: 1700),
                  ),
                );
              }
            },
            onFlipMainWithOverlayTrack: (overlayTrackIdx) {
              final ok = editor.swapMainTrackWithOverlayTrack(
                editor.selectedClipIndex,
                overlayTrackIdx,
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? 'T1 এবং T${overlayTrackIdx + 2}-এর ক্লিপ অদলবদল (Flip) করা হয়েছে'
                          : 'T${overlayTrackIdx + 2} ট্র্যাকে সুইচ করার মতো কোনো ক্লিপ নেই বা ট্র্যাকটি লক করা আছে',
                    ),
                    duration: const Duration(milliseconds: 1700),
                  ),
                );
              }
            },
            onDropTransition: (clipIndex, type) =>
                editor.applyTransitionToClip(clipIndex, type),
            textOverlays: project.overlays,
            overlayTracks: project.overlayTracks,
            videoTrackHeight: editor.videoTrackHeight,
            audioTrackHeight: editor.audioTrackHeight,
            overlayTrackHeight: editor.overlayTrackHeight,
            textTrackHeight: editor.textTrackHeight,
            onTextOverlayTap: (ov) => _showEditTextOverlaySheet(editor, ov),
            onTextOverlayShift: editor.shiftTextOverlay,
            onTextOverlayTrim: editor.trimTextOverlay,
            onTextOverlayMoveTrack: (id, delta) {
              final ok = editor.moveTextOverlayByDelta(id, delta);
              if (!ok && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('ওই টেক্সট ট্র্যাকে ফাঁকা জায়গা নেই (Occupied)'),
                    duration: Duration(milliseconds: 1400),
                  ),
                );
              }
            },
            onTextOverlayMoveTo: (id, targetTrack, targetStartMs) {
              final ok = editor.moveTextOverlayToTrackAndTime(id, targetTrack, targetStartMs);
              if (!ok && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('একই জায়গায় রয়েছে — অন্য ট্র্যাকে ড্র্যাগ করুন'),
                    duration: Duration(milliseconds: 1500),
                  ),
                );
              }
            },
            onOverlayTrackTap: (tr) => _showEditOverlayTrackSheet(editor, tr),
            onOverlayTrackShift: editor.shiftOverlayTrack,
            onOverlayTrackTrim: editor.trimOverlayTrack,
            onOverlayTrackMoveTrack: (id, delta) {
              final ok = editor.moveOverlayTrackByDelta(id, delta);
              if (!ok && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('ওই ট্র্যাকে ফাঁকা জায়গা নেই বা ট্র্যাকটি লক করা (Occupied/Locked)'),
                    duration: Duration(milliseconds: 1400),
                  ),
                );
              }
            },
            onOverlayTrackMoveTo: (id, targetTrack, targetStartMs) {
              final ok = editor.moveOverlayTrackToTrackAndTime(id, targetTrack, targetStartMs);
              if (!ok && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('ট্র্যাকটি লক করা থাকায় সরানো যায়নি'),
                    duration: Duration(milliseconds: 1500),
                  ),
                );
              }
            },
            onResizeVideoTrack: editor.resizeVideoTrackHeight,
            onResizeAudioTrack: editor.resizeAudioTrackHeight,
            onResizeOverlayTrack: editor.resizeOverlayTrackHeight,
            onResizeTextTrack: editor.resizeTextTrackHeight,
            onMatchBgmVolume: () => editor.matchBackgroundAudioVolume(),
            overlayThumbnails: editor.overlayThumbnails,
            sourceThumbnails: editor.sourceThumbnails,
            overlayWaveforms: editor.overlayWaveforms,
            lockedTracks: {
              for (int i = 1; i <= 7; i++)
                if (editor.isTrackLocked(i)) i,
            },
            hiddenTracks: {
              for (int i = 1; i <= 7; i++)
                if (editor.isTrackHidden(i)) i,
            },
            onToggleTrackLock: editor.toggleTrackLock,
            onToggleTrackVisibility: editor.toggleTrackVisibility,
            isMainAudioMuted: editor.isMainAudioMuted,
            onToggleMainAudioMute: editor.toggleMainAudioMute,
            mutedAudioTracks: editor.mutedAudioTrackIndices,
            onToggleAudioTrackMute: editor.toggleAudioOverlayTrackMute,
            onOpenTrackFx: () => _showFilterSheet(editor),
            onOpenAudioTrackFx: () => _showAudioFxSheet(editor),
            onSwapTrackLayers: editor.swapTrackLayers,
            markersMs: project.markersMs,
            onAddMarker: editor.addMarkerAtPlayhead,
            onRemoveMarker: editor.removeMarkerAt,
            selectedOverlayId: editor.selectedOverlayId,
          );

          if (isWide) {
            return Row(
              children: [
                Expanded(
                  flex: 6,
                  child: Column(
                    children: [
                      Expanded(
                        child: _buildPreviewCanvas(editor, project, aspectRatio),
                      ),
                      _buildPlaybackBar(editor),
                    ],
                  ),
                ),
                Container(width: 1, color: EditorTheme.border),
                Expanded(
                  flex: 4,
                  child: Container(
                    color: EditorTheme.surface,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Editing Tools',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: EditorTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildToolbar(editor, isGrid: true),
                        const SizedBox(height: 20),
                        const Text(
                          'Timeline',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: EditorTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildAppliedFxStrip(editor),
                        Expanded(
                          child: Scrollbar(
                            controller: _timelineVerticalScrollCtrl,
                            thumbVisibility: true,
                            trackVisibility: true,
                            thickness: 5,
                            radius: const Radius.circular(4),
                            child: SingleChildScrollView(
                              controller: _timelineVerticalScrollCtrl,
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(right: 6, bottom: 12),
                              child: timeline,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _openExportSheet(editor),
                            icon: const Icon(Icons.download_rounded),
                            label: const Text('Export 144p → 4K'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }

          return SafeArea(
            top: false,
            left: true,
            right: true,
            bottom: true,
            child: Column(
              children: [
                Expanded(
                  flex: 5,
                  child: _buildPreviewCanvas(editor, project, aspectRatio),
                ),
                _buildPlaybackBar(editor),
                _buildToolbar(editor),
                _buildAppliedFxStrip(editor),
                Expanded(
                  flex: 4,
                  child: Scrollbar(
                    controller: _timelineVerticalScrollCtrl,
                    thumbVisibility: true,
                    trackVisibility: true,
                    thickness: 5,
                    radius: const Radius.circular(4),
                    child: SingleChildScrollView(
                      controller: _timelineVerticalScrollCtrl,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.only(right: 4, bottom: 16),
                      child: timeline,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
          ),
        ],
      ),
        ),
      ),
    ),
    );
  }
}
