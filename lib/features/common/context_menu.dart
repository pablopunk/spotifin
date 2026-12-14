import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'design_system.dart';

const spotifinMenuConstraints = BoxConstraints(minWidth: 196, maxWidth: 224);

RelativeRect spotifinMenuPosition(BuildContext context, Offset globalPosition) {
  final overlay =
      Overlay.of(context, rootOverlay: true).context.findRenderObject()!
          as RenderBox;
  final position = overlay.globalToLocal(globalPosition);
  return RelativeRect.fromLTRB(
    position.dx,
    position.dy,
    overlay.size.width - position.dx,
    overlay.size.height - position.dy,
  );
}

class SpotifinMenuLabel extends StatelessWidget {
  const SpotifinMenuLabel({
    required this.icon,
    required this.label,
    this.destructive = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? SpotifinColors.negative : SpotifinColors.text;
    return Row(
      children: [
        Icon(icon, size: 19, color: color),
        const SizedBox(width: SpotifinSpacing.sm),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

class SpotifinContextMenuRegion extends StatelessWidget {
  const SpotifinContextMenuRegion({
    required this.onOpen,
    required this.child,
    super.key,
  });

  final void Function(Offset globalPosition) onOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onSecondaryTapDown: (details) => onOpen(details.globalPosition),
    onLongPressStart:
        MediaQuery.sizeOf(context).width < SpotifinBreakpoints.mobile
        ? (details) => onOpen(details.globalPosition)
        : null,
    child: child,
  );
}
