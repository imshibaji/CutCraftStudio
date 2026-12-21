class DeviceCapabilities {
  const DeviceCapabilities({
    required this.maxSupportedHeight,
    required this.supportsHevcEncoding,
    required this.supports60Fps4k,
    required this.isNativeEngineAvailable,
    this.deviceModel = 'Unknown Device',
  });

  final int maxSupportedHeight;
  final bool supportsHevcEncoding;
  final bool supports60Fps4k;
  final bool isNativeEngineAvailable;
  final String deviceModel;

  bool supportsPresetHeight(int height) => height <= maxSupportedHeight;

  factory DeviceCapabilities.fromMap(Map<dynamic, dynamic> map) {
    return DeviceCapabilities(
      maxSupportedHeight: (map['maxSupportedHeight'] as num?)?.toInt() ?? 1080,
      supportsHevcEncoding: (map['supportsHevcEncoding'] as bool?) ?? false,
      supports60Fps4k: (map['supports60Fps4k'] as bool?) ?? false,
      isNativeEngineAvailable: true,
      deviceModel: (map['deviceModel'] as String?) ?? 'Native Device',
    );
  }

  /// Safe fallback when running on Web, Desktop, or unit tests.
  factory DeviceCapabilities.fallback({String? label}) {
    return DeviceCapabilities(
      maxSupportedHeight: 2160,
      supportsHevcEncoding: true,
      supports60Fps4k: true,
      isNativeEngineAvailable: false,
      deviceModel: label ?? 'Preview Mode (Simulated Engine)',
    );
  }
}
