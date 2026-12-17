import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/state/sidebar_collections.dart';
import '../../app/theme.dart';
import '../../services/jellyfin/library/track_collection_index.dart';
import '../../services/playback/active_playback.dart';
import '../../storage/database.dart';
import '../../storage/track_artists.dart';
import '../common/artwork.dart';
import '../common/album_context_menu.dart';
import '../common/collection_download_button.dart';
import '../common/design_system.dart';
import '../common/go_shuffle_button.dart';
import '../common/playlist_artwork.dart';
import '../common/playlist_context_menu.dart';
import '../common/track_tile.dart';
import '../coverflow/coverflow_controller.dart';
import '../coverflow/coverflow_header_toggle.dart';
import '../coverflow/coverflow_model.dart';
import '../coverflow/coverflow_section.dart';
import '../coverflow/coverflow_stage.dart';
import '../coverflow/mobile_coverflow_scope.dart';
import '../downtify/downtify_collection_tab.dart';
import '../downtify/downtify_tab.dart';
import 'collection_sort.dart';
import 'collection_tabs.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final desktop = SpotifinBreakpoints.showsRail(MediaQuery.sizeOf(context));
    return DefaultTabController(
      length: 4,
      initialIndex: initialTabIndex.clamp(0, 3),
      child: Scaffold(
        appBar: AppBar(
          title: desktop ? null : const Text('Your library'),
          toolbarHeight: desktop ? 0 : kToolbarHeight,
        ),
        body: StreamBuilder<List<Track>>(
          stream: ref.watch(tracksByDateAddedStreamProvider),
          builder: (context, trackSnapshot) {
            final tracks = trackSnapshot.data ?? const [];
            return NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(
                  child: _CollectionHeader(
                    title: 'Your library',
                    tracks: tracks,
                    kind: CollectionKind.library,
                    sortAction: const LibrarySortAction(),
                    coverflowToggle: CoverflowHeaderToggle(
                      viewIds: [
                        for (final source in CoverflowSource.values)
                          libraryCoverflowViewId(source),
                        'library:playlists',
                      ],
                    ),
                    artwork: PlaylistArtwork(
                      tracks: tracks,
                      size: 160,
                      borderRadius: SpotifinRadii.card,
                    ),
                  ),
                ),
                const SliverPersistentHeader(
                  pinned: true,
                  delegate: PinnedTabBar(
                    SpotifinTabBar(
                      labels: ['Songs', 'Albums', 'Artists', 'Playlists'],
                    ),
                  ),
                ),
              ],
              body: TabBarView(
                children: [
                  _TrackList(tracks: tracks),
                  _LibraryCollections(tracks: tracks),
                  _LibraryCollections(tracks: tracks, artist: true),
                  _PlaylistsTab(tracks: tracks),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TrackList extends ConsumerWidget {
  const _TrackList({required this.tracks});
  final List<Track> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(libraryTrackSortProvider);
    final sorted = sortTracks(tracks, sort);
    final items = trackCoverflowItems(sorted);
    return MobileCoverflowScope(
      viewId: libraryCoverflowViewId(CoverflowSource.tracks),
      tabIndex: 0,
      collection: MobileCoverflowCollection(
        items: items,
        contextTracks: sorted,
        playback: MobileCoverflowPlayback.tracks,
      ),
      child: CoverflowSection(
        viewId: libraryCoverflowViewId(CoverflowSource.tracks),
        items: items,
        onCenterTap: (item) => ref
            .read(activePlaybackProvider)
            .playTrack(item.tracks.single, sorted),
        list: ListView.builder(
          key: const PageStorageKey('library-songs'),
          padding: EdgeInsets.only(
            bottom: SpotifinChromeInsets.bottomOf(context),
          ),
          itemCount: sorted.length,
          itemBuilder: (context, index) =>
              TrackTile(track: sorted[index], contextTracks: sorted),
        ),
      ),
    );
  }
}

class _LibraryCollections extends ConsumerWidget {
  const _LibraryCollections({required this.tracks, this.artist = false});
  final List<Track> tracks;
  final bool artist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(
      artist ? libraryArtistSortProvider : libraryAlbumSortProvider,
    );
    final groups = ref.watch(trackCollectionIndexProvider)(tracks);
    final items = sortCoverflowCollections(
      collectionCoverflowItems(
        artist ? groups.artists : groups.albums,
        artist: artist,
      ),
      sort,
    );
    final viewId = libraryCoverflowViewId(
      artist ? CoverflowSource.artists : CoverflowSource.albums,
    );
    return MobileCoverflowScope(
      viewId: viewId,
      tabIndex: artist ? 2 : 1,
      collection: MobileCoverflowCollection(
        items: items,
        contextTracks: tracks,
        playback: MobileCoverflowPlayback.collection,
      ),
      child: CoverflowSection(
        viewId: viewId,
        items: items,
        onCenterTap: (item) => item.tracks.isEmpty
            ? null
            : ref
                  .read(activePlaybackProvider)
                  .replaceQueue(item.tracks, shuffle: false),
        list: _CollectionGrid(items: items, artist: artist),
      ),
    );
  }
}

class _CollectionGrid extends StatelessWidget {
  const _CollectionGrid({required this.items, required this.artist});
  final List<CoverflowItem> items;
  final bool artist;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SingleChildScrollView(
        child: SpotifinEmptyState(
          icon: Icons.library_music_outlined,
          title: 'Nothing here yet',
        ),
      );
    }
    return spotifinGrid(
      itemCount: items.length,
      itemBuilder: (context, index) => _CollectionCard(
        title: items[index].title,
        tracks: items[index].tracks,
        artist: artist,
        collectionId: items[index].collectionId,
      ),
    );
  }
}

class _CollectionCard extends ConsumerWidget {
  const _CollectionCard({
    required this.title,
    required this.tracks,
    this.artist = false,
    this.collectionId,
  });
  final String title;
  final List<Track> tracks;
  final bool artist;
  final String? collectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = tracks.first;
    final card = SpotifinCollectionCard(
      artwork: CollectionArtwork(
        itemId: first.albumId ?? first.id,
        circular: artist,
      ),
      title: title,
      subtitle: songCountLabel(tracks.length),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CollectionScreen(
            title: title,
            tracks: tracks,
            kind: artist ? CollectionKind.artist : CollectionKind.album,
          ),
        ),
      ),
      onPlay: tracks.isEmpty
          ? null
          : () => ref.read(activePlaybackProvider).replaceQueue(tracks),
    );
    return AlbumContextMenu(
      collection: SidebarCollection(
        artist ? SidebarCollectionKind.artist : SidebarCollectionKind.album,
        collectionId,
        title,
      ),
      tracks: tracks,
      child: card,
    );
  }
}

class _ArtistAlbumsTab extends ConsumerWidget {
  const _ArtistAlbumsTab({
    required this.tracks,
    required this.viewId,
    super.key,
  });
  final List<Track> tracks;
  final String viewId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(artistAlbumsSortProvider);
    final groups = ref.watch(trackCollectionIndexProvider)(tracks).albums;
    return StreamBuilder<Map<String, DateTime>>(
      stream: ref.watch(albumDatesStreamProvider),
      builder: (context, snapshot) {
        final albums = _sortedArtistAlbums(
          groups,
          snapshot.data ?? const {},
          sort,
        );
        if (albums.isEmpty) {
          return const SingleChildScrollView(
            child: SpotifinEmptyState(
              icon: Icons.library_music_outlined,
              title: 'Nothing here yet',
            ),
          );
        }
        final items = collectionCoverflowItems(groups);
        return MobileCoverflowScope(
          viewId: viewId,
          tabIndex: 1,
          collection: MobileCoverflowCollection(
            items: items,
            contextTracks: tracks,
            playback: MobileCoverflowPlayback.collection,
          ),
          child: CoverflowSection(
            viewId: viewId,
            items: items,
            onCenterTap: (item) => item.tracks.isEmpty
                ? null
                : ref
                      .read(activePlaybackProvider)
                      .replaceQueue(item.tracks, shuffle: false),
            list: spotifinGrid(
              itemCount: albums.length,
              itemBuilder: (context, index) => _CollectionCard(
                title: albums[index].name,
                tracks: albums[index].tracks,
                collectionId: albums[index].id,
              ),
            ),
          ),
        );
      },
    );
  }
}

DateTime? _releaseDate(
  TrackCollection album,
  Map<String, DateTime> albumDates,
) {
  final albumDate = albumDates[album.id];
  if (albumDate != null && !_isYearOnly(albumDate)) return albumDate;
  DateTime? earliest;
  for (final track in album.tracks) {
    final date = track.premiereDate;
    if (date == null) continue;
    if (earliest == null || date.isBefore(earliest)) earliest = date;
  }
  return earliest ?? albumDate;
}

bool _isYearOnly(DateTime date) => date.month == 1 && date.day == 1;

List<TrackCollection> _sortedArtistAlbums(
  List<TrackCollection> groups,
  Map<String, DateTime> albumDates,
  ArtistAlbumSort sort,
) {
  final albums = [...groups];
  switch (sort) {
    case ArtistAlbumSort.featured:
      albums.sort((a, b) => _byFullAlbumThenDate(a, b, albumDates));
    case ArtistAlbumSort.nameAsc:
      albums.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    case ArtistAlbumSort.nameDesc:
      albums.sort(
        (a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()),
      );
    case ArtistAlbumSort.mostSongs:
      albums.sort((a, b) {
        final byCount = b.tracks.length.compareTo(a.tracks.length);
        if (byCount != 0) return byCount;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    case ArtistAlbumSort.fewestSongs:
      albums.sort((a, b) {
        final byCount = a.tracks.length.compareTo(b.tracks.length);
        if (byCount != 0) return byCount;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  }
  return albums;
}

int _byFullAlbumThenDate(
  TrackCollection a,
  TrackCollection b,
  Map<String, DateTime> albumDates,
) {
  final aIsFull = a.tracks.length > 5;
  final bIsFull = b.tracks.length > 5;
  if (aIsFull != bIsFull) return aIsFull ? -1 : 1;
  final aDate = _releaseDate(a, albumDates);
  final bDate = _releaseDate(b, albumDates);
  if (aDate != null && bDate != null) {
    final byDate = bDate.compareTo(aDate);
    if (byDate != 0) return byDate;
  } else if (aDate != null) {
    return -1;
  } else if (bDate != null) {
    return 1;
  }
  return a.name.toLowerCase().compareTo(b.name.toLowerCase());
}

class _PlaylistsTab extends ConsumerWidget {
  const _PlaylistsTab({required this.tracks});
  final List<Track> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(libraryPlaylistSortProvider);
    return StreamBuilder<List<Playlist>>(
      stream: ref.watch(playlistsStreamProvider),
      builder: (context, snapshot) {
        final stored = snapshot.data ?? const <Playlist>[];
        final byId = {for (final track in tracks) track.id: track};
        if (stored.isEmpty) {
          return const SingleChildScrollView(
            child: SpotifinEmptyState(
              icon: Icons.queue_music_rounded,
              title: 'No playlists yet',
              message: 'Save your current queue to create one.',
            ),
          );
        }
        final tracksByPlaylistId = {
          for (final playlist in stored)
            playlist.id: tracksInPlaylist(playlist, byId),
        };
        final playlists = sortPlaylists(stored, tracksByPlaylistId, sort);
        final items = [
          for (final playlist in playlists)
            CoverflowItem(
              id: 'playlist:${playlist.id}',
              title: playlist.name,
              subtitle: songCountLabel(
                tracksByPlaylistId[playlist.id]?.length ?? 0,
              ),
              artItemId: _playlistArtItemId(
                tracksByPlaylistId[playlist.id] ?? const [],
                playlist.id,
              ),
              tracks: tracksByPlaylistId[playlist.id] ?? const [],
              collection: true,
            ),
        ];
        return MobileCoverflowScope(
          viewId: 'library:playlists',
          tabIndex: 3,
          collection: MobileCoverflowCollection(
            items: items,
            contextTracks: tracks,
            playback: MobileCoverflowPlayback.collection,
          ),
          child: CoverflowSection(
            viewId: 'library:playlists',
            items: items,
            onCenterTap: (item) => item.tracks.isEmpty
                ? null
                : ref
                      .read(activePlaybackProvider)
                      .replaceQueue(item.tracks, shuffle: false),
            list: spotifinGrid(
              itemCount: playlists.length,
              itemBuilder: (context, index) {
                final playlist = playlists[index];
                final playlistTracks =
                    tracksByPlaylistId[playlist.id] ?? const [];
                return PlaylistContextMenu(
                  playlist: playlist,
                  tracks: playlistTracks,
                  child: SpotifinCollectionCard(
                    artwork: LayoutBuilder(
                      builder: (context, constraints) => PlaylistArtwork(
                        tracks: playlistTracks,
                        size: constraints.biggest.shortestSide,
                        borderRadius: SpotifinRadii.small,
                      ),
                    ),
                    title: playlist.name,
                    subtitle: songCountLabel(playlistTracks.length),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CollectionScreen(
                          title: playlist.name,
                          tracks: playlistTracks,
                          kind: CollectionKind.playlist,
                          artwork: PlaylistArtwork(
                            tracks: playlistTracks,
                            size: 160,
                            borderRadius: SpotifinRadii.card,
                          ),
                        ),
                      ),
                    ),
                    onPlay: playlistTracks.isEmpty
                        ? null
                        : () => ref
                              .read(activePlaybackProvider)
                              .replaceQueue(playlistTracks),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

String _playlistArtItemId(List<Track> tracks, String fallbackId) {
  if (tracks.isEmpty) return fallbackId;
  final first = tracks.first;
  return first.albumId ?? first.id;
}

enum CollectionKind { library, album, artist, playlist }

extension CollectionKindX on CollectionKind {
  String get label => switch (this) {
    CollectionKind.library => 'LIBRARY',
    CollectionKind.album => 'ALBUM',
    CollectionKind.artist => 'ARTIST',
    CollectionKind.playlist => 'PLAYLIST',
  };

  IconData get fallbackIcon => switch (this) {
    CollectionKind.library => Icons.library_music_rounded,
    CollectionKind.album => Icons.album_rounded,
    CollectionKind.artist => Icons.person_rounded,
    CollectionKind.playlist => Icons.queue_music_rounded,
  };

  bool get hasArtistTabs => this == CollectionKind.artist;
}

Duration? _collectionDuration(List<Track> tracks) {
  var microseconds = 0;
  for (final track in tracks) {
    if (track.durationTicks > 0) microseconds += track.durationTicks ~/ 10;
  }
  if (microseconds <= 0) return null;
  return Duration(microseconds: microseconds);
}

String _formatCollectionDuration(Duration duration) {
  final totalMinutes = duration.inMinutes;
  if (totalMinutes < 60) return '$totalMinutes min';
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (minutes == 0) return '$hours hr';
  return '$hours hr $minutes min';
}

String? _albumArtist(List<Track> tracks) {
  final artists = {
    for (final track in tracks)
      if (track.artist.trim().isNotEmpty) track.artist.trim(),
  };
  if (artists.isEmpty || artists.contains('Unknown artist')) {
    artists.remove('Unknown artist');
    if (artists.isEmpty) return null;
  }
  if (artists.length == 1) return artists.single;
  return 'Various artists';
}

DateTime? _albumReleaseDate(
  List<Track> tracks,
  Map<String, DateTime> albumDates,
) {
  if (tracks.isEmpty) return null;
  final albumId = tracks.first.albumId;
  if (albumId != null && albumDates[albumId] != null) {
    return albumDates[albumId];
  }
  DateTime? earliest;
  for (final track in tracks) {
    final date = track.premiereDate;
    if (date == null) continue;
    if (earliest == null || date.isBefore(earliest)) earliest = date;
  }
  return earliest;
}

String _collectionMetadata(
  CollectionKind kind,
  List<Track> tracks,
  Map<String, DateTime> albumDates,
) {
  final segments = <String>[];
  if (kind == CollectionKind.album) {
    final artist = _albumArtist(tracks);
    if (artist != null) segments.add(artist);
    final date = _albumReleaseDate(tracks, albumDates);
    if (date != null) segments.add('${date.year}');
  }
  segments.add('${tracks.length} ${tracks.length == 1 ? 'song' : 'songs'}');
  final duration = _collectionDuration(tracks);
  if (duration != null) segments.add(_formatCollectionDuration(duration));
  return segments.join(' • ');
}

class PlaylistScreen extends ConsumerWidget {
  const PlaylistScreen({required this.playlistId, super.key});

  final String playlistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      StreamBuilder<List<Playlist>>(
        stream: ref.watch(playlistsStreamProvider),
        builder: (context, playlistSnapshot) {
          final playlist = playlistSnapshot.data?.firstWhereOrNull(
            (item) => item.id == playlistId,
          );
          if (playlist == null) {
            return const Scaffold(
              body: SpotifinEmptyState(
                icon: Icons.queue_music_rounded,
                title: 'Playlist unavailable',
              ),
            );
          }
          return StreamBuilder<List<Track>>(
            stream: ref.watch(allTracksStreamProvider),
            builder: (context, trackSnapshot) {
              final byId = {
                for (final track in trackSnapshot.data ?? const <Track>[])
                  track.id: track,
              };
              final tracks = tracksInPlaylist(playlist, byId);
              return CollectionScreen(
                title: playlist.name,
                tracks: tracks,
                kind: CollectionKind.playlist,
                artwork: PlaylistArtwork(
                  tracks: tracks,
                  size: 160,
                  borderRadius: SpotifinRadii.card,
                ),
              );
            },
          );
        },
      );
}

class CollectionScreen extends ConsumerWidget {
  const CollectionScreen({
    required this.title,
    required this.tracks,
    required this.kind,
    this.artwork,
    this.appBarAction,
    super.key,
  });
  final String title;
  final List<Track> tracks;
  final CollectionKind kind;
  final Widget? artwork;
  final Widget? appBarAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final albumStableId = kind == CollectionKind.album && tracks.isNotEmpty
        ? tracks.first.albumId
        : null;
    final trackSort = ref.watch(collectionTrackSortProvider);
    final sortedTracks = sortTracks(tracks, trackSort);
    final header = _CollectionHeader(
      title: title,
      tracks: tracks,
      kind: kind,
      artwork: artwork,
      sortAction: CollectionSortAction(artistTabs: kind.hasArtistTabs),
      coverflowToggle: kind.hasArtistTabs
          ? CoverflowHeaderToggle(
              viewIds: [
                collectionCoverflowViewId('artist-songs', title, null),
                collectionCoverflowViewId('artist-albums', title, null),
              ],
            )
          : CoverflowHeaderToggle(
              viewIds: [
                collectionCoverflowViewId(kind.name, title, albumStableId),
              ],
            ),
    );
    final downtifySearch = watchDowntifyAvailable(ref)
        ? _downtifySearch()
        : null;
    final CollectionTab? downtifyTab = downtifySearch == null
        ? null
        : (
            label: downtifyTabLabel,
            child: DowntifyCollectionTab(
              search: downtifySearch,
              libraryTracks: tracks,
            ),
          );
    if (kind == CollectionKind.album && downtifyTab != null) {
      return CollectionTabs(
        title: title,
        header: header,
        tabs: [
          (
            label: 'Songs',
            child: CollectionSongsTab(
              viewId: collectionCoverflowViewId(
                kind.name,
                title,
                albumStableId,
              ),
              tracks: sortedTracks,
            ),
          ),
          downtifyTab,
        ],
      );
    }
    if (!kind.hasArtistTabs) {
      final viewId = collectionCoverflowViewId(kind.name, title, albumStableId);
      final coverflow = ref.watch(coverflowModeProvider(viewId));
      final active = ref.watch(activePlaybackProvider);
      final items = trackCoverflowItems(sortedTracks);
      return MobileCoverflowScope(
        viewId: viewId,
        collection: MobileCoverflowCollection(
          items: items,
          contextTracks: sortedTracks,
          playback: MobileCoverflowPlayback.tracks,
        ),
        child: Scaffold(
          appBar: AppBar(
            title: Text(title),
            backgroundColor: Colors.transparent,
            actions: [
              ?appBarAction,
              CoverflowToggleButton(viewId: viewId),
            ],
          ),
          body: coverflow
              ? SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: ListenableBuilder(
                      listenable: active,
                      builder: (context, _) => CoverflowStage(
                        items: items,
                        initialIndex: ref.watch(
                          coverflowPositionProvider(viewId),
                        ),
                        currentTrackId: active.state.track?.id,
                        playing: active.state.playing,
                        onFocus: (index) => ref
                            .read(coverflowPositionProvider(viewId).notifier)
                            .set(index),
                        onCenterTap: (item) {
                          if (active.state.track?.id == item.tracks.single.id) {
                            active.toggle();
                          } else {
                            active.playTrack(item.tracks.single, sortedTracks);
                          }
                        },
                      ),
                    ),
                  ),
                )
              : CoverflowScrollTracker(
                  viewId: viewId,
                  itemCount: items.length,
                  child: CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(child: header),
                      SliverList.builder(
                        itemCount: sortedTracks.length,
                        itemBuilder: (context, index) => TrackTile(
                          track: sortedTracks[index],
                          contextTracks: sortedTracks,
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: SpotifinChromeInsets.bottomOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      );
    }
    return CollectionTabs(
      title: title,
      header: header,
      tabs: [
        (
          label: 'Songs',
          child: CollectionSongsTab(
            viewId: collectionCoverflowViewId('artist-songs', title, null),
            tracks: sortedTracks,
          ),
        ),
        (
          label: 'Albums',
          child: _ArtistAlbumsTab(
            key: const PageStorageKey('artist-albums'),
            tracks: tracks,
            viewId: collectionCoverflowViewId('artist-albums', title, null),
          ),
        ),
        ?downtifyTab,
      ],
    );
  }

  DowntifyCollectionSearch? _downtifySearch() {
    if (tracks.isEmpty) return null;
    return switch (kind) {
      CollectionKind.artist => DowntifyCollectionSearch.artist(title),
      CollectionKind.album => DowntifyCollectionSearch.album(
        album: title,
        artist:
            tracks.first.artistCredits.firstOrNull?.name ?? tracks.first.artist,
      ),
      _ => null,
    };
  }
}

class _CollectionHeader extends ConsumerWidget {
  const _CollectionHeader({
    required this.title,
    required this.tracks,
    required this.kind,
    this.artwork,
    this.sortAction,
    this.coverflowToggle,
  });
  final String title;
  final List<Track> tracks;
  final CollectionKind kind;
  final Widget? artwork;
  final Widget? sortAction;
  final Widget? coverflowToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activePlaybackProvider);
    return StreamBuilder<Map<String, DateTime>>(
      stream: ref.watch(albumDatesStreamProvider),
      initialData: const {},
      builder: (context, snapshot) => ListenableBuilder(
        listenable: active,
        builder: (context, _) =>
            _content(context, active, snapshot.data ?? const {}),
      ),
    );
  }

  Widget _headerArtwork() {
    if (artwork != null) return artwork!;
    if (tracks.isNotEmpty &&
        (kind == CollectionKind.album || kind == CollectionKind.artist)) {
      final first = tracks.first;
      return Artwork(
        itemId: first.albumId ?? first.id,
        size: 160,
        borderRadius: SpotifinRadii.card,
      );
    }
    return Icon(kind.fallbackIcon, size: 72, color: SpotifinColors.textMuted);
  }

  Widget _content(
    BuildContext context,
    ActivePlayback active,
    Map<String, DateTime> albumDates,
  ) {
    final metadata = _collectionMetadata(kind, tracks, albumDates);
    return Padding(
      padding: const EdgeInsets.all(SpotifinSpacing.xl),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: SpotifinSpacing.lg,
        runSpacing: SpotifinSpacing.lg,
        children: [
          Container(
            width: 160,
            height: 160,
            decoration: const BoxDecoration(
              color: SpotifinColors.interactive,
              borderRadius: BorderRadius.all(
                Radius.circular(SpotifinRadii.card),
              ),
              boxShadow: [SpotifinShadows.dialog],
            ),
            clipBehavior: Clip.antiAlias,
            child: _headerArtwork(),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kind.label,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: SpotifinColors.textMuted),
                ),
                const SizedBox(height: SpotifinSpacing.xs),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                if (metadata.isNotEmpty) ...[
                  const SizedBox(height: SpotifinSpacing.xs),
                  Text(
                    metadata,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: SpotifinSpacing.md),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: SpotifinSpacing.sm,
                      children: [
                        SpotifinPlayButton(
                          onPressed: tracks.isEmpty
                              ? null
                              : () =>
                                    active.replaceQueue(tracks, shuffle: false),
                        ),
                        Flexible(child: GoShuffleButton(tracks: tracks)),
                        ?coverflowToggle,
                        ?sortAction,
                      ],
                    ),
                    const SizedBox(height: SpotifinSpacing.sm),
                    CollectionDownloadButton(tracks: tracks),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
