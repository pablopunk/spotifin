import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/state/player_panel_controller.dart';
import '../../services/playback/active_playback.dart';
import 'history_list.dart';
import 'player_lyrics_panel.dart';
import 'player_panel_tabs.dart';
import 'player_queue_panel.dart';

class MiniPlayerPanelTabs extends ConsumerWidget {
  const MiniPlayerPanelTabs({super.key});

  static const _tabs = [
    (PlayerPanel.lyrics, 'Lyrics', Icons.lyrics_outlined),
    (PlayerPanel.queue, 'Queue', Icons.queue_music_rounded),
    (PlayerPanel.history, 'History', Icons.history_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(miniPlayerPanelProvider);
    final controller = ref.read(miniPlayerPanelProvider.notifier);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final (panel, tooltip, icon) in _tabs)
          PlayerPanelTab(
            tooltip: tooltip,
            icon: icon,
            selected: open == panel,
            onPressed: () => controller.toggle(panel),
            compact: true,
          ),
      ],
    );
  }
}

class MiniPlayerPanelView extends StatelessWidget {
  const MiniPlayerPanelView({
    required this.panel,
    required this.active,
    super.key,
  });

  final PlayerPanel panel;
  final ActivePlayback active;

  @override
  Widget build(BuildContext context) {
    final track = active.state.track;
    return switch (panel) {
      PlayerPanel.lyrics when track != null => PlayerLyricsPanel(
        track: track,
        active: active,
      ),
      PlayerPanel.queue => PlayerQueuePanel(active: active),
      PlayerPanel.history => const HistoryList(),
      _ => const SizedBox.shrink(),
    };
  }
}
