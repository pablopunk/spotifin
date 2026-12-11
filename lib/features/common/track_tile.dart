import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../services/playback/active_playback.dart';
import '../../storage/database.dart';
import 'artist_links.dart';
import 'artwork.dart';
import 'context_menu.dart';
import 'design_system.dart';
import 'mobile_track_queue_actions.dart';
import 'glass_overlays.dart';

class TrackTile extends ConsumerStatefulWidget {
  const TrackTile({
    required this.track,
    required this.contextTracks,
    this.showAlbum = true,
    super.key,
  });

  final Track track;
  final List<Track> contextTracks;
  final bool showAlbum;

  @override
  ConsumerState<TrackTile> createState() => _TrackTileState();
}

class _TrackTileState extends ConsumerState<TrackTile> {
  var _hovered = false;

  Future<void> _runQueueAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final downloadStatus = ref
        .watch(downloadStatusesProvider)
        .value?[widget.track.id];
    final owner = ref.watch(activePlaybackProvider);
    final tile = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: ListenableBuilder(
        listenable: owner,
        builder: (context, _) {
          final state = owner.state;
          final active = state.track?.id == widget.track.id;
          return TrackTileContent(
            track: widget.track,
            contextTracks: widget.contextTracks,
            showAlbum: widget.showAlbum,
            downloadStatus: downloadStatus,
            active: active,
            playing: state.playing,
            hovered: _hovered,
            onRowTap: () => _runQueueAction(
              () => owner.playTrack(widget.track, widget.contextTracks),
            ),
            onArtworkTap: () => active
                ? _runQueueAction(owner.toggle)
                : _runQueueAction(
                    () => owner.playTrack(widget.track, widget.contextTracks),
                  ),
          );
        },
      ),
    );
    final trackWithMenu = TrackContextMenu(
      track: widget.track,
      contextTracks: widget.contextTracks,
      child: DraggableTrack(track: widget.track, child: tile),
    );
    return MediaQuery.sizeOf(context).width < SpotifinBreakpoints.mobile
        ? MobileTrackQueueActions(track: widget.track, child: trackWithMenu)
        : trackWithMenu;
  }
}

class TrackTileContent extends StatelessWidget {
  const TrackTileContent({
    required this.track,
    required this.contextTracks,
    required this.downloadStatus,
    required this.active,
    required this.playing,
    required this.hovered,
    required this.onRowTap,
    required this.onArtworkTap,
    this.showAlbum = true,
    super.key,
  });

  final Track track;
  final List<Track> contextTracks;
  final String? downloadStatus;
  final bool active;
  final bool playing;
  final bool hovered;
  final VoidCallback onRowTap;
  final VoidCallback onArtworkTap;
  final bool showAlbum;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: active,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: SpotifinSpacing.sm),
      child: Material(
        color: hovered ? SpotifinColors.glassFill : Colors.transparent,
        borderRadius: BorderRadius.circular(SpotifinRadii.small),
        child: Row(
          children: [
            Expanded(
              child: ListTile(
                hoverColor: Colors.transparent,
                minTileHeight: 64,
                contentPadding: const EdgeInsets.only(left: SpotifinSpacing.xs),
                leading: SizedBox.square(
                  dimension: 48,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(SpotifinRadii.small),
                    child: Stack(
                      children: [
                        Artwork(
                          itemId: track.albumId ?? track.id,
                          size: 48,
                          borderRadius: 0,
                        ),
                        if (hovered || active)
                          Positioned.fill(
                            child: ColoredBox(
                              color: const Color(0x99000000),
                              child: IconButton(
                                tooltip: active
                                    ? (playing ? 'Pause' : 'Play')
                                    : 'Play',
                                padding: EdgeInsets.zero,
                                onPressed: onArtworkTap,
                                icon: Icon(
                                  active && playing
                                      ? Icons.graphic_eq_rounded
                                      : Icons.play_arrow_rounded,
                                  color: active
                                      ? SpotifinColors.accent
                                      : Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        track.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: active ? SpotifinColors.accent : null,
                        ),
                      ),
                    ),
                    if (downloadStatus == 'complete' ||
                        downloadStatus == 'queued' ||
                        downloadStatus == 'downloading') ...[
                      const SizedBox(width: SpotifinSpacing.xxs),
                      _DownloadIndicator(status: downloadStatus),
                    ],
                  ],
                ),
                subtitle: TrackSubtitle(
                  track: track,
                  showAlbum: showAlbum,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                onTap: onRowTap,
              ),
            ),
            TrackMenuButton(
              track: track,
              contextTracks: contextTracks,
              downloadStatus: downloadStatus,
            ),
          ],
        ),
      ),
    ),
  );
}

enum _TrackAction {
  favorite,
  playlist,
  playNext,
  queue,
  startRadio,
  download,
  removeDownload,
  delete,
}

class _DownloadIndicator extends StatelessWidget {
  const _DownloadIndicator({required this.status});

  final String? status;

  @override
  Widget build(BuildContext context) {
    if (status == 'complete') {
      return const Tooltip(
        message: 'Downloaded on this device',
        child: Icon(
          Icons.download_done_rounded,
          size: 19,
          color: SpotifinColors.accent,
        ),
      );
    }
    if (status == 'queued' || status == 'downloading') {
      return const Padding(
        padding: EdgeInsets.all(3),
        child: SizedBox.square(
          dimension: 13,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class TrackContextMenu extends ConsumerWidget {
  const TrackContextMenu({
    required this.track,
    required this.contextTracks,
    required this.child,
    super.key,
  });

  final Track track;
  final List<Track> contextTracks;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onSecondaryTapDown: (details) => _showTrackMenu(
      context,
      ref,
      track,
      contextTracks,
      details.globalPosition,
    ),
    onLongPressStart:
        MediaQuery.sizeOf(context).width < SpotifinBreakpoints.mobile
        ? (details) => _showTrackMenu(
            context,
            ref,
            track,
            contextTracks,
            details.globalPosition,
          )
        : null,
    child: child,
  );
}

class TrackMenuButton extends ConsumerWidget {
  const TrackMenuButton({
    required this.track,
    required this.contextTracks,
    required this.downloadStatus,
    super.key,
  });

  final Track track;
  final List<Track> contextTracks;
  final String? downloadStatus;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      PopupMenuButton<_TrackAction>(
        useRootNavigator: true,
        color: SpotifinColors.raised,
        constraints: spotifinMenuConstraints,
        tooltip: 'More options',
        onSelected: (action) =>
            _handleTrackAction(context, ref, track, contextTracks, action),
        itemBuilder: (_) => _trackMenuItems(track, downloadStatus),
      );
}

class TrackMenuButtonWithDownloadStatus extends ConsumerWidget {
  const TrackMenuButtonWithDownloadStatus({
    required this.track,
    required this.contextTracks,
    super.key,
  });

  final Track track;
  final List<Track> contextTracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TrackMenuButton(
    track: track,
    contextTracks: contextTracks,
    downloadStatus: ref.watch(downloadStatusesProvider).value?[track.id],
  );
}

List<PopupMenuEntry<_TrackAction>> _trackMenuItems(
  Track track,
  String? downloadStatus,
) => [
  PopupMenuItem(
    height: 40,
    value: _TrackAction.favorite,
    child: SpotifinMenuLabel(
      icon: track.favorite ? Icons.favorite : Icons.favorite_border,
      label: track.favorite ? 'Remove favorite' : 'Favorite',
    ),
  ),
  const PopupMenuItem(
    height: 40,
    value: _TrackAction.playlist,
    child: SpotifinMenuLabel(
      icon: Icons.library_add_rounded,
      label: 'Add to playlist',
    ),
  ),
  const PopupMenuItem(
    height: 40,
    value: _TrackAction.playNext,
    child: SpotifinMenuLabel(
      icon: Icons.queue_play_next_rounded,
      label: 'Play next',
    ),
  ),
  const PopupMenuItem(
    height: 40,
    value: _TrackAction.queue,
    child: SpotifinMenuLabel(
      icon: Icons.playlist_add_rounded,
      label: 'Add to queue',
    ),
  ),
  const PopupMenuItem(
    height: 40,
    value: _TrackAction.startRadio,
    child: SpotifinMenuLabel(icon: Icons.radio_rounded, label: 'Start radio'),
  ),
  PopupMenuItem(
    height: 40,
    value: downloadStatus == 'complete'
        ? _TrackAction.removeDownload
        : _TrackAction.download,
    child: SpotifinMenuLabel(
      icon: downloadStatus == 'complete'
          ? Icons.download_done_rounded
          : Icons.download_rounded,
      label: downloadStatus == 'complete' ? 'Remove download' : 'Download',
    ),
  ),
  const PopupMenuDivider(height: 9),
  const PopupMenuItem(
    height: 40,
    value: _TrackAction.delete,
    child: SpotifinMenuLabel(
      icon: Icons.delete_forever_rounded,
      label: 'Delete permanently',
      destructive: true,
    ),
  ),
];

Future<void> _showTrackMenu(
  BuildContext context,
  WidgetRef ref,
  Track track,
  List<Track> contextTracks,
  Offset globalPosition,
) async {
  final action = await showMenu<_TrackAction>(
    context: context,
    useRootNavigator: true,
    color: SpotifinColors.raised,
    constraints: spotifinMenuConstraints,
    position: spotifinMenuPosition(context, globalPosition),
    items: _trackMenuItems(
      track,
      ref.read(downloadStatusesProvider).value?[track.id],
    ),
  );
  if (action != null && context.mounted) {
    await _handleTrackAction(context, ref, track, contextTracks, action);
  }
}

Future<void> _handleTrackAction(
  BuildContext context,
  WidgetRef ref,
  Track track,
  List<Track> contextTracks,
  _TrackAction action,
) async {
  if (action == _TrackAction.favorite) {
    await ref
        .read(appControllerProvider.notifier)
        .toggleFavorite(track.id, !track.favorite);
  } else if (action == _TrackAction.queue) {
    await _guardedQueueAction(context, ref, (owner) => owner.addToQueue(track));
  } else if (action == _TrackAction.playNext) {
    await _guardedQueueAction(
      context,
      ref,
      (owner) => owner.addNextToQueue([track]),
    );
  } else if (action == _TrackAction.startRadio) {
    await _guardedQueueAction(
      context,
      ref,
      (owner) => _startRadio(ref, owner, track),
    );
  } else if (action == _TrackAction.download) {
    final app = ref.read(appControllerProvider);
    if (app.session != null) {
      await ref
          .read(downloadProvider)
          .download(app.session!, track, small: app.smallDownloads);
    }
  } else if (action == _TrackAction.removeDownload) {
    await _removeDownload(context, ref, track);
  } else if (action == _TrackAction.playlist) {
    await _addToPlaylist(context, ref, track);
  } else if (action == _TrackAction.delete) {
    await _deleteTrack(context, ref, track);
  }
}

Future<void> _startRadio(
  WidgetRef ref,
  ActivePlayback owner,
  Track track,
) async {
  final radio = await ref
      .read(radioServiceProvider)
      .queueFor(track, ref.read(appControllerProvider).session);
  if (owner.state.track?.id == track.id) {
    await owner.replaceUpcoming(
      radio.where((item) => item.id != track.id).toList(),
    );
  } else {
    await owner.playTrack(track, radio);
  }
}

/// Runs an owner queue action, surfacing failures with the existing
/// visible error pattern instead of an unhandled future.
Future<void> _guardedQueueAction(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function(ActivePlayback owner) action,
) async {
  try {
    await action(ref.read(activePlaybackProvider));
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$error')));
  }
}

Future<void> _removeDownload(
  BuildContext context,
  WidgetRef ref,
  Track track,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => GlassAlertDialog(
      title: const Text('Remove download?'),
      content: Text(
        '“${track.name}” will be removed from this device. It will stay in '
        'your Jellyfin library.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  if (confirmed == true) await ref.read(downloadProvider).remove(track.id);
}

Future<void> _addToPlaylist(
  BuildContext context,
  WidgetRef ref,
  Track track,
) async {
  final playlists = await ref
      .read(databaseProvider)
      .select(ref.read(databaseProvider).playlists)
      .get();
  if (!context.mounted) return;
  if (playlists.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Create a playlist from the sidebar first.'),
      ),
    );
    return;
  }
  final selected = await showDialog<String>(
    context: context,
    builder: (context) => GlassSimpleDialog(
      title: const Text('Add to playlist'),
      children: playlists
          .map(
            (playlist) => SimpleDialogOption(
              onPressed: () => Navigator.pop(context, playlist.id),
              child: Text(playlist.name),
            ),
          )
          .toList(),
    ),
  );
  if (selected != null) {
    await ref
        .read(appControllerProvider.notifier)
        .addToPlaylist(selected, track.id);
  }
}

Future<void> _deleteTrack(
  BuildContext context,
  WidgetRef ref,
  Track track,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => GlassAlertDialog(
      title: const Text('Delete song permanently?'),
      content: Text(
        '“${track.name}” will be deleted from Jellyfin and its storage. '
        'This cannot be undone.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: SpotifinColors.negative,
            foregroundColor: SpotifinColors.voidBlack,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await ref.read(appControllerProvider.notifier).deleteTrack(track.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Deleted “${track.name}”.')));
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not delete “${track.name}”: $error')),
    );
  }
}

class DraggableTrack extends StatelessWidget {
  const DraggableTrack({required this.track, required this.child, super.key});

  final Track track;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < SpotifinBreakpoints.extendedRail) {
      return child;
    }
    return Draggable<Track>(
      data: track,
      feedback: Material(
        color: SpotifinColors.raised,
        elevation: 8,
        borderRadius: BorderRadius.circular(SpotifinRadii.small),
        child: SizedBox(
          width: 240,
          child: ListTile(
            leading: const Icon(Icons.music_note_rounded),
            title: Text(track.name, maxLines: 1),
            subtitle: Text(track.artist, maxLines: 1),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.45, child: child),
      child: child,
    );
  }
}
