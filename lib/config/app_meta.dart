class AppMeta {
  static const String appName = 'CutCraft Studio';
  static const String version = '1.2.31';
  static const String buildNumber = '37';
  static const String fullVersion = '$version+$buildNumber';
  static const String methodChannelName = 'com.cutcraft.video_editor/engine';
  static const String exportProgressChannelName =
      'com.cutcraft.video_editor/export_progress';

  // GitHub Releases Auto-Update Configuration
  // Replace with your GitHub username & repository name before publishing a release tag (e.g. v1.2.31).
  static const String githubRepoOwner = 'shibajidebnath';
  static const String githubRepoName = 'cutcraft_video_editor';
  static const String githubLatestReleaseApi =
      'https://api.github.com/repos/$githubRepoOwner/$githubRepoName/releases/latest';
  static const String githubReleasesPageUrl =
      'https://github.com/$githubRepoOwner/$githubRepoName/releases/latest';
}
