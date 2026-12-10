import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../common/ambient_artwork.dart';
import '../common/design_system.dart';
import '../../services/playback/active_playback.dart';
import '../../platform/mini_player_window.dart';
import 'mini_player_artwork_toggle.dart';
import 'mini_player_panels.dart';
import 'playback_position_slider.dart';
import 'player_collection_links.dart';

class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activePlaybackProvider);
    final panel = ref.watch(miniPlayerPanelProvider);
    return AmbientArtworkBackdrop(
      child: ListenableBuilder(
        listenable: active,
        builder: (context, _) => Column(
          children: [
            if (panel != null)
              Expanded(
                child: MiniPlayerPanelView(panel: panel, active: active),
              ),
            SizedBox(
              height: MiniPlayerWindow.size.height,
              child: _DragToMoveWithoutDoubleClickDelay(
                child: Padding(
                  padding: const EdgeInsets.all(SpotifinSpacing.sm),
                  child: _header(context, active),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, ActivePlayback active) {
    final track = active.state.track;
    if (track == null) return const SizedBox.shrink();
    return Row(
      children: [
        MiniPlayerArtworkToggle(itemId: track.albumId ?? track.id, size: 80),
        const SizedBox(width: SpotifinSpacing.sm),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                track.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              PlayerCollectionLinks(
                track: track,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              _MiniTransport(active: active),
              _KnoblessProgress(active: active),
            ],
          ),
        ),
        const SizedBox(width: SpotifinSpacing.xs),
        const MiniPlayerPanelTabs(),
      ],
    );
  }
}

class _MiniTransport extends StatelessWidget {
  const _MiniTransport({required this.active});

  final ActivePlayback active;

  @override
  Widget build(BuildContext context) {
    final playing = active.state.playing;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Previous',
          visualDensity: VisualDensity.compact,
          onPressed: active.previous,
          icon: const Icon(Icons.skip_previous_rounded),
        ),
        IconButton(
          tooltip: playing ? 'Pause' : 'Play',
          visualDensity: VisualDensity.compact,
          onPressed: active.toggle,
          icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
        ),
        IconButton(
          tooltip: 'Next',
          visualDensity: VisualDensity.compact,
          onPressed: active.next,
          icon: const Icon(Icons.skip_next_rounded),
        ),
      ],
    );
  }
}

class _KnoblessProgress extends StatelessWidget {
  const _KnoblessProgress({required this.active});

  final ActivePlayback active;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 12,
    child: SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 3,
        thumbShape: SliderComponentShape.noThumb,
        overlayShape: SliderComponentShape.noOverlay,
        activeTrackColor: SpotifinColors.text,
        inactiveTrackColor: SpotifinColors.controlFill,
        trackShape: const RectangularSliderTrackShape(),
      ),
      child: PlaybackPositionSlider(active: active),
    ),
  );
}

class _DragToMoveWithoutDoubleClickDelay extends StatelessWidget {
  const _DragToMoveWithoutDoubleClickDelay({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onPanStart: (_) => WindowManager.instance.getCurrent()?.startDragging(),
    child: child,
  );
}
