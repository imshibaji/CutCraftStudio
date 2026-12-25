import '../services/export_delivery_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../controllers/editor_controller.dart';
import '../models/export_preset.dart';
import '../theme/editor_theme.dart';

class ExportSheet extends StatelessWidget {
  const ExportSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<EditorController>();
    final caps = controller.capabilities;
    final state = controller.exportState;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      decoration: const BoxDecoration(
        color: EditorTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: EditorTheme.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Export Video',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '~${controller.estimatedExportSizeMb.toStringAsFixed(1)} MB',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: EditorTheme.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (state == ExportState.exporting) ...[
                _ExportProgressView(
                  progress: controller.exportProgress,
                  presetLabel: controller.selectedPreset.label,
                  onCancel: controller.cancelExport,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.picture_in_picture_alt_rounded, size: 18),
                  label: const Text('Run in Background (Keep Rendering)'),
                ),
              ] else if (state == ExportState.completed) ...[
                _ExportCompletedView(
                  filePath: controller.exportedFilePath ?? '',
                  galleryPath: controller.gallerySavedPath,
                  presetLabel: controller.selectedPreset.label,
                  sourceUrl: controller.lastWebDownloadUrl ??
                      ((controller.currentProject?.clips.isNotEmpty ?? false)
                          ? controller.currentProject!.clips.first.sourcePath
                          : ''),
                  onShare: () {
                    final path = controller.exportedFilePath;
                    if (path != null && !path.startsWith('simulated/')) {
                      Share.shareXFiles([XFile(path)]);
                    }
                  },
                  onDone: () {
                    controller.resetExportState();
                    Navigator.of(context).pop();
                  },
                ),
              ] else ...[
                const Text(
                  'File Name (Optional)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: EditorTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  initialValue: controller.exportCustomFileName,
                  onChanged: controller.setExportCustomFileName,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'VDP_<number> (auto if empty)',
                    suffixText: '.mp4',
                    filled: true,
                    fillColor: EditorTheme.surfaceElevated,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: EditorTheme.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: EditorTheme.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: EditorTheme.accent),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Resolution (144p → 4K)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: EditorTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ExportPreset.all.map((preset) {
                    final isSelected = controller.selectedPreset.id == preset.id;
                    final isSupported = caps.supportsPresetHeight(preset.height);

                    return ChoiceChip(
                      label: Text(
                        isSupported ? preset.shortLabel : '${preset.shortLabel} (N/A)',
                      ),
                      selected: isSelected,
                      onSelected: isSupported
                          ? (_) => controller.selectExportPreset(preset)
                          : null,
                      selectedColor: EditorTheme.accent,
                      backgroundColor: EditorTheme.surfaceElevated,
                      labelStyle: TextStyle(
                        color: !isSupported
                            ? EditorTheme.textSecondary.withValues(alpha: 0.5)
                            : isSelected
                                ? Colors.white
                                : EditorTheme.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      side: BorderSide(
                        color: isSelected
                            ? EditorTheme.accent
                            : EditorTheme.border,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                Text(
                  '${controller.selectedPreset.width} × ${controller.selectedPreset.height} • '
                  '${controller.selectedPreset.description}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: EditorTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),

                // Frame Rate selector
                const Text(
                  'Frame Rate (FPS)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: EditorTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [24, 30, 60].map((fps) {
                    final isSelected = controller.selectedFps == fps;
                    final blocked4k60 = fps == 60 &&
                        controller.selectedPreset.height >= 2160 &&
                        !caps.supports60Fps4k;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: OutlinedButton(
                          onPressed: blocked4k60
                              ? null
                              : () => controller.selectExportFps(fps),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: isSelected
                                ? EditorTheme.accentSoft
                                : EditorTheme.surfaceElevated,
                            side: BorderSide(
                              color: isSelected
                                  ? EditorTheme.accent
                                  : EditorTheme.border,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            '$fps FPS',
                            style: TextStyle(
                              color: isSelected
                                  ? EditorTheme.accent
                                  : EditorTheme.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),

                // Codec selector
                const Text(
                  'Codec',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: EditorTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: VideoCodec.values.map((codec) {
                    final isSelected = controller.selectedCodec == codec;
                    final isHevcBlocked =
                        codec == VideoCodec.h265 && !caps.supportsHevcEncoding;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: OutlinedButton(
                          onPressed: isHevcBlocked
                              ? null
                              : () => controller.selectExportCodec(codec),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: isSelected
                                ? EditorTheme.accentSoft
                                : EditorTheme.surfaceElevated,
                            side: BorderSide(
                              color: isSelected
                                  ? EditorTheme.accent
                                  : EditorTheme.border,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                codec.label,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: isSelected
                                      ? EditorTheme.accent
                                      : EditorTheme.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                isHevcBlocked ? 'Not supported' : codec.subtitle,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: EditorTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Smart Size Optimization',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: EditorTheme.textPrimary,
                            ),
                          ),
                          Text(
                            'Minimum file size with crisp video & audio',
                            style: TextStyle(
                              fontSize: 11,
                              color: EditorTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: controller.optimizeFileSize,
                      activeColor: EditorTheme.accent,
                      onChanged: controller.setOptimizeFileSize,
                    ),
                  ],
                ),
                if (controller.optimizeFileSize) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: ExportQualityProfile.values.map((q) {
                      final isSelected = controller.selectedQuality == q;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: OutlinedButton(
                            onPressed: () => controller.selectExportQuality(q),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: isSelected
                                  ? EditorTheme.accentSoft
                                  : EditorTheme.surfaceElevated,
                              side: BorderSide(
                                color: isSelected
                                    ? EditorTheme.accent
                                    : EditorTheme.border,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(
                              q.label,
                              style: TextStyle(
                                fontSize: 12,
                                color: isSelected
                                    ? EditorTheme.accent
                                    : EditorTheme.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Auto-Save to Gallery',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: EditorTheme.textPrimary,
                            ),
                          ),
                          Text(
                            'Automatically saves rendered video to Movies/VideoEditsPro',
                            style: TextStyle(
                              fontSize: 11,
                              color: EditorTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: controller.autoSaveToGallery,
                      activeColor: EditorTheme.accent,
                      onChanged: controller.setAutoSaveToGallery,
                    ),
                  ],
                ),
                if (state == ExportState.error &&
                    controller.exportError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    controller.exportError!,
                    style: const TextStyle(
                      color: EditorTheme.accent,
                      fontSize: 12.5,
                    ),
                  ),
                ],
                const SizedBox(height: 22),

                ElevatedButton.icon(
                  onPressed: controller.startExport,
                  icon: const Icon(Icons.download_rounded),
                  label: Text('Export ${controller.selectedPreset.shortLabel}'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ExportProgressView extends StatelessWidget {
  const _ExportProgressView({
    required this.progress,
    required this.presetLabel,
    required this.onCancel,
  });

  final double progress;
  final String presetLabel;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final pct = (progress * 100).round();
    return Column(
      children: [
        const SizedBox(height: 12),
        SizedBox(
          width: 84,
          height: 84,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: progress,
                strokeWidth: 7,
                backgroundColor: EditorTheme.surfaceElevated,
                color: EditorTheme.accent,
              ),
              Center(
                child: Text(
                  '$pct%',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Rendering $presetLabel with hardware encoder...',
          style: const TextStyle(color: EditorTheme.textSecondary),
        ),
        const SizedBox(height: 18),
        TextButton(
          onPressed: onCancel,
          child: const Text('Cancel Export'),
        ),
      ],
    );
  }
}

class _ExportCompletedView extends StatelessWidget {
  const _ExportCompletedView({
    required this.filePath,
    required this.presetLabel,
    required this.onShare,
    required this.onDone,
    this.sourceUrl = '',
    this.galleryPath,
  });

  final String filePath;
  final String? galleryPath;
  final String presetLabel;
  final VoidCallback onShare;
  final VoidCallback onDone;
  final String sourceUrl;

  @override
  Widget build(BuildContext context) {
    final isSimulated = filePath.startsWith('simulated/') || (kIsWeb && filePath.startsWith('Downloads/'));
    final slashIdx = filePath.lastIndexOf('/');
    final folderPath = slashIdx > 0 ? filePath.substring(0, slashIdx) : filePath;
    final fileName = slashIdx > 0 ? filePath.substring(slashIdx + 1) : filePath;

    return Column(
      children: [
        const Icon(Icons.check_circle_rounded,
            color: EditorTheme.success, size: 50),
        const SizedBox(height: 10),
        Text(
          isSimulated
              ? '$presetLabel Export Preview Ready'
              : '$presetLabel Export Complete!',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: EditorTheme.surfaceElevated,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: EditorTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.folder_open_rounded,
                      size: 16, color: Color(0xFF0D9488)),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text(
                      'Export File Location',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: filePath));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Export path copied to clipboard'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 14),
                    label: const Text('Copy Path', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (galleryPath != null && galleryPath!.isNotEmpty) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: EditorTheme.accentSoft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: EditorTheme.accent.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.photo_library_rounded,
                          size: 14, color: EditorTheme.secondary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Saved to Gallery: $galleryPath',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: EditorTheme.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SelectableText(
                'File: $fileName',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              SelectableText(
                'Folder: $folderPath',
                style: const TextStyle(
                  fontSize: 11,
                  color: EditorTheme.textSecondary,
                ),
              ),
              if (isSimulated) ...[
                const SizedBox(height: 6),
                const Text(
                  'Full multi-track composited video (T1 + T2+ overlays, images, filters, transitions & text) rendered and auto-downloaded to your Downloads folder.',
                  style: TextStyle(fontSize: 10.5, color: Color(0xFFF59E0B)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  if (kIsWeb) {
                    final ok = await ExportDeliveryService.triggerWebDownload(
                      sourceUrl: sourceUrl,
                      fileName: fileName,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(ok
                            ? 'Download started: $fileName'
                            : 'Source video unavailable for browser download.'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  } else {
                    final msg = await ExportDeliveryService.openExportLocation(filePath);
                    if (msg != null && context.mounted) {
                      onShare();
                    }
                  }
                },
                icon: const Icon(kIsWeb ? Icons.download_rounded : Icons.folder_open_rounded),
                label: const Text(kIsWeb ? 'Download' : 'Open / Share'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                onPressed: onDone,
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
