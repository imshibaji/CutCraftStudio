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
    client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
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

    String? downloadUrl;
    String? assetName;
    final matchTokens = _platformAssetTokens();
    for (final raw in assets) {
      if (raw is! Map<String, dynamic>) continue;
      final name = ((raw['name'] as String?) ?? '').toLowerCase();
      final url = raw['browser_download_url'] as String?;
      if (url == null || url.isEmpty) continue;
      if (matchTokens.any((tok) => name.contains(tok))) {
        downloadUrl = url;
        assetName = raw['name'] as String?;
        break;
      }
    }

    return UpdateInfo(
      latestVersion: tag,
      currentVersion: currentVersion,
      releaseNotes: notes,
      releaseUrl: htmlUrl,
      downloadUrl: downloadUrl,
      assetName: assetName,
    );
  } catch (_) {
    return null;
  } finally {
    client?.close(force: true);
  }
}

List<String> _platformAssetTokens() {
  if (Platform.isMacOS) return ['macos', '.dmg', '.zip'];
  if (Platform.isWindows) return ['windows', '.exe', '.msi', '.zip'];
  if (Platform.isLinux) return ['linux', '.appimage', '.tar.gz'];
  if (Platform.isAndroid) return ['.apk', 'android'];
  if (Platform.isIOS) return ['.ipa', 'ios'];
  return const [];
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

Future<String?> downloadAndInstallPlatform(
  UpdateInfo info, {
  void Function(double progress)? onProgress,
  void Function(String status)? onStatus,
}) async {
  final url = info.downloadUrl;
  if (url == null || url.isEmpty) {
    return 'No matching installer asset found for this platform. Release: ${info.releaseUrl}';
  }

  HttpClient? client;
  try {
    onStatus?.call('Connecting to GitHub Releases...');
    client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
    final request = await client.getUrl(Uri.parse(url));
    request.followRedirects = true;
    request.maxRedirects = 10;
    request.headers.set(
      HttpHeaders.userAgentHeader,
      '${AppMeta.appName}/${info.currentVersion}',
    );
    final response = await request.close();
    if (response.statusCode != 200) {
      return 'Download failed (HTTP ${response.statusCode})';
    }

    final fileName = info.assetName ?? 'VideoEditsPro_update_package';
    final downloadDir = await _resolveDownloadDir();
    final outFile = File('$downloadDir${Platform.pathSeparator}$fileName');
    if (outFile.existsSync()) {
      try {
        outFile.deleteSync();
      } catch (_) {}
    }

    onStatus?.call('Downloading ${info.latestVersion}...');
    final sink = outFile.openWrite();
    final total = response.contentLength;
    int received = 0;

    await for (final chunk in response) {
      sink.add(chunk);
      received += chunk.length;
      if (total > 0) {
        onProgress?.call((received / total).clamp(0.0, 1.0));
      }
    }
    await sink.close();
    onProgress?.call(1.0);
    onStatus?.call('Installing update...');

    if (Platform.isAndroid) {
      final result = await _nativeChannel.invokeMethod<String>(
        'installApk',
        {'path': outFile.path},
      );
      if (result == 'PERMISSION_REQUIRED') {
        return 'Allow "Install unknown apps" once for VideoEditsPro, then tap Update Now again.';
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
    return 'Update failed: $e';
  } finally {
    client?.close(force: true);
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
