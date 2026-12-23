part of '../home_screen.dart';

extension _HomeUpdateDialogExt on _HomeScreenState {
  void _startAutoUpdateMonitor() {
    _updateTimer?.cancel();
    _updateTimer = Timer.periodic(
      const Duration(minutes: AppMeta.autoUpdateCheckIntervalMinutes),
      (_) => _checkUpdateSilently(autoPrompt: true),
    );
  }

  Future<void> _checkUpdateSilently({
    bool manual = false,
    bool autoPrompt = true,
  }) async {
    if (_checkingUpdate) return;
    _updateState(() => _checkingUpdate = true);
    final info = await AutoUpdateService.checkForUpdate();
    if (!mounted) return;
    final hasNew = info != null && info.isUpdateAvailable;
    _updateState(() {
      _checkingUpdate = false;
      _availableUpdate = hasNew ? info : null;
    });

    if (manual) {
      if (hasNew) {
        _showUpdateDialog(info);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You are on the latest version (v${AppMeta.version})'),
            duration: Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    if (hasNew && autoPrompt && _promptedVersion != info.latestVersion) {
      _promptedVersion = info.latestVersion;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showUpdateDialog(info);
      });
    }
  }

  void _showUpdateDialog(UpdateInfo info) {
    double progress = 0.0;
    bool downloading = false;
    String statusMsg = '';
    bool isError = false;

    showDialog<void>(
      context: context,
      barrierDismissible: !downloading,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setDlgState) => AlertDialog(
          backgroundColor: EditorTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: EditorTheme.border),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.system_update_alt_rounded,
                color: EditorTheme.accent,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Update Ready: ${info.latestVersion}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Installed: v${info.currentVersion}  →  New: ${info.latestVersion}',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: EditorTheme.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Source: github.com/${AppMeta.githubRepoOwner}/${AppMeta.githubRepoName}',
                style: TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
              ),
              if (info.releaseNotes.isNotEmpty) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 150),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: EditorTheme.bgDark,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: EditorTheme.border),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        info.releaseNotes,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ),
              ],
              if (downloading) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 7,
                    value: progress > 0 ? progress : null,
                    backgroundColor: EditorTheme.surfaceElevated,
                    color: EditorTheme.accent,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  statusMsg.isNotEmpty
                      ? statusMsg
                      : 'Downloading ${(progress * 100).round()}%...',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: EditorTheme.textSecondary,
                  ),
                ),
              ],
              if (!downloading && statusMsg.isNotEmpty) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 110),
                  child: SingleChildScrollView(
                    child: Text(
                      statusMsg,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isError
                            ? EditorTheme.warning
                            : EditorTheme.success,
                      ),
                    ),
                  ),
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
              style: ElevatedButton.styleFrom(
                backgroundColor: EditorTheme.accent,
                foregroundColor: Colors.black,
              ),
              onPressed: downloading
                  ? null
                  : () async {
                      setDlgState(() {
                        downloading = true;
                        progress = 0.0;
                        statusMsg = 'Starting download...';
                        isError = false;
                      });
                      final err = await AutoUpdateService.downloadAndInstall(
                        info,
                        onProgress: (p) {
                          if (ctx.mounted) {
                            setDlgState(() => progress = p);
                          }
                        },
                        onStatus: (st) {
                          if (ctx.mounted) {
                            setDlgState(() => statusMsg = st);
                          }
                        },
                      );
                      if (!ctx.mounted) return;
                      if (err == null) {
                        setDlgState(() {
                          downloading = false;
                          statusMsg = 'Update ready. Applying & restarting...';
                          isError = false;
                        });
                      } else {
                        setDlgState(() {
                          downloading = false;
                          statusMsg = err;
                          isError = true;
                        });
                      }
                    },
              icon: const Icon(Icons.system_update_alt_rounded, size: 16),
              label: const Text('Update & Restart'),
            ),
          ],
        ),
      ),
    );
  }
}
