part of '../editor_screen.dart';

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 72,
        height: 64,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: EditorTheme.textPrimary, size: 22),
            const SizedBox(height: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: EditorTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EqBandSlider extends StatelessWidget {
  const _EqBandSlider({
    required this.label,
    required this.db,
    required this.onChanged,
  });

  final String label;
  final double db;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final sign = db >= 0 ? '+' : '';
    return Row(
      children: [
        SizedBox(
          width: 48,
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary),
          ),
        ),
        Expanded(
          child: Slider(
            min: -12.0,
            max: 12.0,
            value: db.clamp(-12.0, 12.0),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 46,
          child: Text(
            '$sign${db.toStringAsFixed(1)}dB',
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _AppliedFxRow extends StatelessWidget {
  const _AppliedFxRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onEdit,
    required this.onRemove,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: EditorTheme.surfaceElevated,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        leading: Icon(icon, size: 20, color: EditorTheme.accent),
        title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11, color: EditorTheme.textSecondary)),
        onTap: onEdit,
        trailing: IconButton(
          icon: const Icon(Icons.close_rounded, size: 18),
          tooltip: 'Remove effect',
          onPressed: onRemove,
        ),
      ),
    );
  }
}

class _MixerChannelRow extends StatelessWidget {
  const _MixerChannelRow({
    required this.badge,
    required this.title,
    required this.color,
    required this.volume,
    required this.isMuted,
    required this.onVolumeChanged,
    required this.onToggleMute,
  });

  final String badge;
  final String title;
  final Color color;
  final double volume;
  final bool isMuted;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onToggleMute;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: EditorTheme.surfaceElevated,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: color),
              ),
              child: Text(
                badge,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$title  •  ${isMuted ? "MUTED" : "${(volume * 100).round()}%"}',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                  Slider(
                    min: 0.0,
                    max: 2.0,
                    value: isMuted ? 0.0 : volume.clamp(0.0, 2.0),
                    activeColor: color,
                    onChanged: onVolumeChanged,
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(
                isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: isMuted ? Colors.redAccent : color,
                size: 20,
              ),
              onPressed: onToggleMute,
            ),
          ],
        ),
      ),
    );
  }
}
