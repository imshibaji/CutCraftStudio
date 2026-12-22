import 'platform_video_helper_stub.dart'
    if (dart.library.io) 'platform_video_helper_io.dart'
    if (dart.library.html) 'platform_video_helper_web.dart';

/// Cross-platform abstraction that avoids direct `dart:io` imports on Web.
abstract class PlatformVideoHelper {
  static String get platformLabel => getPlatformLabelImpl();
  static bool get isWeb => isWebImpl();
  static bool get isMobile => isMobileImpl();
  static bool get supportsFileExportPath => supportsFileExportPathImpl();

  static Future<String> createExportOutputPath(
    String presetId, {
    String? customFileName,
  }) =>
      createExportOutputPathImpl(presetId, customFileName: customFileName);

  static bool localFileExists(String path) => localFileExistsImpl(path);
}
