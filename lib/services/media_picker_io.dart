import 'dart:io';

import 'package:image_picker/image_picker.dart';

import 'media_picker_service.dart';

Future<String?> _pickDesktopFile({
  required String title,
  required List<String> extensions,
  required String macUtiType,
}) async {
  try {
    if (Platform.isMacOS) {
      final script = 'POSIX path of (choose file with prompt "$title" of type {"$macUtiType"})';
      final res = await Process.run('osascript', ['-e', script]);
      if (res.exitCode == 0) {
        final p = (res.stdout as String).trim();
        if (p.isNotEmpty && File(p).existsSync()) return p;
      }
      return null;
    }
    if (Platform.isWindows) {
      final pattern = extensions.map((e) => '*.$e').join(';');
      final ps = "Add-Type -AssemblyName System.Windows.Forms; "
          "\$f = New-Object System.Windows.Forms.OpenFileDialog; "
          "\$f.Title = '$title'; "
          "\$f.Filter = 'Media Files ($pattern)|$pattern|All Files (*.*)|*.*'; "
          "if (\$f.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { Write-Output \$f.FileName }";
      final res = await Process.run('powershell', ['-NoProfile', '-Command', ps]);
      if (res.exitCode == 0) {
        final p = (res.stdout as String).trim();
        if (p.isNotEmpty && File(p).existsSync()) return p;
      }
      return null;
    }
    if (Platform.isLinux) {
      final filter = extensions.map((e) => '*.$e').join(' ');
      final z = await Process.run('zenity', [
        '--file-selection',
        '--title=$title',
        '--file-filter=Media Files | $filter',
      ]);
      if (z.exitCode == 0) {
        final p = (z.stdout as String).trim();
        if (p.isNotEmpty && File(p).existsSync()) return p;
      }
      final k = await Process.run('kdialog', ['--getopenfilename', '.', filter]);
      if (k.exitCode == 0) {
        final p = (k.stdout as String).trim();
        if (p.isNotEmpty && File(p).existsSync()) return p;
      }
      return null;
    }
  } catch (_) {}
  return null;
}

String _basename(String path) => path.split(RegExp(r'[/\]')).last;

Future<PickedMediaFile?> pickVideoFileImpl() async {
  if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
    final path = await _pickDesktopFile(
      title: 'Select Video File',
      extensions: const ['mp4', 'mov', 'mkv', 'avi', 'webm', 'm4v'],
      macUtiType: 'public.movie',
    );
    if (path == null) return null;
    return PickedMediaFile(path: path, name: _basename(path));
  }
  final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
  if (picked == null) return null;
  return PickedMediaFile(path: picked.path, name: picked.name);
}

Future<PickedMediaFile?> pickImageFileImpl() async {
  if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
    final path = await _pickDesktopFile(
      title: 'Select Image File',
      extensions: const ['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp'],
      macUtiType: 'public.image',
    );
    if (path == null) return null;
    final bytes = await File(path).readAsBytes();
    return PickedMediaFile(path: path, name: _basename(path), bytes: bytes);
  }
  final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
  if (picked == null) return null;
  final bytes = await picked.readAsBytes();
  return PickedMediaFile(path: picked.path, name: picked.name, bytes: bytes);
}
