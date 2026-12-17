import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../storage/database.dart';
import '../common/design_system.dart';
import '../common/playlist_artwork.dart';
import '../common/playlist_context_menu.dart';
import '../library/library_screen.dart';
import 'home_section.dart';

class PlaylistsSection extends ConsumerWidget {
  const PlaylistsSection({
    required this.tracks,
    this.onOpenPlaylists,
    super.key,
  });

  final List<Track> tracks;
  final VoidCallback? onOpenPlaylists;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      StreamBuilder<List<Playlist>>(
        stream: ref.watch(playlistsStreamProvider),
        builder: (context, snapshot) {
          final playlists = snapshot.data ?? const <Playlist>[];
          if (playlists.isEmpty) return const SizedBox.shrink();
          final tracksById = {for (final track in tracks) track.id: track};
          return HomeSection(
            title: 'Playlists',
            onTitleTap:
                onOpenPlaylists ??
                () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LibraryScreen(initialTabIndex: 3),
                  ),
                ),
            itemCount: playlists.length,
            itemBuilder: (context, index) => _PlaylistCard(
              playlist: playlists[index],
              tracksById: tracksById,
            ),
          );
        },
      );
}

class _PlaylistCard extends ConsumerWidget {
  const _PlaylistCard({required this.playlist, required this.tracksById});

  final Playlist playlist;
  final Map<String, Track> tracksById;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = tracksInPlaylist(playlist, tracksById);
    return PlaylistContextMenu(
      playlist: playlist,
      tracks: tracks,
      child: SpotifinCollectionCard(
        artwork: PlaylistArtwork(tracks: tracks, size: 140),
        title: playlist.name,
        subtitle: songCountLabel(tracks.length),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PlaylistScreen(playlistId: playlist.id),
          ),
        ),
        onPlay: tracks.isEmpty
            ? null
            : () => ref.read(activePlaybackProvider).replaceQueue(tracks),
      ),
    );
  }
}
