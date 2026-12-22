import 'dart:io';

Future<int> getTempCacheSizeBytesImpl() async {
  int total = 0;
  try {
    final tempDir = Directory.systemTemp;
    if (!tempDir.existsSync()) return 0;
    await for (final entity in tempDir.list(followLinks: false)) {
      final name = entity.uri.pathSegments.isNotEmpty
          ? entity.uri.pathSegments.last.toLowerCase()
          : '';
      if (!_isAppTempEntry(name)) continue;
      total += await _entrySize(entity);
    }
  } catch (_) {}
  return total;
}

Future<void> clearTempCacheImpl() async {
  try {
    final tempDir = Directory.systemTemp;
    if (!tempDir.existsSync()) return;
    await for (final entity in tempDir.list(followLinks: false)) {
      final name = entity.uri.pathSegments.isNotEmpty
          ? entity.uri.pathSegments.last.toLowerCase()
          : '';
      if (!_isAppTempEntry(name)) continue;
      try {
        if (entity is File) {
          await entity.delete();
        } else if (entity is Directory) {
          await entity.delete(recursive: true);
        }
      } catch (_) {}
    }
  } catch (_) {}
}

bool _isAppTempEntry(String lowerName) {
  return lowerName.contains('videoeditspro') ||
      lowerName.contains('cutcraft') ||
      lowerName.contains('vdp_') ||
      lowerName.endsWith('.apk') ||
      lowerName.endsWith('.tmp');
}

Future<int> _entrySize(FileSystemEntity entity) async {
  try {
    if (entity is File) return await entity.length();
    if (entity is Directory) {
      int sum = 0;
      await for (final child in entity.list(recursive: true, followLinks: false)) {
        if (child is File) {
          try {
            sum += await child.length();
          } catch (_) {}
        }
      }
      return sum;
    }
  } catch (_) {}
  return 0;
}
