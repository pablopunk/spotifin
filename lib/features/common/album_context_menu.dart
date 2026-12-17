import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/state/sidebar_collections.dart';
import '../../app/theme.dart';
import '../../storage/database.dart';
import 'context_menu.dart';
import 'glass_overlays.dart';
import 'glass_popup_menu.dart';
import 'sidebar_collection_drag.dart';

class AlbumContextMenu extends ConsumerWidget {
  const AlbumContextMenu({
    required this.collection,
    required this.tracks,
    required this.child,
    super.key,
  });

  final SidebarCollection collection;
  String get title => collection.title;
  final List<Track> tracks;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SidebarCollectionDrag(
    collection: collection,
    child: SpotifinContextMenuRegion(
      onOpen: (pointerPosition) => _showMenu(context, ref, pointerPosition),
      child: child,
    ),
  );

  List<PopupMenuEntry<String>> _items(bool pinned) => [
    const PopupMenuItem(
      height: 40,
      value: 'play',
      child: SpotifinMenuLabel(icon: Icons.play_arrow_rounded, label: 'Play'),
    ),
    const PopupMenuItem(
      height: 40,
      value: 'playNext',
      child: SpotifinMenuLabel(
        icon: Icons.queue_play_next_rounded,
        label: 'Play next',
      ),
    ),
    const PopupMenuItem(
      height: 40,
      value: 'queue',
      child: SpotifinMenuLabel(
        icon: Icons.playlist_add_rounded,
        label: 'Add to queue',
      ),
    ),
    const PopupMenuItem(
      height: 40,
      value: 'download',
      child: SpotifinMenuLabel(icon: Icons.download_rounded, label: 'Download'),
    ),
    PopupMenuItem(
      height: 40,
      value: 'sidebar',
      child: SpotifinMenuLabel(
        icon: Icons.push_pin_outlined,
        label: pinned ? 'Remove from sidebar' : 'Pin to sidebar',
      ),
    ),
    if (collection.kind == SidebarCollectionKind.album)
      const PopupMenuDivider(height: 9),
    if (collection.kind == SidebarCollectionKind.album)
      const PopupMenuItem(
        height: 40,
        value: 'delete',
        child: SpotifinMenuLabel(
          icon: Icons.delete_forever_rounded,
          label: 'Delete album permanently',
          destructive: true,
        ),
      ),
  ];

  Future<void> _showMenu(
    BuildContext context,
    WidgetRef ref,
    Offset? pointerPosition,
  ) async {
    final pinned =
        ref
            .read(sidebarCollectionsProvider(ref.read(sidebarOwnerProvider)))
            .value
            ?.isPinned(collection) ??
        false;
    final action = await showGlassPopupMenu<String>(
      anchorContext: context,
      anchorPoint: pointerPosition,
      items: _items(pinned),
    );
    if (action == null || !context.mounted) return;
    final owner = ref.read(activePlaybackProvider);
    if (action == 'sidebar') {
      await changeSidebarPin(context, ref, collection, remove: pinned);
    } else if (action == 'play') {
      await _guardedQueueAction(context, () => owner.replaceQueue(tracks));
    } else if (action == 'playNext') {
      await _guardedQueueAction(context, () => owner.addNextToQueue(tracks));
    } else if (action == 'queue') {
      for (final track in tracks) {
        await _guardedQueueAction(context, () => owner.addToQueue(track));
      }
    } else if (action == 'download') {
      await _download(ref);
    } else if (action == 'delete') {
      await _delete(context, ref);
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

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => GlassAlertDialog(
        title: const Text('Delete album permanently?'),
        content: Text(
          '“$title” and all ${tracks.length} of its songs will be deleted '
          'from Jellyfin and its storage. This cannot be undone.',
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
            child: const Text('Delete album'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(appControllerProvider.notifier)
          .deleteAlbum(tracks.map((track) => track.id));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Deleted “$title”.')));
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete “$title”: $error')),
      );
    }
  }
}
