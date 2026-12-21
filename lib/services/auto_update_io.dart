import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'auto_update_service.dart';

Future<UpdateInfo?> checkForUpdatePlatform({
  required String apiUrl,
  required String currentVersion,
  required String fallbackReleaseUrl,
}) async {
  HttpClient? client;
  try {
    client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    final request = await client.getUrl(Uri.parse(apiUrl));
    request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    request.headers.set(HttpHeaders.userAgentHeader, 'CutCraft-Studio/$currentVersion');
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
  if (Platform.isMacOS) return ['macos', '.dmg'];
  if (Platform.isWindows) return ['windows', '.exe', '.msi'];
  if (Platform.isLinux) return ['linux', '.appimage', '.tar.gz'];
  if (Platform.isAndroid) return ['android', '.apk'];
  if (Platform.isIOS) return ['ios', '.ipa'];
  return const [];
}

Future<String?> downloadAndInstallPlatform(
  UpdateInfo info, {
  void Function(double progress)? onProgress,
}) async {
  final url = info.downloadUrl;
  if (url == null || url.isEmpty) {
    return 'No matching installer asset found for this platform. Open release: ${info.releaseUrl}';
  }

  HttpClient? client;
  try {
    client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    final request = await client.getUrl(Uri.parse(url));
    request.headers.set(HttpHeaders.userAgentHeader, 'CutCraft-Studio/${info.currentVersion}');
    final response = await request.close();
    if (response.statusCode != 200) {
      return 'Download failed (HTTP ${response.statusCode})';
    }

    final fileName = info.assetName ?? 'cutcraft_update_package';
    final outFile = File('${Directory.systemTemp.path}/$fileName');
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

    // Launch downloaded installer/archive automatically on Desktop & Android
    if (Platform.isMacOS) {
      await Process.start('open', [outFile.path], mode: ProcessStartMode.detached);
    } else if (Platform.isWindows) {
      await Process.start('cmd', ['/c', 'start', '', outFile.path], mode: ProcessStartMode.detached);
    } else if (Platform.isLinux) {
      await Process.start('xdg-open', [outFile.path], mode: ProcessStartMode.detached);
    } else if (Platform.isAndroid) {
      // System viewer/installer opens the APK when permitted by OS
      return 'Downloaded to ${outFile.path}';
    }
    return null; // Success
  } catch (e) {
    return 'Update failed: $e';
  } finally {
    client?.close(force: true);
  }
}
