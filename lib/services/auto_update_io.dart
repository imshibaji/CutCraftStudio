import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../config/app_meta.dart';
import 'auto_update_service.dart';

const MethodChannel _nativeChannel = MethodChannel(AppMeta.methodChannelName);

Future<UpdateInfo?> checkForUpdatePlatform({
  required String apiUrl,
  required String currentVersion,
  required String fallbackReleaseUrl,
}) async {
  HttpClient? client;
  try {
    client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    final request = await client.getUrl(Uri.parse(apiUrl));
    request.followRedirects = true;
    request.maxRedirects = 8;
    request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    request.headers.set(
      HttpHeaders.userAgentHeader,
      '${AppMeta.appName}/$currentVersion',
    );
    final response = await request.close();
    if (response.statusCode != 200) return null;
    final body = await response.transform(utf8.decoder).join();
    final json = jsonDecode(body) as Map<String, dynamic>;
    final tag = (json['tag_name'] as String?) ?? currentVersion;
    final notes = (json['body'] as String?) ?? '';
    final htmlUrl = (json['html_url'] as String?) ?? fallbackReleaseUrl;
    final assets = (json['assets'] as List<dynamic>? ?? []);

    final picked = _pickBestAsset(assets);

    return UpdateInfo(
      latestVersion: tag,
      currentVersion: currentVersion,
      releaseNotes: notes,
      releaseUrl: htmlUrl,
      downloadUrl: picked?.$1,
      assetName: picked?.$2,
    );
  } catch (_) {
    return null;
  } finally {
    client?.close(force: true);
  }
}

/// Priority-ordered asset picker.
/// CRITICAL: On Android, ONLY `.apk` is installable on-device; `.aab` (Play Store bundle)
/// must NEVER be selected because Android PackageInstaller rejects it.
(String, String)? _pickBestAsset(List<dynamic> assets) {
  final parsed = <(String lowerName, String origName, String url)>[];
  for (final raw in assets) {
    if (raw is! Map<String, dynamic>) continue;
    final origName = (raw['name'] as String?) ?? '';
    final url = raw['browser_download_url'] as String?;
    if (origName.isEmpty || url == null || url.isEmpty) continue;
    final lower = origName.toLowerCase();
    // Skip non-installable metadata files
    if (lower.endsWith('.sha256') || lower.endsWith('.sha1') || lower.endsWith('.sig')) {
      continue;
    }
    parsed.add((lower, origName, url));
  }

  List<bool Function(String)> rules;
  if (Platform.isAndroid) {
    rules = [
      (n) => n.endsWith('.apk') && n.contains('arm64'),
      (n) => n.endsWith('.apk'),
    ];
  } else if (Platform.isWindows) {
    rules = [
      (n) => n.contains('windows') && n.endsWith('.exe'),
      (n) => n.contains('windows') && n.endsWith('.msi'),
      (n) => n.contains('windows') && n.endsWith('.zip'),
    ];
  } else if (Platform.isMacOS) {
    rules = [
      (n) => n.contains('macos') && n.endsWith('.dmg'),
      (n) => n.contains('macos') && n.endsWith('.zip'),
    ];
  } else if (Platform.isLinux) {
    rules = [
      (n) => n.contains('linux') && n.endsWith('.appimage'),
      (n) => n.contains('linux') && (n.endsWith('.tar.gz') || n.endsWith('.tgz')),
    ];
  } else if (Platform.isIOS) {
    rules = [
      (n) => n.endsWith('.ipa'),
      (n) => n.contains('ios') && n.endsWith('.zip'),
    ];
  } else {
    return null;
  }

  for (final match in rules) {
    for (final item in parsed) {
      if (match(item.$1)) {
        return (item.$3, item.$2);
      }
    }
  }
  return null;
}

Future<String> _resolveDownloadDir() async {
  if (Platform.isAndroid) {
    try {
      final dir = await _nativeChannel.invokeMethod<String>('getCacheDir');
      if (dir != null && dir.isNotEmpty) return dir;
    } catch (_) {}
  }
  return Directory.systemTemp.path;
}

String _friendlyError(Object e) {
  if (e is HttpException) {
    final msg = e.message;
    if (msg.toLowerCase().contains('connection closed')) {
      return 'Network connection dropped during download. Please check your connection and tap Update & Restart again.';
    }
    return 'Download error: $msg';
  }
  if (e is SocketException) {
    return 'No stable internet connection. Please retry.';
  }
  if (e is TimeoutException) {
    return 'Download timed out. Please retry.';
  }
  final text = e.toString();
  final uriIdx = text.indexOf(', uri =');
  return uriIdx > 0 ? text.substring(0, uriIdx) : text;
}

Future<String?> downloadAndInstallPlatform(
  UpdateInfo info, {
  void Function(double progress)? onProgress,
  void Function(String status)? onStatus,
}) async {
  final url = info.downloadUrl;
  if (url == null || url.isEmpty) {
    return 'No installable file found for this platform. Open: ${info.releaseUrl}';
  }

  if (Platform.isAndroid &&
      info.assetName != null &&
      info.assetName!.toLowerCase().endsWith('.aab')) {
    return 'This release only has an .aab file (Play Store bundle). Upload VideoEditsPro-android.apk to GitHub Releases.';
  }

  final fileName = info.assetName ??
      (Platform.isAndroid ? 'VideoEditsPro-android.apk' : 'VideoEditsPro_update_package');
  final downloadDir = await _resolveDownloadDir();
  final outFile = File('$downloadDir${Platform.pathSeparator}$fileName');
  final partFile = File('${outFile.path}.part');

  if (partFile.existsSync()) {
    try {
      partFile.deleteSync();
    } catch (_) {}
  }

  const maxAttempts = 4;
  int received = 0;
  int total = -1;
  Object? lastError;

  for (int attempt = 1; attempt <= maxAttempts; attempt++) {
    HttpClient? client;
    IOSink? sink;
    try {
      if (attempt == 1) {
        onStatus?.call('Connecting to GitHub Releases...');
      } else {
        onStatus?.call('Resuming download (attempt $attempt/$maxAttempts)...');
        await Future<void>.delayed(Duration(milliseconds: 700 * attempt));
      }

      client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 25)
        ..idleTimeout = const Duration(seconds: 45)
        ..autoUncompress = false;

      final request = await client.getUrl(Uri.parse(url));
      request.followRedirects = true;
      request.maxRedirects = 10;
      request.headers.set(
        HttpHeaders.userAgentHeader,
        '${AppMeta.appName}/${info.currentVersion}',
      );
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      if (received > 0) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$received-');
      }

      final response = await request.close();
      final okStatus = response.statusCode == 200 || response.statusCode == 206;
      if (!okStatus) {
        return 'Download failed (HTTP ${response.statusCode}). Please try again.';
      }

      final isPartial = response.statusCode == 206;
      if (!isPartial && received > 0) {
        // Server ignored Range header; restart cleanly.
        received = 0;
        if (partFile.existsSync()) partFile.deleteSync();
      }

      if (total <= 0) {
        if (isPartial) {
          final contentRange = response.headers.value('content-range') ?? '';
          final slash = contentRange.lastIndexOf('/');
          if (slash >= 0) {
            total = int.tryParse(contentRange.substring(slash + 1).trim()) ?? -1;
          }
        } else if (response.contentLength > 0) {
          total = response.contentLength;
        }
      }

      onStatus?.call('Downloading ${info.latestVersion}...');
      sink = partFile.openWrite(mode: isPartial ? FileMode.append : FileMode.write);

      await for (final chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          onProgress?.call((received / total).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;

      if (total > 0 && received < total) {
        lastError = const HttpException('Connection closed while receiving data');
        continue;
      }

      // Download complete — move .part -> final file
      if (outFile.existsSync()) {
        try {
          outFile.deleteSync();
        } catch (_) {}
      }
      await partFile.rename(outFile.path);
      lastError = null;
      break;
    } catch (e) {
      lastError = e;
      try {
        await sink?.flush();
        await sink?.close();
      } catch (_) {}
    } finally {
      client?.close(force: true);
    }
  }

  if (lastError != null || !outFile.existsSync() || outFile.lengthSync() < 1024) {
    return _friendlyError(
      lastError ?? const HttpException('Download incomplete. Please retry.'),
    );
  }

  onProgress?.call(1.0);
  onStatus?.call('Installing update...');

  try {
    if (Platform.isAndroid) {
      final result = await _nativeChannel.invokeMethod<String>(
        'installApk',
        {'path': outFile.path},
      );
      if (result == 'PERMISSION_REQUIRED') {
        return 'Allow "Install unknown apps" once for VideoEditsPro, then tap Update & Restart again.';
      }
      if (result == 'STARTED') {
        onStatus?.call('Installer launched. Tap Install to finish.');
        return null;
      }
      return 'Downloaded APK to ${outFile.path}';
    }

    if (Platform.isIOS) {
      return 'iOS blocks silent self-install. Open ${info.releaseUrl} (TestFlight / AltStore / App Store) to update.';
    }

    if (Platform.isWindows) {
      final started = await _launchWindowsUpdater(outFile);
      if (started) {
        onStatus?.call('Restarting VideoEditsPro...');
        Future<void>.delayed(const Duration(milliseconds: 800), () => exit(0));
        return null;
      }
      await Process.start(
        'cmd',
        ['/c', 'start', '', outFile.path],
        mode: ProcessStartMode.detached,
      );
      return null;
    }

    if (Platform.isMacOS) {
      final started = await _launchMacOsUpdater(outFile);
      if (started) {
        onStatus?.call('Restarting VideoEditsPro...');
        Future<void>.delayed(const Duration(milliseconds: 800), () => exit(0));
        return null;
      }
      await Process.start('open', [outFile.path], mode: ProcessStartMode.detached);
      return null;
    }

    if (Platform.isLinux) {
      final started = await _launchLinuxUpdater(outFile);
      if (started) {
        onStatus?.call('Restarting VideoEditsPro...');
        Future<void>.delayed(const Duration(milliseconds: 800), () => exit(0));
        return null;
      }
      await Process.start('xdg-open', [outFile.path], mode: ProcessStartMode.detached);
      return null;
    }

    return null;
  } catch (e) {
    return _friendlyError(e);
  }
}

Future<bool> _launchWindowsUpdater(File archive) async {
  try {
    final lower = archive.path.toLowerCase();
    final exePath = Platform.resolvedExecutable;
    final appDir = File(exePath).parent.path;
    if (!lower.endsWith('.zip')) return false;

    final script = File('${Directory.systemTemp.path}\videoeditspro_updater.bat');
    final stageDir = '${Directory.systemTemp.path}\videoeditspro_stage';
    final content = '''@echo off
setlocal
timeout /t 2 /nobreak >nul
if exist "$stageDir" rmdir /s /q "$stageDir"
mkdir "$stageDir"
powershell -NoProfile -Command "Expand-Archive -LiteralPath '${archive.path}' -DestinationPath '$stageDir' -Force"
xcopy "$stageDir\*" "$appDir\" /E /Y /I /Q >nul
start "" "$exePath"
rmdir /s /q "$stageDir" >nul 2>&1
del /q "${archive.path}" >nul 2>&1
del /q "%~f0" >nul 2>&1
''';
    await script.writeAsString(content);
    await Process.start(
      'cmd',
      ['/c', script.path],
      mode: ProcessStartMode.detached,
    );
    return true;
  } catch (_) {
    return false;
  }
}

Future<bool> _launchMacOsUpdater(File archive) async {
  try {
    final lower = archive.path.toLowerCase();
    if (!lower.endsWith('.zip')) return false;
    final exePath = Platform.resolvedExecutable;
    final appIdx = exePath.indexOf('.app/Contents/');
    if (appIdx <= 0) return false;
    final appBundle = exePath.substring(0, appIdx + 4);
    final appParent = File(appBundle).parent.path;

    final script = File('${Directory.systemTemp.path}/videoeditspro_updater.sh');
    final stageDir = '${Directory.systemTemp.path}/videoeditspro_stage';
    final content = '''#!/bin/bash
set -e
sleep 2
rm -rf "$stageDir"
mkdir -p "$stageDir"
ditto -xk "${archive.path}" "$stageDir"
NEW_APP=\$(find "$stageDir" -maxdepth 3 -name "*.app" | head -n 1)
if [ -n "\$NEW_APP" ]; then
  rm -rf "$appBundle"
  mv "\$NEW_APP" "$appParent/"
  TARGET_APP="$appParent/\$(basename "\$NEW_APP")"
  xattr -dr com.apple.quarantine "\$TARGET_APP" 2>/dev/null || true
  open "\$TARGET_APP"
fi
rm -rf "$stageDir" "${archive.path}" "${script.path}"
''';
    await script.writeAsString(content);
    await Process.run('chmod', ['+x', script.path]);
    await Process.start(
      '/bin/bash',
      [script.path],
      mode: ProcessStartMode.detached,
    );
    return true;
  } catch (_) {
    return false;
  }
}

Future<bool> _launchLinuxUpdater(File archive) async {
  try {
    final lower = archive.path.toLowerCase();
    if (!lower.endsWith('.tar.gz') && !lower.endsWith('.tgz')) return false;
    final exePath = Platform.resolvedExecutable;
    final appDir = File(exePath).parent.path;

    final script = File('${Directory.systemTemp.path}/videoeditspro_updater.sh');
    final stageDir = '${Directory.systemTemp.path}/videoeditspro_stage';
    final content = '''#!/bin/bash
set -e
sleep 2
rm -rf "$stageDir"
mkdir -p "$stageDir"
tar -xzf "${archive.path}" -C "$stageDir"
cp -rf "$stageDir"/* "$appDir"/
chmod +x "$exePath" 2>/dev/null || true
nohup "$exePath" >/dev/null 2>&1 &
rm -rf "$stageDir" "${archive.path}" "${script.path}"
''';
    await script.writeAsString(content);
    await Process.run('chmod', ['+x', script.path]);
    await Process.start(
      '/bin/bash',
      [script.path],
      mode: ProcessStartMode.detached,
    );
    return true;
  } catch (_) {
    return false;
  }
}
