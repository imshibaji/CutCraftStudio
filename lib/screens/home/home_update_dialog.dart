part of '../home_screen.dart';

extension _HomeUpdateDialogExt on _HomeScreenState {
  Future<void> _checkUpdateSilently({bool manual = false}) async {
    if (_checkingUpdate) return;
    _updateState(() => _checkingUpdate = true);
    final info = await AutoUpdateService.checkForUpdate();
    if (!mounted) return;
    _updateState(() {
      _checkingUpdate = false;
      _availableUpdate = (info != null && info.isUpdateAvailable) ? info : null;
    });
    if (manual) {
      if (info != null && info.isUpdateAvailable) {
        _showUpdateDialog(info);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You are on the latest version (v${AppMeta.version})'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _showUpdateDialog(UpdateInfo info) {
    double progress = 0.0;
    bool downloading = false;
    String? statusMsg;

    showDialog<void>(
      context: context,
      barrierDismissible: !downloading,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setDlgState) => AlertDialog(
          backgroundColor: EditorTheme.surface,
          title: Text('Update Ready: ${info.latestVersion}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Installed: v${info.currentVersion} → New: ${info.latestVersion}',
                style: const TextStyle(fontSize: 12.5, color: EditorTheme.textSecondary),
              ),
              if (info.releaseNotes.isNotEmpty) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 140),
                  child: SingleChildScrollView(
                    child: Text(
                      info.releaseNotes,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
              if (downloading) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(value: progress > 0 ? progress : null),
                const SizedBox(height: 6),
                Text(
                  'Downloading ${(progress * 100).round()}%...',
                  style: const TextStyle(fontSize: 11.5, color: EditorTheme.textSecondary),
                ),
              ],
              if (statusMsg != null) ...[
                const SizedBox(height: 8),
                Text(
                  statusMsg!,
                  style: const TextStyle(fontSize: 11.5, color: Color(0xFFF59E0B)),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: downloading ? null : () => Navigator.pop(ctx),
              child: const Text('Later'),
            ),
            ElevatedButton.icon(
              onPressed: downloading
                  ? null
                  : () async {
                      setDlgState(() {
                        downloading = true;
                        statusMsg = null;
                      });
                      final err = await AutoUpdateService.downloadAndInstall(
                        info,
                        onProgress: (p) => setDlgState(() => progress = p),
                      );
                      if (!ctx.mounted) return;
                      if (err == null) {
                        Navigator.pop(ctx);
                      } else {
                        setDlgState(() {
                          downloading = false;
                          statusMsg = err;
                        });
                      }
                    },
              icon: const Icon(Icons.system_update_alt_rounded, size: 16),
              label: const Text('Update Now'),
            ),
          ],
        ),
      ),
    );
  }

}
