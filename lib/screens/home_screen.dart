import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_meta.dart';
import '../controllers/editor_controller.dart';
import '../models/timeline_models.dart';
import '../services/auto_update_service.dart';
import '../services/cache_manager_service.dart';
import '../services/media_picker_service.dart';
import '../theme/editor_theme.dart';
import '../widgets/background_export_bar.dart';
import 'editor_screen.dart';


part 'home/home_update_dialog.dart';
part 'home/home_actions.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isPicking = false;
  String? _openingProjectId;
  UpdateInfo? _availableUpdate;
  bool _checkingUpdate = false;
  bool _clearingCache = false;
  Timer? _updateTimer;
  String? _promptedVersion;

  @override
  void initState() {
    super.initState();
    _checkUpdateSilently(autoPrompt: true);
    _startAutoUpdateMonitor();
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    super.dispose();
  }


  void _updateState(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<EditorController>();
    final caps = controller.capabilities;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/branding/cutcraft_icon.png',
                width: 32,
                height: 32,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 32,
                  height: 32,
                  color: EditorTheme.accent,
                  child: const Icon(Icons.movie_edit, color: Colors.white, size: 18),
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              AppMeta.appName,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Clear Cache',
            onPressed: _clearingCache
                ? null
                : () async {
                    _updateState(() => _clearingCache = true);
                    controller.clearMemoryCaches();
                    final res = await CacheManagerService.clearAllCaches();
                    if (!context.mounted) return;
                    _updateState(() => _clearingCache = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Cache cleared! ${CacheManagerService.formatBytes(res.freedBytes)} freed.',
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
            icon: _clearingCache
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cleaning_services_rounded, size: 19),
          ),
          if (_availableUpdate != null)
            TextButton.icon(
              onPressed: () => _showUpdateDialog(_availableUpdate!),
              icon: const Icon(Icons.system_update_rounded,
                  size: 16, color: Color(0xFF10B981)),
              label: Text(
                _availableUpdate!.latestVersion,
                style: const TextStyle(fontSize: 11.5, color: Color(0xFF10B981)),
              ),
            )
          else
            IconButton(
              tooltip: 'Check for Updates',
              onPressed: _checkingUpdate ? null : () => _checkUpdateSilently(manual: true),
              icon: const Icon(Icons.update_rounded, size: 19),
            ),
          const Padding(
            padding: EdgeInsets.only(right: 14),
            child: Center(
              child: Text(
                'v${AppMeta.version}',
                style: TextStyle(
                  color: EditorTheme.textSecondary,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
        children: [
          const BackgroundExportBar(),
          Expanded(
            child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Hero New Project Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0E3A36), Color(0xFF101A1C)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: EditorTheme.accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Create Pro Video',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: EditorTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Cross-platform video editing & export from 144p up to 4K UHD across Mobile, Desktop, and Web.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: EditorTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: (_isPicking || _openingProjectId != null)
                            ? null
                            : _pickVideoAndOpenEditor,
                        icon: _isPicking
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.add_circle_outline),
                        label: Text(
                          _isPicking
                              ? 'Opening Media Picker...'
                              : 'New Video Project',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Device Capability Banner
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: EditorTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: EditorTheme.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      caps.isNativeEngineAvailable
                          ? Icons.bolt_rounded
                          : Icons.devices_rounded,
                      color: caps.isNativeEngineAvailable
                          ? EditorTheme.success
                          : EditorTheme.secondary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Max export: ${caps.maxSupportedHeight}p • '
                        'HEVC: ${caps.supportsHevcEncoding ? "On" : "Off"} • '
                        '${caps.deviceModel}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: EditorTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              const Text(
                'Recent Drafts',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: EditorTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              if (controller.savedProjects.isEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                  decoration: BoxDecoration(
                    color: EditorTheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: EditorTheme.border),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.video_library_outlined,
                        size: 40,
                        color: EditorTheme.textSecondary,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'No drafts yet',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: EditorTheme.textPrimary,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Tap "New Video Project" to start editing.',
                        style: TextStyle(
                          fontSize: 13,
                          color: EditorTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...controller.savedProjects.map(
                  (project) {
                    final isOpening = _openingProjectId == project.id;
                    final isBusy = _openingProjectId != null;
                    return Opacity(
                      opacity: (isBusy && !isOpening) ? 0.5 : 1.0,
                      child: Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          enabled: !isBusy,
                          onTap: isBusy ? null : () => _openDraft(project),
                          leading: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: EditorTheme.surfaceElevated,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: isOpening
                                ? const Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: EditorTheme.accent,
                                      ),
                                    ),
                                  )
                                : const Icon(
                                    Icons.play_arrow_rounded,
                                    color: EditorTheme.accent,
                                  ),
                          ),
                          title: Text(
                            project.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            isOpening
                                ? 'Opening project...'
                                : '${project.clips.length} clip(s) • '
                                    '${_formatDuration(project.totalDuration)} • '
                                    '${project.aspectRatio.label}',
                            style: TextStyle(
                              fontSize: 12,
                              color: isOpening
                                  ? EditorTheme.accent
                                  : EditorTheme.textSecondary,
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: EditorTheme.textSecondary,
                            ),
                            onPressed: isBusy
                                ? null
                                : () =>
                                    controller.deleteSavedProject(project.id),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
          ),
        ],
      ),
          if (_openingProjectId != null)
            Positioned.fill(
              child: AbsorbPointer(
                absorbing: true,
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 18,
                      ),
                      decoration: BoxDecoration(
                        color: EditorTheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: EditorTheme.border),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: EditorTheme.accent,
                            ),
                          ),
                          SizedBox(width: 14),
                          Text(
                            'Opening project...',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: EditorTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
