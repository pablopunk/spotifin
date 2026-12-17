import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/state/sidebar_collections.dart';
import '../../app/theme.dart';
import '../../storage/database.dart';
import '../common/artwork.dart';
import '../common/design_system.dart';
import '../common/glass_popup_menu.dart';
import '../common/playlist_actions.dart';
import '../common/playlist_artwork.dart';
import '../common/sidebar_collection_drag.dart';
import '../library/library_screen.dart';

class SidebarPlaylists extends ConsumerWidget {
  const SidebarPlaylists({
    required this.onSelected,
    this.onOpenCollection,
    super.key,
  });

  final ValueChanged<Playlist> onSelected;
  final ValueChanged<Widget>? onOpenCollection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owner = ref.watch(sidebarOwnerProvider);
    final sidebar =
        ref.watch(sidebarCollectionsProvider(owner)).value ??
        const SidebarCollections();
    return StreamBuilder<List<Track>>(
      stream: ref.watch(tracksByDateAddedStreamProvider),
      builder: (context, trackSnapshot) {
        final tracks = trackSnapshot.data ?? const <Track>[];
        final tracksById = {for (final track in tracks) track.id: track};
        final index = ref.watch(trackCollectionIndexProvider)(tracks);
        late final albums = {
          for (final album in index.albums)
            (album.id, album.id == null ? album.name : null): album,
        };
        late final artists = {
          for (final artist in index.artists)
            (artist.id, artist.id == null ? artist.name : null): artist,
        };
        return StreamBuilder<List<Playlist>>(
          stream: ref.watch(playlistsStreamProvider),
          builder: (context, playlistSnapshot) {
            final playlists = playlistSnapshot.data ?? const <Playlist>[];
            final playlistsById = {
              for (final playlist in playlists) playlist.id: playlist,
            };
            Widget playlistRow(Playlist playlist) => _PlaylistTarget(
              playlist: playlist,
              tracks: tracksInPlaylist(playlist, tracksById),
              onTap: () => onSelected(playlist),
              onRename: () => renamePlaylist(context, ref, playlist),
              onDelete: () => removePlaylist(context, ref, playlist),
              onHide: () => changeSidebarPin(
                context,
                ref,
                SidebarCollection.playlist(playlist),
                remove: true,
              ),
            );
            final rows = <Widget>[];
            for (final pin in sidebar.pinned) {
              if (pin.kind == SidebarCollectionKind.playlist) {
                final playlist = playlistsById[pin.id];
                if (playlist != null) rows.add(playlistRow(playlist));
                continue;
              }

              final key = (pin.id, pin.id == null ? pin.title : null);
              final collection = switch (pin.kind) {
                SidebarCollectionKind.album => albums[key],
                SidebarCollectionKind.artist => artists[key],
                _ => null,
              };
              final contents = pin.kind == SidebarCollectionKind.mix
                  ? [for (final id in pin.trackIds) ?tracksById[id]]
                  : collection?.tracks ?? const <Track>[];
              final title = collection?.name ?? pin.title;
              final artist = pin.kind == SidebarCollectionKind.artist;
              final artwork = collection == null
                  ? PlaylistArtwork(tracks: contents, size: 36)
                  : SizedBox.square(
                      dimension: 36,
                      child: CollectionArtwork(
                        itemId: collection.artItemId,
                        circular: artist,
                      ),
                    );

              rows.add(
                ListTile(
                  dense: true,
                  leading: artwork,
                  title: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: contents.isEmpty
                      ? null
                      : () => onOpenCollection?.call(
                          CollectionScreen(
                            title: title,
                            tracks: contents,
                            kind: switch (pin.kind) {
                              SidebarCollectionKind.album =>
                                CollectionKind.album,
                              SidebarCollectionKind.artist =>
                                CollectionKind.artist,
                              _ => CollectionKind.library,
                            },
                            artwork: pin.kind == SidebarCollectionKind.mix
                                ? PlaylistArtwork(tracks: contents, size: 160)
                                : null,
                          ),
                        ),
                  trailing: GlassPopupMenuButton<String>(
                    tooltip: 'Collection options',
                    onSelected: (_) =>
                        changeSidebarPin(context, ref, pin, remove: true),
                    itemBuilder: (_) => const [_hideItem],
                  ),
                ),
              );
            }
            rows.addAll(
              playlists
                  .where(
                    (playlist) =>
                        sidebar.showsPlaylist(playlist) &&
                        !sidebar.isPinned(SidebarCollection.playlist(playlist)),
                  )
                  .map(playlistRow),
            );
            return DragTarget<SidebarCollection>(
              onAcceptWithDetails: (details) =>
                  changeSidebarPin(context, ref, details.data, remove: false),
              builder: (context, candidates, _) => ColoredBox(
                color: candidates.isEmpty
                    ? Colors.transparent
                    : SpotifinColors.controlFill,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Divider(height: SpotifinSpacing.lg),
                    Padding(
                      padding: const EdgeInsets.only(
                        left: SpotifinSpacing.lg,
                        right: SpotifinSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Collections',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Create playlist',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _create(context, ref),
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: rows.isEmpty
                          ? const Padding(
                              padding: EdgeInsets.all(SpotifinSpacing.md),
                              child: Text('Drop collections here'),
                            )
                          : ListView(
                              padding: const EdgeInsets.only(bottom: 96),
                              children: rows,
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final name = await requestPlaylistName(context, title: 'Create playlist');
    if (name == null || !context.mounted) return;
    await ref
        .read(appControllerProvider.notifier)
        .createPlaylist(name, const []);
  }
}

const _hideItem = PopupMenuItem(
  value: 'hide',
  child: ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(Icons.push_pin_outlined),
    title: Text('Remove from sidebar'),
  ),
);

class _PlaylistTarget extends ConsumerWidget {
  const _PlaylistTarget({
    required this.playlist,
    required this.tracks,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
    required this.onHide,
  });

  final Playlist playlist;
  final List<Track> tracks;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DragTarget<Track>(
    onAcceptWithDetails: (details) {
      ref
          .read(appControllerProvider.notifier)
          .addToPlaylist(playlist.id, details.data.id);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Added to ${playlist.name}')));
    },
    builder: (context, candidates, _) => Material(
      color: candidates.isEmpty
          ? Colors.transparent
          : SpotifinColors.controlFill,
      borderRadius: BorderRadius.circular(SpotifinRadii.small),
      child: ListTile(
        dense: true,
        leading: PlaylistArtwork(tracks: tracks, size: 36),
        title: Text(
          playlist.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        onTap: onTap,
        trailing: GlassPopupMenuButton<String>(
          tooltip: 'Playlist options',
          onSelected: (value) => switch (value) {
            'rename' => onRename(),
            'hide' => onHide(),
            _ => onDelete(),
          },
          itemBuilder: (_) => const [
            _hideItem,
            PopupMenuItem(
              value: 'rename',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.edit_rounded),
                title: Text('Rename'),
              ),
            ),
            PopupMenuItem(
              value: 'delete',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.delete_outline_rounded),
                title: Text('Remove'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
