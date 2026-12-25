// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

Future<bool> triggerWebDownloadImpl({
  required String sourceUrl,
  required String fileName,
}) async {
  if (sourceUrl.isEmpty) return false;
  try {
    final anchor = html.AnchorElement(href: sourceUrl)
      ..setAttribute('download', fileName)
      ..style.display = 'none';
    html.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    return true;
  } catch (_) {
    return false;
  }
}

Future<String?> saveToGalleryImpl(String filePath) async {
  // Web compositor automatically triggers a download to the browser Downloads folder.
  return null;
}

Future<String?> openExportLocationImpl(String filePath) async {
  return 'Check your browser Downloads folder for $filePath';
}
