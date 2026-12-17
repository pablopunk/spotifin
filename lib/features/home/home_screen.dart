import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/features.dart';
import '../../app/providers.dart';
import '../../app/state/downtify_controller.dart';
import '../../app/state/sidebar_collections.dart';
import '../../app/theme.dart';
import '../../services/downtify/downtify_matcher.dart';
import '../../services/downtify/downtify_models.dart';
import '../../services/jellyfin/library/track_collection_index.dart';
import '../../services/mixes/mix_generator.dart';
import '../../services/playback/recently_played.dart';
import '../../services/search/search_text.dart';
import '../../storage/database.dart';
import '../common/album_context_menu.dart';
import '../common/artwork.dart';
import '../common/context_menu.dart';
import '../common/design_system.dart';
import '../common/glass.dart';
import '../common/glass_overlays.dart';
import '../common/glass_popup_menu.dart';
import '../common/playlist_artwork.dart';
import '../common/sidebar_collection_drag.dart';
import '../common/track_tile.dart';
import '../downtify/downtify_song_results.dart';
import '../downtify/downtify_tab.dart';
import '../library/collection_sort.dart';
import '../library/library_screen.dart';
import 'home_section.dart';
import 'playlists_section.dart';

enum _SearchFilter { all, songs, artists, albums, downtify }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({this.searchFocusNode, this.onOpenLibraryTab, super.key});

  final FocusNode? searchFocusNode;
  final ValueChanged<int>? onOpenLibraryTab;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  _HomeCatalog? _cachedCatalog;
  final _searchController = TextEditingController();
  late final FocusNode _searchFocusNode;
  Timer? _searchDebounce;
  String _query = '';
  _SearchFilter _searchFilter = _SearchFilter.all;
  Stream<List<Track>> _searchResults = const Stream.empty();

  @override
  void initState() {
    super.initState();
    _searchFocusNode = widget.searchFocusNode ?? FocusNode();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    if (widget.searchFocusNode == null) _searchFocusNode.dispose();
    super.dispose();
  }

  void _search(String value) {
    _searchDebounce?.cancel();
    final query = value.trim();
    setState(() {
      _query = query;
      if (query.isEmpty) _searchFilter = _SearchFilter.all;
    });
    if (query.isEmpty) {
      if (AppFeatures.downtify) {
        ref.read(downtifyControllerProvider.notifier).search('');
      }
      setState(() => _searchResults = const Stream.empty());
      return;
    }
    if (AppFeatures.downtify) {
      ref.read(downtifyControllerProvider.notifier).search(query);
    }
    _searchDebounce = Timer(const Duration(milliseconds: 40), () {
      if (!mounted || query != _query) return;
      final words = splitSearchWords(query);
      setState(() {
        _searchResults = ref.read(databaseProvider).searchTracks(words);
      });
    });
  }

  _HomeCatalog _catalogFor(List<Track> tracks) {
    if (identical(_cachedCatalog?.tracks, tracks)) return _cachedCatalog!;
    return _cachedCatalog = _HomeCatalog(tracks);
  }

  void _openLibraryTab(int tabIndex) {
    final open = widget.onOpenLibraryTab;
    if (open != null) {
      open(tabIndex);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LibraryScreen(initialTabIndex: tabIndex),
      ),
    );
  }

  void _openCollection(
    String title,
    List<Track> tracks, {
    Widget? artwork,
    Widget? appBarAction,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CollectionScreen(
          title: title,
          tracks: tracks,
          kind: CollectionKind.library,
          artwork: artwork,
          appBarAction: appBarAction,
        ),
      ),
    );
  }

  Future<void> _saveMix(DailyMix mix) async {
    var playlistName = mix.name;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => GlassAlertDialog(
        title: const Text('Save mix as playlist'),
        content: TextFormField(
          initialValue: playlistName,
          autofocus: true,
          onChanged: (value) => playlistName = value,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, playlistName),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted || name == null || name.trim().isEmpty) return;
    await ref
        .read(appControllerProvider.notifier)
        .createPlaylist(name, mix.tracks.map((track) => track.id).toList());
  }

  @override
  Widget build(BuildContext context) {
    final downtify = AppFeatures.downtify
        ? ref.watch(downtifyControllerProvider)
        : const DowntifyState(availability: DowntifyAvailability.unconfigured);
    final externalAvailable = AppFeatures.downtify && downtify.available;
    final filter = externalAvailable
        ? _searchFilter
        : _searchFilter == _SearchFilter.downtify
        ? _SearchFilter.all
        : _searchFilter;
    return StreamBuilder<List<Track>>(
      stream: ref.watch(allTracksStreamProvider),
      builder: (context, snapshot) {
        final tracks = snapshot.data ?? const [];
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final catalog = _catalogFor(tracks);
        return RefreshIndicator(
          onRefresh: ref.read(appControllerProvider.notifier).refresh,
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                toolbarHeight: 80,
                titleSpacing: SpotifinSpacing.lg,
                title: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: GlassSurface.overContent(
                      child: SearchBar(
                        backgroundColor: const WidgetStatePropertyAll(
                          Colors.transparent,
                        ),
                        controller: _searchController,
                        focusNode: _searchFocusNode,
                        hintText: 'What do you want to listen to?',
                        leading: const Icon(Icons.search_rounded),
                        trailing: [
                          if (_searchController.text.isNotEmpty)
                            IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _searchController.clear();
                                _search('');
                                _searchFocusNode.requestFocus();
                              },
                            ),
                        ],
                        onChanged: _search,
                      ),
                    ),
                  ),
                ),
                actions: [
                  if (!_usesPullToRefresh)
                    IconButton(
                      tooltip: 'Refresh library',
                      onPressed: ref.watch(appControllerProvider).syncing
                          ? null
                          : ref.read(appControllerProvider.notifier).refresh,
                      icon: ref.watch(appControllerProvider).syncing
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh_rounded),
                    ),
                  const SizedBox(width: 8),
                ],
              ),
              if (ref.watch(appControllerProvider).syncError
                  case final message?)
                SliverToBoxAdapter(
                  child: _SavedLibraryNotice(message: message),
                ),
              if (_query.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: _SearchFilters(
                    selected: filter,
                    filters: externalAvailable
                        ? _SearchFilter.values
                        : _SearchFilter.values
                              .where(
                                (filter) => filter != _SearchFilter.downtify,
                              )
                              .toList(),
                    onSelected: (filter) =>
                        setState(() => _searchFilter = filter),
                  ),
                ),
                _SearchResults(
                  query: _query,
                  filter: filter,
                  results: _searchResults,
                  libraryTracks: tracks,
                  externalResults: downtify.results,
                  externalSearching: downtify.searching,
                ),
              ] else if (tracks.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyCatalog(),
                )
              else ...[
                _RecentlyPlayedSliver(
                  serverTracks: catalog.recent,
                  onOpenCollection: _openCollection,
                ),
                SliverToBoxAdapter(
                  child: LayoutBuilder(
                    builder: (context, bounds) => _HorizontalSection(
                      title: 'Recently added',
                      actions: _LibraryActions(
                        tracks: catalog.added,
                        showLabels:
                            bounds.maxWidth >= 700 &&
                            MediaQuery.textScalerOf(context).scale(15) <= 18,
                      ),
                      tracks: catalog.added.take(12).toList(),
                      contextTracks: catalog.added,
                      onTitleTap: () => _openLibraryTab(0),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: PlaylistsSection(
                    tracks: tracks,
                    onOpenPlaylists: () => _openLibraryTab(3),
                  ),
                ),
                if (catalog.favorites.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _HorizontalSection(
                      title: 'Favorites',
                      tracks: catalog.favorites.take(12).toList(),
                      contextTracks: catalog.favorites,
                      onTitleTap: () =>
                          _openCollection('Favorites', catalog.favorites),
                    ),
                  ),
                if (catalog.mixes.isNotEmpty)
                  SliverToBoxAdapter(
                    child: HomeSection(
                      title: 'Made for you',
                      itemCount: catalog.mixes.length,
                      itemBuilder: (context, index) {
                        final mix = catalog.mixes[index];
                        final collection = SidebarCollection.mix(
                          mix.name,
                          mix.tracks,
                        );
                        return SidebarCollectionDrag(
                          collection: collection,
                          child: Builder(
                            builder: (context) => SpotifinContextMenuRegion(
                              onOpen: (point) async {
                                final pinned =
                                    ref
                                        .read(
                                          sidebarCollectionsProvider(
                                            ref.read(sidebarOwnerProvider),
                                          ),
                                        )
                                        .value
                                        ?.isPinned(collection) ??
                                    false;
                                final action = await showGlassPopupMenu<String>(
                                  anchorContext: context,
                                  anchorPoint: point,
                                  items: [
                                    const PopupMenuItem(
                                      value: 'save',
                                      child: Text('Save as playlist'),
                                    ),
                                    PopupMenuItem(
                                      value: 'sidebar',
                                      child: Text(
                                        pinned
                                            ? 'Remove from sidebar'
                                            : 'Pin to sidebar',
                                      ),
                                    ),
                                  ],
                                );
                                if (!context.mounted) return;
                                if (action == 'sidebar') {
                                  await changeSidebarPin(
                                    context,
                                    ref,
                                    collection,
                                    remove: pinned,
                                  );
                                } else if (action == 'save') {
                                  await _saveMix(mix);
                                }
                              },
                              child: SpotifinCollectionCard(
                                artwork: PlaylistArtwork(
                                  tracks: mix.tracks,
                                  size: 140,
                                ),
                                title: mix.name,
                                subtitle: songCountLabel(mix.tracks.length),
                                onPlay: () => ref
                                    .read(activePlaybackProvider)
                                    .replaceQueue(mix.tracks, shuffle: false),
                                onTap: () => _openCollection(
                                  mix.name,
                                  mix.tracks,
                                  artwork: PlaylistArtwork(
                                    tracks: mix.tracks,
                                    size: 160,
                                  ),
                                  appBarAction: IconButton(
                                    tooltip: 'Save ${mix.name} as playlist',
                                    onPressed: () => _saveMix(mix),
                                    icon: const Icon(
                                      Icons.playlist_add_rounded,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
              SliverToBoxAdapter(
                child: SizedBox(height: SpotifinChromeInsets.bottomOf(context)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RecentlyPlayedSliver extends ConsumerWidget {
  const _RecentlyPlayedSliver({
    required this.serverTracks,
    required this.onOpenCollection,
  });

  final List<Track> serverTracks;
  final void Function(String title, List<Track> tracks) onOpenCollection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activePlaybackProvider);
    return ListenableBuilder(
      listenable: active,
      builder: (context, _) {
        final recent = mergeRecentlyPlayed(
          serverTracks: serverTracks,
          sessionTracks: [?active.state.track, ...active.state.history],
        );
        if (recent.isEmpty) return const SliverToBoxAdapter();
        return SliverToBoxAdapter(
          child: _HorizontalSection(
            title: 'Recently played',
            compact: true,
            tracks: recent.take(12).toList(),
            contextTracks: recent,
            onTitleTap: () => onOpenCollection('Recently played', recent),
          ),
        );
      },
    );
  }
}

class _SavedLibraryNotice extends StatelessWidget {
  const _SavedLibraryNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      SpotifinSpacing.lg,
      SpotifinSpacing.sm,
      SpotifinSpacing.lg,
      0,
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: SpotifinColors.glassFill,
        borderRadius: BorderRadius.circular(SpotifinRadii.small),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: SpotifinSpacing.md,
          vertical: SpotifinSpacing.sm,
        ),
        child: Row(
          children: [
            const Icon(Icons.cloud_off_rounded, size: 18),
            const SizedBox(width: SpotifinSpacing.sm),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    ),
  );
}

class _SearchResults extends ConsumerWidget {
  const _SearchResults({
    required this.query,
    required this.filter,
    required this.results,
    required this.libraryTracks,
    required this.externalResults,
    required this.externalSearching,
  });

  final String query;
  final _SearchFilter filter;
  final Stream<List<Track>> results;
  final List<Track> libraryTracks;
  final List<DowntifySong> externalResults;
  final bool externalSearching;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = splitSearchWords(query);
    final showArtists =
        filter == _SearchFilter.all || filter == _SearchFilter.artists;
    final showAlbums =
        filter == _SearchFilter.all || filter == _SearchFilter.albums;
    final groups = tokens.isNotEmpty && (showArtists || showAlbums)
        ? ref.watch(trackCollectionIndexProvider)(libraryTracks)
        : null;

    List<TrackCollection> matching(List<TrackCollection> collections) {
      final matches = collections.where((group) => group.matches(tokens));
      return (filter == _SearchFilter.all ? matches.take(4) : matches).toList();
    }

    final artists = groups != null && showArtists
        ? matching(groups.artists)
        : const <TrackCollection>[];
    final albums = groups != null && showAlbums
        ? matching(groups.albums)
        : const <TrackCollection>[];
    final matcher = DowntifyMatcher.forTracks(libraryTracks);
    final visibleExternal = filter == _SearchFilter.all
        ? externalResults.where((song) => !matcher.isDuplicate(song)).toList()
        : filter == _SearchFilter.downtify
        ? externalResults
        : const <DowntifySong>[];
    return StreamBuilder<List<Track>>(
      stream: filter == _SearchFilter.all || filter == _SearchFilter.songs
          ? results
          : null,
      builder: (context, snapshot) {
        final tracks = snapshot.data ?? const [];
        final localHasResults = switch (filter) {
          _SearchFilter.all =>
            tracks.isNotEmpty || artists.isNotEmpty || albums.isNotEmpty,
          _SearchFilter.songs => tracks.isNotEmpty,
          _SearchFilter.artists => artists.isNotEmpty,
          _SearchFilter.albums => albums.isNotEmpty,
          _SearchFilter.downtify => false,
        };
        final hasResults = filter == _SearchFilter.downtify
            ? visibleExternal.isNotEmpty
            : localHasResults || visibleExternal.isNotEmpty;
        if (!hasResults) {
          if (filter == _SearchFilter.downtify && externalSearching) {
            return const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return const SliverFillRemaining(
            hasScrollBody: false,
            child: SpotifinEmptyState(
              icon: Icons.search_off_rounded,
              title: 'No matches',
              message: 'Try another song, artist, or album.',
            ),
          );
        }
        return SliverMainAxisGroup(
          slivers: filter == _SearchFilter.downtify
              ? [
                  DowntifySongResults(
                    songs: visibleExternal,
                    libraryTracks: libraryTracks,
                  ),
                ]
              : switch (filter) {
                  _SearchFilter.all => [
                    if (artists.isNotEmpty) ...[
                      const SliverToBoxAdapter(
                        child: SpotifinPageTitle('Artists'),
                      ),
                      _CollectionResults(entries: artists, artist: true),
                    ],
                    if (albums.isNotEmpty) ...[
                      const SliverToBoxAdapter(
                        child: SpotifinPageTitle('Albums'),
                      ),
                      _CollectionResults(entries: albums),
                    ],
                    if (tracks.isNotEmpty) ...[
                      const SliverToBoxAdapter(
                        child: SpotifinPageTitle('Songs'),
                      ),
                      _SongResults(tracks: tracks),
                    ],
                    if (visibleExternal.isNotEmpty) ...[
                      const SliverToBoxAdapter(
                        child: SpotifinPageTitle('Add to library'),
                      ),
                      DowntifySongResults(songs: visibleExternal),
                    ],
                  ],
                  _SearchFilter.songs => [
                    if (tracks.isNotEmpty) _SongResults(tracks: tracks),
                  ],
                  _SearchFilter.artists => [
                    _CollectionResults(entries: artists, artist: true),
                  ],
                  _SearchFilter.albums => [_CollectionResults(entries: albums)],
                  _SearchFilter.downtify => const [],
                },
        );
      },
    );
  }
}

class _SearchFilters extends StatelessWidget {
  const _SearchFilters({
    required this.selected,
    required this.filters,
    required this.onSelected,
  });

  final _SearchFilter selected;
  final List<_SearchFilter> filters;
  final ValueChanged<_SearchFilter> onSelected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: SpotifinSpacing.lg),
    child: DefaultTabController(
      length: filters.length,
      initialIndex: filters.indexOf(selected),
      child: SpotifinTabBar(
        labels: filters.map(_filterLabel).toList(),
        icons: const {downtifyTabLabel: downtifyTabIcon},
        onTap: (index) => onSelected(filters[index]),
      ),
    ),
  );
}

class _SongResults extends StatelessWidget {
  const _SongResults({required this.tracks});

  final List<Track> tracks;

  @override
  Widget build(BuildContext context) => SliverList.builder(
    itemCount: tracks.length,
    itemBuilder: (context, index) =>
        TrackTile(track: tracks[index], contextTracks: tracks),
  );
}

class _CollectionResults extends ConsumerWidget {
  const _CollectionResults({required this.entries, this.artist = false});

  final List<TrackCollection> entries;
  final bool artist;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: SpotifinSpacing.md),
    sliver: SliverGrid.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisExtent: 238,
        crossAxisSpacing: SpotifinSpacing.md,
        mainAxisSpacing: SpotifinSpacing.md,
      ),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        final card = SpotifinCollectionCard(
          artwork: CollectionArtwork(itemId: entry.artItemId, circular: artist),
          title: entry.name,
          subtitle: songCountLabel(entry.tracks.length),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => CollectionScreen(
                title: entry.name,
                tracks: entry.tracks,
                kind: artist ? CollectionKind.artist : CollectionKind.album,
              ),
            ),
          ),
          onPlay: () =>
              ref.read(activePlaybackProvider).replaceQueue(entry.tracks),
        );
        return AlbumContextMenu(
          collection: SidebarCollection(
            artist ? SidebarCollectionKind.artist : SidebarCollectionKind.album,
            entry.id,
            entry.name,
          ),
          tracks: entry.tracks,
          child: card,
        );
      },
    ),
  );
}

String _filterLabel(_SearchFilter filter) => switch (filter) {
  _SearchFilter.all => 'All',
  _SearchFilter.songs => 'Songs',
  _SearchFilter.artists => 'Artists',
  _SearchFilter.albums => 'Albums',
  _SearchFilter.downtify => downtifyTabLabel,
};

class _HomeCatalog {
  _HomeCatalog(this.tracks);

  final List<Track> tracks;

  // A sync during search should not sort Home rows or regenerate mixes.
  late final recent = tracks.where((track) => track.lastPlayed != null).toList()
    ..sort((a, b) => b.lastPlayed!.compareTo(a.lastPlayed!));
  late final added = sortTracks(tracks, TrackSort.recentlyAdded);
  late final favorites = tracks.where((track) => track.favorite).toList();
  late final mixes = const MixGenerator().generate(tracks, DateTime.now());
}

class _LibraryActions extends ConsumerWidget {
  const _LibraryActions({required this.tracks, required this.showLabels});

  final bool showLabels;

  final List<Track> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void latest() => ref
        .read(activePlaybackProvider)
        .replaceQueue(tracks, startIndex: 0, shuffle: false);
    void shuffle() =>
        ref.read(activePlaybackProvider).replaceQueue(tracks, shuffle: true);

    const playIcon = Icon(Icons.play_arrow_rounded);
    const shuffleIcon = Icon(Icons.shuffle_rounded);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: SpotifinSpacing.xs,
      children: [
        if (showLabels) ...[
          FilledButton.icon(
            onPressed: latest,
            icon: playIcon,
            label: const Text('Play library'),
          ),
          OutlinedButton.icon(
            onPressed: shuffle,
            icon: shuffleIcon,
            label: const Text('Shuffle'),
          ),
        ] else ...[
          IconButton.filled(
            tooltip: 'Play library',
            color: SpotifinColors.background,
            onPressed: latest,
            icon: playIcon,
          ),
          IconButton(tooltip: 'Shuffle', onPressed: shuffle, icon: shuffleIcon),
        ],
      ],
    );
  }
}

class _HorizontalSection extends ConsumerWidget {
  const _HorizontalSection({
    required this.title,
    required this.tracks,
    required this.contextTracks,
    this.onTitleTap,
    this.actions,
    this.compact = false,
  });
  final String title;
  final List<Track> tracks;
  final List<Track> contextTracks;
  final VoidCallback? onTitleTap;
  final Widget? actions;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activePlaybackProvider);
    return ListenableBuilder(
      listenable: active,
      builder: (context, _) => HomeSection(
        title: title,
        onTitleTap: onTitleTap,
        actions: actions,
        compact: compact,
        itemCount: tracks.length,
        itemBuilder: (context, index) {
          final track = tracks[index];
          final isActive = active.state.track?.id == track.id;
          return TrackContextMenu(
            track: track,
            contextTracks: contextTracks,
            child: DraggableTrack(
              track: track,
              child: SpotifinCollectionCard(
                artwork: CollectionArtwork(itemId: track.albumId ?? track.id),
                title: track.name,
                subtitle: track.artist,
                active: isActive,
                playing: active.state.playing,
                playTooltip: isActive && active.state.playing
                    ? 'Pause'
                    : 'Play',
                onTap: () => ref
                    .read(activePlaybackProvider)
                    .playTrack(track, contextTracks),
                onPlay: () {
                  final owner = ref.read(activePlaybackProvider);
                  if (owner.state.track?.id == track.id) {
                    owner.toggle();
                  } else {
                    owner.playTrack(track, contextTracks);
                  }
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EmptyCatalog extends StatelessWidget {
  const _EmptyCatalog();

  @override
  Widget build(BuildContext context) => const SpotifinEmptyState(
    icon: Icons.library_music_outlined,
    title: 'No music found',
    message: 'Check that this Jellyfin account can access a music library.',
  );
}

bool get _usesPullToRefresh =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.android;
