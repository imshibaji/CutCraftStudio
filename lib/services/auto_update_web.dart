import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'auto_update_service.dart';

@JS('videoEditsAutoUpdate')
external _JSAutoUpdateBridge? get _webUpdater;

extension type _JSAutoUpdateBridge._(JSObject _) implements JSObject {
  external void checkLatest(String apiUrl, JSFunction onResult);
  external void reloadLatest(String versionTag, JSFunction onDone);
}

Future<UpdateInfo?> checkForUpdatePlatform({
  required String apiUrl,
  required String currentVersion,
  required String fallbackReleaseUrl,
}) async {
  final bridge = _webUpdater;
  if (bridge == null) return null;

  final completer = Completer<String>();
  final cb = ((JSString body) {
    if (!completer.isCompleted) {
      completer.complete(body.toDart);
    }
  }).toJS;

  try {
    bridge.checkLatest(apiUrl, cb);
    final raw = await completer.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () => '',
    );
    if (raw.isEmpty) return null;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final tag = (json['tag_name'] as String?) ?? currentVersion;
    final notes = (json['body'] as String?) ?? '';
    final htmlUrl = (json['html_url'] as String?) ?? fallbackReleaseUrl;
    final assets = (json['assets'] as List<dynamic>? ?? []);

    String? downloadUrl;
    String? assetName;
    for (final item in assets) {
      if (item is! Map<String, dynamic>) continue;
      final name = ((item['name'] as String?) ?? '').toLowerCase();
      final url = item['browser_download_url'] as String?;
      if (url != null && url.isNotEmpty && name.contains('web')) {
        downloadUrl = url;
        assetName = item['name'] as String?;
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
  }
}

Future<String?> downloadAndInstallPlatform(
  UpdateInfo info, {
  void Function(double progress)? onProgress,
  void Function(String status)? onStatus,
}) async {
  final bridge = _webUpdater;
  if (bridge == null) {
    return 'Please refresh the browser tab to load ${info.latestVersion}.';
  }
  onStatus?.call('Clearing cache & reloading ${info.latestVersion}...');
  onProgress?.call(0.6);

  final completer = Completer<void>();
  final onDone = (() {
    if (!completer.isCompleted) completer.complete();
  }).toJS;

  try {
    bridge.reloadLatest(info.latestVersion, onDone);
    await completer.future.timeout(
      const Duration(seconds: 4),
      onTimeout: () {},
    );
    onProgress?.call(1.0);
    return null;
  } catch (_) {
    return 'Please refresh the browser tab to load ${info.latestVersion}.';
  }
}
