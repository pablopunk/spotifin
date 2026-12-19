import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../storage/database.dart';
import 'design_system.dart';

class GoShuffleButton extends ConsumerWidget {
  const GoShuffleButton({required this.tracks, super.key});

  final List<Track> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = SpotifinChromeTheme.accentOf(context);
    return FilledButton.tonalIcon(
      style: FilledButton.styleFrom(
        foregroundColor: accent,
        backgroundColor: accent.withValues(alpha: .16),
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: SpotifinSpacing.md),
      ),
      onPressed: tracks.isEmpty
          ? null
          : () => ref
                .read(activePlaybackProvider)
                .replaceQueue(tracks, shuffle: true),
      icon: const Icon(Icons.shuffle_rounded),
      label: const Text(
        'Shuffle',
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
