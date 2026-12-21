import 'dart:typed_data';

import 'media_picker_io.dart'
    if (dart.library.html) 'media_picker_web.dart';

class PickedMediaFile {
  const PickedMediaFile({
    required this.path,
    required this.name,
    this.bytes,
  });

  final String path;
  final String name;
  final Uint8List? bytes;
}

class MediaPickerService {
  MediaPickerService._();

  static Future<PickedMediaFile?> pickVideoFile() => pickVideoFileImpl();

  static Future<PickedMediaFile?> pickImageFile() => pickImageFileImpl();
}
