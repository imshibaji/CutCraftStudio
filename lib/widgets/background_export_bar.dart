import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/editor_controller.dart';
import '../models/export_preset.dart';
import '../theme/editor_theme.dart';
import 'export_sheet.dart';

class BackgroundExportBar extends StatelessWidget {
  const BackgroundExportBar({super.key});

  void _reopenExportSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: const ExportSheet(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editor = context.watch<EditorController>();
    final state = editor.exportState;
    if (state != ExportState.exporting && state != ExportState.completed) {
      return const SizedBox.shrink();
    }

    final isDone = state == ExportState.completed;
    final pct = (editor.exportProgress * 100).round().clamp(0, 100);
    final accent = isDone ? const Color(0xFF10B981) : EditorTheme.accent;

    return Material(
      color: EditorTheme.surfaceElevated,
      child: InkWell(
        onTap: () => _reopenExportSheet(context),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: accent.withValues(alpha: 0.45), width: 1),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                child: Row(
                  children: [
                    if (isDone)
                      Icon(Icons.check_circle_rounded, size: 16, color: accent)
                    else
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: accent,
                        ),
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isDone
                            ? 'Export ready (${editor.selectedPreset.label}) • Tap to open / download'
                            : 'Rendering in background (${editor.selectedPreset.label}) • $pct%',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: EditorTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isDone ? 'Open' : 'View',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                    if (isDone) ...[
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: editor.resetExportState,
                        borderRadius: BorderRadius.circular(12),
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: EditorTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              LinearProgressIndicator(
                value: isDone ? 1.0 : editor.exportProgress.clamp(0.0, 1.0),
                minHeight: 3,
                backgroundColor: EditorTheme.border,
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
