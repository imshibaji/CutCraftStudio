import 'package:image_picker/image_picker.dart';

import 'media_picker_service.dart';

Future<PickedMediaFile?> pickVideoFileImpl() async {
  final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
  if (picked == null) return null;
  return PickedMediaFile(path: picked.path, name: picked.name);
}

Future<PickedMediaFile?> pickImageFileImpl() async {
  final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
  if (picked == null) return null;
  final bytes = await picked.readAsBytes();
  return PickedMediaFile(path: picked.path, name: picked.name, bytes: bytes);
}
