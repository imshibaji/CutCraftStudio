part of '../home_screen.dart';

extension _HomeActionsExt on _HomeScreenState {
  Future<void> _pickVideoAndOpenEditor() async {
    if (_isPicking || _openingProjectId != null) return;
    _updateState(() => _isPicking = true);
    try {
      final PickedMediaFile? file = await MediaPickerService.pickVideoFile();
      if (file == null || !mounted) return;
      final controller = context.read<EditorController>();
      await controller.createProjectFromVideo(file.path, name: file.name);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const EditorScreen()),
      );
    } finally {
      if (mounted) _updateState(() => _isPicking = false);
    }
  }

  Future<void> _openDraft(VideoProject project) async {
    if (_openingProjectId != null || _isPicking) return;
    _updateState(() => _openingProjectId = project.id);
    try {
      final controller = context.read<EditorController>();
      await controller.openProject(project);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const EditorScreen()),
      );
    } finally {
      if (mounted) {
        _updateState(() => _openingProjectId = null);
      }
    }
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

}
