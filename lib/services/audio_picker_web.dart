// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;

import 'audio_picker_service.dart';

Future<PickedAudioFile?> pickAudioFileImpl() async {
  final completer = Completer<PickedAudioFile?>();
  final input = html.FileUploadInputElement()
    ..accept = 'audio/*,.mp3,.wav,.m4a,.aac,.ogg,.flac,.webm'
    ..multiple = false;

  input.onChange.listen((_) async {
    final files = input.files;
    if (files == null || files.isEmpty) {
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    final file = files.first;
    final blobUrl = html.Url.createObjectUrlFromBlob(file);
    int durationMs = 8000;
    try {
      final audio = html.AudioElement(blobUrl);
      await audio.onLoadedMetadata.first.timeout(const Duration(seconds: 3));
      final sec = audio.duration;
      if (sec.isFinite && sec > 0.2) {
        durationMs = (sec * 1000).round();
      }
    } catch (_) {}

    if (!completer.isCompleted) {
      completer.complete(PickedAudioFile(
        name: file.name,
        path: blobUrl,
        durationMs: durationMs,
      ));
    }
  });

  input.click();
  return completer.future;
}
