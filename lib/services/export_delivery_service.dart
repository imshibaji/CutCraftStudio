import 'export_delivery_io.dart'
    if (dart.library.html) 'export_delivery_web.dart' as impl;

class ExportDeliveryService {
  const ExportDeliveryService._();

  /// Triggers an automatic browser download on Web when export completes.
  /// Returns true if a download was triggered.
  static Future<bool> triggerWebDownload({
    required String sourceUrl,
    required String fileName,
  }) =>
      impl.triggerWebDownloadImpl(sourceUrl: sourceUrl, fileName: fileName);

  /// Reveals / opens the exported file or its containing folder on Desktop (macOS/Windows/Linux).
  /// Returns null on success, or an error/guidance message otherwise.
  static Future<String?> openExportLocation(String filePath) =>
      impl.openExportLocationImpl(filePath);
}
