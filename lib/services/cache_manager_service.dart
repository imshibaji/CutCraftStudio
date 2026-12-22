import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config/app_meta.dart';
import 'cache_manager_io.dart'
    if (dart.library.html) 'cache_manager_web.dart' as impl;

class CacheClearResult {
  const CacheClearResult({
    required this.freedBytes,
    required this.remainingBytes,
  });

  final int freedBytes;
  final int remainingBytes;

  double get freedMb => freedBytes / (1024 * 1024);
  double get remainingMb => remainingBytes / (1024 * 1024);
}

class CacheManagerService {
  const CacheManagerService._();

  static const MethodChannel _channel = MethodChannel(AppMeta.methodChannelName);

  static Future<int> getCacheSizeBytes() async {
    int total = 0;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final nativeBytes = await _channel.invokeMethod<int>('getCacheSizeBytes');
        total += nativeBytes ?? 0;
      } catch (_) {}
    }
    total += await impl.getTempCacheSizeBytesImpl();
    return total;
  }

  static Future<CacheClearResult> clearAllCaches() async {
    final before = await getCacheSizeBytes();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod<void>('clearAppCache');
      } catch (_) {}
    }
    await impl.clearTempCacheImpl();
    final after = await getCacheSizeBytes();
    final freed = before > after ? (before - after) : before;
    return CacheClearResult(freedBytes: freed, remainingBytes: after);
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0.0 MB';
    final mb = bytes / (1024 * 1024);
    if (mb < 0.1) {
      final kb = bytes / 1024;
      return '${kb.toStringAsFixed(0)} KB';
    }
    return '${mb.toStringAsFixed(1)} MB';
  }
}
