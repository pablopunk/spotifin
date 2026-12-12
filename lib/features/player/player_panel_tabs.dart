import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';

class PlayerPanelTabs extends ConsumerWidget {
  const PlayerPanelTabs({
    this.includePlayer = true,
    this.showLabels = true,
    super.key,
  });

  final bool includePlayer;
  final bool showLabels;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final panels = ref.watch(playerPanelProvider);
    final controller = ref.read(playerPanelProvider.notifier);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (includePlayer)
          PlayerPanelTab(
            tooltip: 'Now playing',
            icon: Icons.album_rounded,
            selected: panels.player,
            onPressed: controller.togglePlayer,
          ),
        PlayerPanelTab(
          tooltip: 'Lyrics',
          label: showLabels ? 'Lyrics' : null,
          icon: Icons.mic_rounded,
          selected: panels.lyrics,
          onPressed: controller.toggleLyrics,
        ),
        PlayerPanelTab(
          tooltip: 'Queue',
          label: showLabels ? 'Queue' : null,
          icon: Icons.segment_rounded,
          selected: panels.queue,
          onPressed: controller.toggleQueue,
        ),
        PlayerPanelTab(
          tooltip: 'History',
          label: showLabels ? 'History' : null,
          icon: Icons.history_rounded,
          selected: panels.history,
          onPressed: controller.toggleHistory,
        ),
      ],
    );
  }
}

class PlayerPanelTab extends StatelessWidget {
  const PlayerPanelTab({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.selected,
    required this.onPressed,
    this.label,
    this.compact = false,
  });

  final String tooltip;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;
  final String? label;
  final bool compact;

  Color get _selectedForeground =>
      compact ? SpotifinColors.accent : SpotifinColors.text;

  Color get _foreground =>
      selected ? _selectedForeground : SpotifinColors.textMuted;

  Color get _background => selected && compact
      ? SpotifinColors.accent.withValues(alpha: .16)
      : Colors.transparent;

  @override
  Widget build(BuildContext context) {
    final label = this.label;
    if (label == null || compact) return _buildIconOnly();
    return Tooltip(
      message: tooltip,
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: _foreground,
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            height: 1,
            leadingDistribution: TextLeadingDistribution.even,
          ),
        ),
        icon: Icon(icon, size: 18),
        label: Text(
          label,
          textHeightBehavior: const TextHeightBehavior(
            applyHeightToFirstAscent: false,
            applyHeightToLastDescent: false,
          ),
        ),
      ),
    );
  }

  Widget _buildIconOnly() => IconButton(
    tooltip: tooltip,
    isSelected: selected,
    onPressed: onPressed,
    visualDensity: VisualDensity.compact,
    color: _foreground,
    style: IconButton.styleFrom(
      backgroundColor: _background,
      minimumSize: compact ? const Size.square(28) : null,
      fixedSize: compact ? const Size.square(28) : null,
      padding: compact ? EdgeInsets.zero : null,
    ),
    icon: Icon(icon, size: compact ? 17 : 19),
  );
}
