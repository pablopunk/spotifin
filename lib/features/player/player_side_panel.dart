import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../app/providers.dart';
import '../../app/state/player_panel_controller.dart';
import '../../app/theme.dart';
import '../../services/playback/active_playback.dart';
import '../../storage/database.dart';
import '../common/artwork.dart';
import '../common/glass.dart';
import '../common/design_system.dart';
import '../common/track_tile.dart';
import 'history_list.dart';
import 'playback_position_slider.dart';
import 'player_collection_links.dart';
import 'player_lyrics_panel.dart';
import 'player_queue_panel.dart';

class PlayerSidePanel extends ConsumerWidget {
  const PlayerSidePanel({this.pinnedPlayer = false, super.key});

  static const _narrowWidth = 560.0;
  static const _pinnedPlayerMaxOpen = 1;

  final bool pinnedPlayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activePlaybackProvider);
    final allPanels = ref.watch(playerPanelProvider);
    final panels = pinnedPlayer ? allPanels.withoutPlayer : allPanels;
    final panelController = ref.read(playerPanelProvider.notifier);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxOpen = pinnedPlayer
            ? _pinnedPlayerMaxOpen
            : constraints.maxWidth < _narrowWidth
            ? 2
            : 4;
        if (panels.openPanels.length > maxOpen) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => pinnedPlayer
                ? panelController.constrainOthersTo(maxOpen)
                : panelController.constrainTo(maxOpen),
          );
        }
        return Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              Expanded(
                child: ListenableBuilder(
                  listenable: active,
                  builder: (context, _) {
                    final track = active.state.track;
                    if (track == null) {
                      return const SpotifinEmptyState(
                        icon: Icons.music_note_rounded,
                        title: 'Nothing playing',
                      );
                    }
                    return _ResponsivePanelSections(
                      panels: panels,
                      controller: panelController,
                      track: track,
                      active: active,
                      useQuadrants: maxOpen == 4,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ResponsivePanelSections extends StatelessWidget {
  const _ResponsivePanelSections({
    required this.panels,
    required this.controller,
    required this.track,
    required this.active,
    required this.useQuadrants,
  });

  final PlayerPanelState panels;
  final PlayerPanelController controller;
  final Track track;
  final ActivePlayback active;
  final bool useQuadrants;

  @override
  Widget build(BuildContext context) {
    final sections = _activeSections(panels.displayPanels);
    return useQuadrants
        ? _QuadrantPanelSections(sections: sections)
        : _VerticalPanelSections(sections: sections);
  }

  List<Widget> _activeSections(Iterable<PlayerPanel> candidates) => candidates
      .where(panels.openPanels.contains)
      .map(_section)
      .toList(growable: false);

  Widget _section(PlayerPanel panel) => switch (panel) {
    PlayerPanel.player => _PanelSection(
      title: 'Now playing',
      onClose: controller.togglePlayer,
      child: _PlayerPanel(track: track, active: active),
    ),
    PlayerPanel.lyrics => _PanelSection(
      title: 'Lyrics',
      onClose: controller.toggleLyrics,
      child: PlayerLyricsPanel(track: track, active: active),
    ),
    PlayerPanel.queue => _PanelSection(
      title: 'Queue',
      onClose: controller.toggleQueue,
      child: PlayerQueuePanel(active: active),
    ),
    PlayerPanel.history => _PanelSection(
      title: 'History',
      onClose: controller.toggleHistory,
      child: const HistoryList(),
    ),
  };
}

class _VerticalPanelSections extends StatelessWidget {
  const _VerticalPanelSections({required this.sections});

  final List<Widget> sections;

  @override
  Widget build(BuildContext context) {
    if (sections.isEmpty) return const SizedBox.shrink();
    if (sections.length < 2) {
      return _PanelCard(child: sections.single);
    }
    return Column(
      children: [
        Expanded(child: _PanelCard(child: sections.first)),
        const SizedBox(height: SpotifinSpacing.xs),
        Expanded(child: _PanelCard(child: sections.last)),
      ],
    );
  }
}

class _QuadrantPanelSections extends StatelessWidget {
  const _QuadrantPanelSections({required this.sections});

  final List<Widget> sections;

  @override
  Widget build(BuildContext context) {
    if (sections.isEmpty) return const SizedBox.shrink();
    if (sections.length == 1) return _PanelCard(child: sections.single);
    if (sections.length == 2) return _QuadrantRow(sections: sections);
    final top = sections.take(2).toList(growable: false);
    final bottom = sections.skip(2).toList(growable: false);
    return Column(
      children: [
        Expanded(child: _QuadrantRow(sections: top)),
        const SizedBox(height: SpotifinSpacing.xs),
        Expanded(child: _QuadrantRow(sections: bottom)),
      ],
    );
  }
}

class _QuadrantRow extends StatelessWidget {
  const _QuadrantRow({required this.sections});

  final List<Widget> sections;

  @override
  Widget build(BuildContext context) {
    if (sections.isEmpty) return const SizedBox.shrink();
    if (sections.length < 2) {
      return _PanelCard(child: sections.single);
    }
    return Row(
      children: [
        Expanded(child: _PanelCard(child: sections.first)),
        const SizedBox(width: SpotifinSpacing.xs),
        Expanded(child: _PanelCard(child: sections.last)),
      ],
    );
  }
}

class _PanelCard extends StatelessWidget {
  const _PanelCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: SpotifinRadii.glass,
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class _PanelSection extends StatelessWidget {
  const _PanelSection({
    required this.title,
    required this.onClose,
    required this.child,
  });

  final String title;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
        child: Row(
          children: [
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleSmall),
            ),
            IconButton(
              tooltip: 'Close $title',
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded),
              iconSize: 17,
              color: SpotifinColors.textMuted,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
      Expanded(child: child),
    ],
  );
}

class _PlayerPanel extends StatelessWidget {
  const _PlayerPanel({required this.track, required this.active});

  static const _detailsOnlyHeight = 280.0;
  static const _minimumArtwork = 56.0;

  final Track track;
  final ActivePlayback active;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final details = _details(context);
      const padding = EdgeInsets.fromLTRB(24, 8, 24, 8);
      if (constraints.maxHeight < _detailsOnlyHeight) {
        return SingleChildScrollView(
          padding: padding,
          child: Column(children: details),
        );
      }
      return Padding(
        padding: padding,
        child: Column(
          children: [
            Expanded(child: _artwork()),
            const SizedBox(height: SpotifinSpacing.sm),
            ...details,
          ],
        ),
      );
    },
  );

  Widget _artwork() => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.biggest.shortestSide;
      if (side < _minimumArtwork) return const SizedBox.shrink();
      return Align(
        alignment: Alignment.bottomCenter,
        child: Artwork(
          itemId: track.albumId ?? track.id,
          size: side,
          borderRadius: SpotifinRadii.card,
        ),
      );
    },
  );

  List<Widget> _details(BuildContext context) {
    final state = active.state;
    final canShuffle = state.capabilities.contains(PlaybackCapability.shuffle);
    final canRepeat = state.capabilities.contains(PlaybackCapability.repeat);
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              track.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          TrackMenuButtonWithDownloadStatus(
            track: track,
            contextTracks: state.queue,
          ),
        ],
      ),
      const SizedBox(height: SpotifinSpacing.xxs),
      Align(
        alignment: Alignment.centerLeft,
        child: PlayerCollectionLinks(
          track: track,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
      const SizedBox(height: SpotifinSpacing.xs),
      _PanelProgress(active: active),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _ActiveControl(
            tooltip: 'Shuffle',
            active: state.shuffle,
            onPressed: canShuffle ? active.toggleShuffle : null,
            icon: Icons.shuffle_rounded,
          ),
          IconButton(
            tooltip: 'Previous',
            iconSize: 32,
            onPressed: active.previous,
            icon: const Icon(Icons.skip_previous_rounded),
          ),
          SpotifinPlayButton(
            onPressed: active.toggle,
            playing: state.playing,
            large: true,
          ),
          IconButton(
            tooltip: 'Next',
            iconSize: 32,
            onPressed: active.next,
            icon: const Icon(Icons.skip_next_rounded),
          ),
          _ActiveControl(
            tooltip: 'Repeat',
            active: state.repeatMode != LoopMode.off,
            onPressed: canRepeat ? active.cycleRepeat : null,
            icon: state.repeatMode == LoopMode.one
                ? Icons.repeat_one_rounded
                : Icons.repeat_rounded,
          ),
        ],
      ),
    ];
  }
}

class _ActiveControl extends StatelessWidget {
  const _ActiveControl({
    required this.tooltip,
    required this.active,
    required this.onPressed,
    required this.icon,
  });

  final String tooltip;
  final bool active;
  final VoidCallback? onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    color: active ? SpotifinColors.accent : SpotifinColors.textMuted,
    onPressed: onPressed,
    icon: Icon(icon),
  );
}

class _PanelProgress extends StatelessWidget {
  const _PanelProgress({required this.active});

  final ActivePlayback active;

  @override
  Widget build(BuildContext context) {
    final state = active.state;
    final position = state.position;
    final duration = state.duration ?? Duration.zero;
    return Column(
      children: [
        PlaybackPositionSlider(active: active),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_time(position), style: Theme.of(context).textTheme.bodySmall),
            Text(_time(duration), style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}

String _time(Duration value) {
  final minutes = value.inMinutes;
  final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
