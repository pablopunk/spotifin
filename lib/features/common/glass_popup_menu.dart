import 'package:flutter/material.dart';

import 'context_menu.dart';
import 'glass_anchored_menu.dart';

Future<T?> showGlassPopupMenu<T>({
  required BuildContext anchorContext,
  required List<PopupMenuEntry<T>> items,
  Offset? anchorPoint,
}) => showGlassAnchoredMenu<T>(
  anchorContext: anchorContext,
  anchorPoint: anchorPoint,
  constraints: spotifinMenuConstraints,
  builder: (_) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [for (final entry in items) _GlassMenuEntry(entry)],
  ),
);

class _GlassMenuEntry<T> extends StatelessWidget {
  const _GlassMenuEntry(this.entry);

  final PopupMenuEntry<T> entry;

  @override
  Widget build(BuildContext context) => switch (entry) {
    PopupMenuItem<T>(
      :final value,
      :final enabled,
      :final height,
      :final child,
    ) =>
      InkWell(
        onTap: enabled ? () => Navigator.of(context).pop(value) : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: DefaultTextStyle.merge(
                style: Theme.of(context).textTheme.labelLarge,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    _ => Divider(height: entry.height),
  };
}

class GlassPopupMenuButton<T> extends StatelessWidget {
  const GlassPopupMenuButton({
    required this.itemBuilder,
    required this.onSelected,
    required this.tooltip,
    this.icon,
    this.iconColor,
    super.key,
  });

  final List<PopupMenuEntry<T>> Function(BuildContext context) itemBuilder;
  final ValueChanged<T> onSelected;
  final String tooltip;
  final Widget? icon;
  final Color? iconColor;

  Future<void> _open(BuildContext anchorContext) async {
    final value = await showGlassPopupMenu<T>(
      anchorContext: anchorContext,
      items: itemBuilder(anchorContext),
    );
    if (value != null) onSelected(value);
  }

  @override
  Widget build(BuildContext context) => Builder(
    builder: (anchorContext) => IconButton(
      tooltip: tooltip,
      color: iconColor,
      icon: icon ?? Icon(Icons.adaptive.more),
      onPressed: () => _open(anchorContext),
    ),
  );
}
