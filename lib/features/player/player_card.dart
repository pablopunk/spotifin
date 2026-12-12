import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../platform/airplay_control.dart';
import '../../storage/database.dart';
import '../common/glass.dart';
import '../common/artwork.dart';
import '../common/design_system.dart';
import '../common/track_tile.dart';
import 'cast_button.dart';
import 'player_bar_controls.dart';
import 'player_collection_links.dart';
import 'player_panel_tabs.dart';
import 'remote_devices.dart';

class PlayerCard extends ConsumerWidget {
  const PlayerCard({super.key});

  static const _controlsHeight = 252.0;
  static const _minimumArtwork = 96.0;
  static const _wideWidth = 520.0;
  static const _wideMinHeight = 240.0;
  static const _thumbnailSize = 64.0;
  static const _padding = EdgeInsets.fromLTRB(16, 16, 16, 8);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activePlaybackProvider);
    return GlassSurface(
      radius: SpotifinRadii.glass,
      child: Material(
        type: MaterialType.transparency,
        child: ListenableBuilder(
          listenable: active,
          builder: (context, _) {
            final track = active.state.track;
            if (track == null) return const SizedBox.shrink();
            return LayoutBuilder(
              builder: (context, constraints) {
                final bounded = constraints.hasBoundedHeight;
                final controls = [
                  DesktopTransport(active: active),
                  const _CardToolbar(),
                ];
                if (bounded &&
                    constraints.maxWidth >= _wideWidth &&
                    constraints.maxHeight >= _wideMinHeight) {
                  return Padding(
                    padding: _padding,
                    child: Column(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              _FillArtwork(
                                track: track,
                                alignment: Alignment.centerLeft,
                                square: true,
                              ),
                              const SizedBox(width: SpotifinSpacing.md),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _Details(track: track, wide: true),
                                    const SizedBox(height: SpotifinSpacing.xl),
                                    DesktopTransport(
                                      active: active,
                                      showProgress: false,
                                      large: true,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: SpotifinSpacing.md),
                        DesktopTransport(active: active, showControls: false),
                        const _CardToolbar(),
                      ],
                    ),
                  );
                }
                if (bounded &&
                    constraints.maxHeight >=
                        _controlsHeight + _minimumArtwork) {
                  return Padding(
                    padding: _padding,
                    child: Column(
                      children: [
                        Expanded(child: _FillArtwork(track: track)),
                        const SizedBox(height: SpotifinSpacing.sm),
                        _Details(track: track),
                        const SizedBox(height: SpotifinSpacing.xs),
                        ...controls,
                      ],
                    ),
                  );
                }
                final column = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Artwork(
                          itemId: track.albumId ?? track.id,
                          size: _thumbnailSize,
                          borderRadius: SpotifinRadii.small,
                        ),
                        const SizedBox(width: SpotifinSpacing.sm),
                        Expanded(child: _Details(track: track)),
                      ],
                    ),
                    const SizedBox(height: SpotifinSpacing.xs),
                    ...controls,
                  ],
                );
                return Padding(
                  padding: _padding,
                  child: bounded
                      ? SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight:
                                  constraints.maxHeight - _padding.vertical,
                            ),
                            child: Center(child: column),
                          ),
                        )
                      : column,
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _FillArtwork extends StatelessWidget {
  const _FillArtwork({
    required this.track,
    this.alignment = Alignment.bottomCenter,
    this.square = false,
  });

  final Track track;
  final Alignment alignment;
  final bool square;

  @override
  Widget build(BuildContext context) {
    final artwork = LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: alignment,
        child: Artwork(
          itemId: track.albumId ?? track.id,
          size: constraints.biggest.shortestSide,
          borderRadius: SpotifinRadii.card,
        ),
      ),
    );
    return square ? AspectRatio(aspectRatio: 1, child: artwork) : artwork;
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.track, this.wide = false});

  final Track track;
  final bool wide;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: _titleAndLinks(context)),
      TrackMenuButtonWithDownloadStatus(track: track, contextTracks: [track]),
    ],
  );

  Widget _titleAndLinks(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        track.name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: wide
            ? Theme.of(context).textTheme.headlineMedium
            : Theme.of(context).textTheme.titleLarge,
      ),
      SizedBox(height: wide ? SpotifinSpacing.xs : SpotifinSpacing.xxs),
      PlayerCollectionLinks(
        track: track,
        stacked: wide,
        style: wide
            ? Theme.of(context).textTheme.bodyMedium
            : Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}

class _CardToolbar extends StatelessWidget {
  const _CardToolbar();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CastButton(),
          const RemoteDeviceButton(),
          if (AirPlayControl.isSupported) const AirPlayControl(),
        ],
      ),
      const PlayerPanelTabs(includePlayer: false, showLabels: false),
    ],
  );
}
