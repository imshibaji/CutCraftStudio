import 'auto_update_service.dart';

Future<UpdateInfo?> checkForUpdatePlatform({
  required String apiUrl,
  required String currentVersion,
  required String fallbackReleaseUrl,
}) async {
  return null;
}

Future<String?> downloadAndInstallPlatform(
  UpdateInfo info, {
  void Function(double progress)? onProgress,
}) async {
  return 'Web version updates automatically when you refresh the browser.';
}
