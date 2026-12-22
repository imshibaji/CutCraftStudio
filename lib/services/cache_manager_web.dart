Future<int> getTempCacheSizeBytesImpl() async => 0;

Future<void> clearTempCacheImpl() async {
  // In-memory image/thumbnail caches are cleared by EditorController.clearMemoryCaches().
}
