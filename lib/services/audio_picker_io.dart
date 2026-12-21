import 'dart:io';

import 'audio_picker_service.dart';

Future<PickedAudioFile?> pickAudioFileImpl() async {
  try {
    String? path;
    if (Platform.isMacOS) {
      final res = await Process.run('osascript', [
        '-e',
        'POSIX path of (choose file with prompt "Select Audio File" of type {"public.audio"})',
      ]);
      if (res.exitCode == 0) {
        final p = (res.stdout as String).trim();
        if (p.isNotEmpty && File(p).existsSync()) path = p;
      }
    } else if (Platform.isWindows) {
      const ps = "Add-Type -AssemblyName System.Windows.Forms; "
          "\$f = New-Object System.Windows.Forms.OpenFileDialog; "
          "\$f.Title = 'Select Audio File'; "
          "\$f.Filter = 'Audio Files (*.mp3;*.wav;*.m4a;*.aac;*.ogg;*.flac)|*.mp3;*.wav;*.m4a;*.aac;*.ogg;*.flac|All Files (*.*)|*.*'; "
          "if (\$f.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { Write-Output \$f.FileName }";
      final res = await Process.run('powershell', ['-NoProfile', '-Command', ps]);
      if (res.exitCode == 0) {
        final p = (res.stdout as String).trim();
        if (p.isNotEmpty && File(p).existsSync()) path = p;
      }
    } else if (Platform.isLinux) {
      final z = await Process.run('zenity', [
        '--file-selection',
        '--title=Select Audio File',
        '--file-filter=Audio Files | *.mp3 *.wav *.m4a *.aac *.ogg *.flac',
      ]);
      if (z.exitCode == 0) {
        final p = (z.stdout as String).trim();
        if (p.isNotEmpty && File(p).existsSync()) path = p;
      }
    }
    if (path == null) return null;
    final name = path.split(RegExp(r'[/\]')).last;
    return PickedAudioFile(path: path, name: name, durationMs: 30000);
  } catch (_) {
    return null;
  }
}
