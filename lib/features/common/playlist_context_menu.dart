import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/state/sidebar_collections.dart';
import '../../storage/database.dart';
import 'context_menu.dart';
import 'glass_popup_menu.dart';
import 'playlist_actions.dart';
import 'sidebar_collection_drag.dart';

class PlaylistContextMenu extends ConsumerWidget {
  const PlaylistContextMenu({
    required this.playlist,
    required this.tracks,
    required this.child,
    super.key,
  });

  final Playlist playlist;
  final List<Track> tracks;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SidebarCollectionDrag(
    collection: SidebarCollection.playlist(playlist),
    child: SpotifinContextMenuRegion(
      onOpen: (pointerPosition) => _showMenu(context, ref, pointerPosition),
      child: child,
    ),
  );

  List<PopupMenuEntry<_PlaylistAction>> _items(bool pinned) => [
    const PopupMenuItem(
      height: 40,
      value: _PlaylistAction.play,
      child: SpotifinMenuLabel(icon: Icons.play_arrow_rounded, label: 'Play'),
    ),
    const PopupMenuItem(
      height: 40,
      value: _PlaylistAction.playNext,
      child: SpotifinMenuLabel(
        icon: Icons.queue_play_next_rounded,
        label: 'Play next',
      ),
    ),
    const PopupMenuItem(
      height: 40,
      value: _PlaylistAction.queue,
      child: SpotifinMenuLabel(
        icon: Icons.playlist_add_rounded,
        label: 'Add to queue',
      ),
    ),
    const PopupMenuItem(
      height: 40,
      value: _PlaylistAction.download,
      child: SpotifinMenuLabel(icon: Icons.download_rounded, label: 'Download'),
    ),
    PopupMenuItem(
      height: 40,
      value: _PlaylistAction.sidebar,
      child: SpotifinMenuLabel(
        icon: Icons.push_pin_outlined,
        label: pinned ? 'Remove from sidebar' : 'Pin to sidebar',
      ),
    ),
    const PopupMenuDivider(height: 9),
    const PopupMenuItem(
      height: 40,
      value: _PlaylistAction.rename,
      child: SpotifinMenuLabel(
        icon: Icons.edit_rounded,
        label: 'Rename playlist',
      ),
    ),
    const PopupMenuItem(
      height: 40,
      value: _PlaylistAction.remove,
      child: SpotifinMenuLabel(
        icon: Icons.delete_outline_rounded,
        label: 'Remove playlist',
        destructive: true,
      ),
    ),
  ];

  Future<void> _showMenu(
    BuildContext context,
    WidgetRef ref,
    Offset? pointerPosition,
  ) async {
    final collection = SidebarCollection.playlist(playlist);
    final pinned =
        ref
            .read(sidebarCollectionsProvider(ref.read(sidebarOwnerProvider)))
            .value
            ?.isPinned(collection) ??
        false;
    final action = await showGlassPopupMenu<_PlaylistAction>(
      anchorContext: context,
      anchorPoint: pointerPosition,
      items: _items(pinned),
    );
    if (action == null || !context.mounted) return;
    final owner = ref.read(activePlaybackProvider);
    switch (action) {
      case _PlaylistAction.play:
        await _guardedQueueAction(context, () => owner.replaceQueue(tracks));
      case _PlaylistAction.playNext:
        await _guardedQueueAction(context, () => owner.addNextToQueue(tracks));
      case _PlaylistAction.queue:
        for (final track in tracks) {
          await _guardedQueueAction(context, () => owner.addToQueue(track));
        }
      case _PlaylistAction.download:
        await _download(ref);
      case _PlaylistAction.sidebar:
        await changeSidebarPin(context, ref, collection, remove: pinned);
      case _PlaylistAction.rename:
        await renamePlaylist(context, ref, playlist);
      case _PlaylistAction.remove:
        await removePlaylist(context, ref, playlist);
    }
  }

  /// Runs an owner queue action, surfacing failures with the existing
  /// visible error pattern instead of an unhandled future.
  Future<void> _guardedQueueAction(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _download(WidgetRef ref) async {
    final app = ref.read(appControllerProvider);
    if (app.session == null) return;
    await ref
        .read(downloadProvider)
        .downloadAll(app.session!, tracks, small: app.smallDownloads);
  }
}

enum _PlaylistAction {
  play,
  playNext,
  queue,
  download,
  rename,
  remove,
  sidebar,
}
