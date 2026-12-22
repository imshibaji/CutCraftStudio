import 'dart:async';

import '../config/app_meta.dart';
import 'auto_update_web.dart'
    if (dart.library.io) 'auto_update_io.dart' as platform_updater;

class UpdateInfo {
  const UpdateInfo({
    required this.latestVersion,
    required this.currentVersion,
    required this.releaseNotes,
    required this.releaseUrl,
    this.downloadUrl,
    this.assetName,
  });

  final String latestVersion;
  final String currentVersion;
  final String releaseNotes;
  final String releaseUrl;
  final String? downloadUrl;
  final String? assetName;

  bool get isUpdateAvailable =>
      AutoUpdateService.compareVersions(latestVersion, currentVersion) > 0;
}

class AutoUpdateService {
  const AutoUpdateService._();

  /// Checks GitHub Releases API (imshibaji/VideoEditsPro) for a newer version.
  /// Returns null on network failure, rate limit, or if no release exists yet.
  static Future<UpdateInfo?> checkForUpdate({
    String currentVersion = AppMeta.version,
  }) async {
    return platform_updater.checkForUpdatePlatform(
      apiUrl: AppMeta.githubLatestReleaseApi,
      currentVersion: currentVersion,
      fallbackReleaseUrl: AppMeta.githubReleasesPageUrl,
    );
  }

  /// Downloads the matching platform release asset, installs it, and restarts.
  /// - Desktop (Windows/macOS/Linux): downloads, extracts/replaces in place via
  ///   detached updater script, and relaunches automatically.
  /// - Android: downloads APK into app cache and invokes native FileProvider
  ///   installer via MethodChannel (auto-opens unknown-app setting once if needed).
  /// - Web: clears stale Service Worker caches and reloads the latest version.
  /// - iOS: opens guidance for release page (iOS forbids silent self-install).
  static Future<String?> downloadAndInstall(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
    void Function(String status)? onStatus,
  }) async {
    return platform_updater.downloadAndInstallPlatform(
      info,
      onProgress: onProgress,
      onStatus: onStatus,
    );
  }

  /// Compares two semantic version strings (ignoring leading 'v' and '+build').
  static int compareVersions(String a, String b) {
    final pa = _parseParts(a);
    final pb = _parseParts(b);
    for (int i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }

  static List<int> _parseParts(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
    final parts = cleaned.split('.');
    return [
      parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 0) : 0,
      parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
      parts.length > 2 ? (int.tryParse(parts[2]) ?? 0) : 0,
    ];
  }
}
