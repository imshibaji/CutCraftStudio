class AppMeta {
  static const String appName = 'VideoEditsPro';
  static const String version = '1.3.5';
  static const String buildNumber = '117';
  static const String fullVersion = '$version+$buildNumber';
  static const String methodChannelName = 'com.cutcraft.video_editor/engine';
  static const String exportProgressChannelName =
      'com.cutcraft.video_editor/export_progress';

  // GitHub Releases Auto-Update Configuration (Mobile, Desktop & Web)
  static const String githubRepoOwner = 'imshibaji';
  static const String githubRepoName = 'VideoEditsPro';
  static const String githubRepoUrl =
      'https://github.com/$githubRepoOwner/$githubRepoName';
  static const String githubLatestReleaseApi =
      'https://api.github.com/repos/$githubRepoOwner/$githubRepoName/releases/latest';
  static const String githubReleasesPageUrl =
      'https://github.com/$githubRepoOwner/$githubRepoName/releases/latest';
  static const int autoUpdateCheckIntervalMinutes = 15;
}
