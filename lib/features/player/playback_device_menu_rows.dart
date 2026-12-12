import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../services/cast/cast_device.dart';
import '../../services/jellyfin/remote_session.dart';
import '../common/design_system.dart';

sealed class PlaybackDeviceChoice {
  const PlaybackDeviceChoice();
}

class ThisDeviceChoice extends PlaybackDeviceChoice {
  const ThisDeviceChoice();
}

class RemoteDeviceChoice extends PlaybackDeviceChoice {
  const RemoteDeviceChoice(this.session);

  final RemoteSession session;
}

class CastDeviceChoice extends PlaybackDeviceChoice {
  const CastDeviceChoice(this.device);

  final CastDevice device;
}

class DeviceMenuRow extends StatelessWidget {
  const DeviceMenuRow({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.busy = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? SpotifinColors.accent : SpotifinColors.text;
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: SpotifinSpacing.md,
          vertical: 10,
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: SpotifinSpacing.sm),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge?.copyWith(color: color),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: SpotifinColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
            if (busy)
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (selected)
              const Icon(
                Icons.check_rounded,
                size: 18,
                color: SpotifinColors.accent,
              ),
          ],
        ),
      ),
    );
  }
}

class DeviceMenuSectionLabel extends StatelessWidget {
  const DeviceMenuSectionLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      SpotifinSpacing.md,
      SpotifinSpacing.sm,
      SpotifinSpacing.md,
      2,
    ),
    child: Text(
      label.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall
          ?.copyWith(color: SpotifinColors.textMuted, letterSpacing: .8),
    ),
  );
}

class DeviceMenuHint extends StatelessWidget {
  const DeviceMenuHint(this.text, {this.error = false, super.key});

  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: SpotifinSpacing.md,
      vertical: 8,
    ),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: error ? SpotifinColors.negative : SpotifinColors.textMuted,
      ),
    ),
  );
}
