import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotifin/app/providers.dart';
import 'package:spotifin/app/theme.dart';
import 'package:spotifin/features/common/design_system.dart';
import 'package:spotifin/features/coverflow/coverflow_model.dart';
import 'package:spotifin/features/library/collection_sort.dart';
import 'package:spotifin/features/library/library_screen.dart';
import 'package:spotifin/storage/database.dart';

Track _track(
  String id,
  String name, {
  String artist = 'Artist',
  String album = 'Album',
  int durationTicks = 0,
  DateTime? dateCreated,
}) => Track(
  id: id,
  name: name,
  album: album,
  artist: artist,
  artistItems: '[]',
  labels: '[]',
  durationTicks: durationTicks,
  container: 'mp3',
  favorite: false,
  playCount: 0,
  dateCreated: dateCreated,
);

void main() {
  test('collections sort by name or by song count with a name tie-break', () {
    final items = albumCoverflowItems([
      _track('1', 'B', album: 'Beta'),
      _track('2', 'A', album: 'alpha'),
      _track('3', 'C', album: 'alpha'),
      _track('4', 'D', album: 'Gamma'),
      _track('5', 'E', album: 'Gamma'),
    ]).reversed.toList();
    expect(
      sortCoverflowCollections(
        items,
        CollectionSort.nameAsc,
      ).map((e) => e.title),
      ['alpha', 'Beta', 'Gamma'],
    );
    expect(
      sortCoverflowCollections(
        items,
        CollectionSort.nameDesc,
      ).map((e) => e.title),
      ['Gamma', 'Beta', 'alpha'],
    );
    expect(
      sortCoverflowCollections(
        items,
        CollectionSort.mostSongs,
      ).map((e) => e.title),
      ['alpha', 'Gamma', 'Beta'],
    );
    expect(
      sortCoverflowCollections(
        items,
        CollectionSort.fewestSongs,
      ).map((e) => e.title),
      ['Beta', 'alpha', 'Gamma'],
    );
  });

  test('tracks sort by title, artist, duration, and recency', () {
    final tracks = [
      _track('1', 'Beta', artist: 'Zed', durationTicks: 10),
      _track(
        '2',
        'alpha',
        artist: 'Amy',
        durationTicks: 30,
        dateCreated: DateTime(2024, 1, 1),
      ),
      _track(
        '3',
        'Gamma',
        artist: 'Amy',
        durationTicks: 20,
        dateCreated: DateTime(2025, 1, 1),
      ),
    ];
    expect(sortTracks(tracks, TrackSort.defaultOrder).map((t) => t.id), [
      '1',
      '2',
      '3',
    ]);
    expect(sortTracks(tracks, TrackSort.nameAsc).map((t) => t.name), [
      'alpha',
      'Beta',
      'Gamma',
    ]);
    expect(sortTracks(tracks, TrackSort.artistAsc).map((t) => t.id), [
      '2',
      '3',
      '1',
    ]);
    expect(sortTracks(tracks, TrackSort.longestFirst).map((t) => t.id), [
      '2',
      '3',
      '1',
    ]);
    expect(sortTracks(tracks, TrackSort.shortestFirst).map((t) => t.id), [
      '1',
      '3',
      '2',
    ]);
    expect(sortTracks(tracks, TrackSort.recentlyAdded).map((t) => t.id), [
      '3',
      '2',
      '1',
    ]);
  });

  test('playlists sort by name and song count', () {
    const playlists = [
      Playlist(id: 'b', name: 'Beta', trackIds: '[]'),
      Playlist(id: 'a', name: 'alpha', trackIds: '[]'),
    ];
    final byId = {
      'b': [_track('1', 'One')],
      'a': [_track('2', 'Two'), _track('3', 'Three')],
    };
    expect(
      sortPlaylists(playlists, byId, CollectionSort.nameAsc).map((p) => p.id),
      ['a', 'b'],
    );
    expect(
      sortPlaylists(playlists, byId, CollectionSort.mostSongs).map((p) => p.id),
      ['a', 'b'],
    );
    expect(
      sortPlaylists(
        playlists,
        byId,
        CollectionSort.fewestSongs,
      ).map((p) => p.id),
      ['b', 'a'],
    );
  });

  testWidgets('library albums grid can order by song count', (tester) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.upsertTracks([
      TracksCompanion.insert(
        id: 'a1',
        name: 'A song',
        artist: const Value('Artist'),
        album: const Value('Zebra album'),
        albumId: const Value('zebra'),
      ),
      TracksCompanion.insert(
        id: 'b1',
        name: 'B song one',
        artist: const Value('Artist'),
        album: const Value('Alpha album'),
        albumId: const Value('alpha'),
      ),
      TracksCompanion.insert(
        id: 'b2',
        name: 'B song two',
        artist: const Value('Artist'),
        album: const Value('Alpha album'),
        albumId: const Value('alpha'),
      ),
    ]);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(database)],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: buildTheme(), home: const LibraryScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Albums'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Sort albums'), findsOneWidget);
    var titles = tester
        .widgetList<SpotifinCollectionCard>(find.byType(SpotifinCollectionCard))
        .map((card) => card.title)
        .toList();
    expect(titles, ['Alpha album', 'Zebra album']);

    container
        .read(libraryAlbumSortProvider.notifier)
        .set(CollectionSort.fewestSongs);
    await tester.pumpAndSettle();
    titles = tester
        .widgetList<SpotifinCollectionCard>(find.byType(SpotifinCollectionCard))
        .map((card) => card.title)
        .toList();
    expect(titles, ['Zebra album', 'Alpha album']);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    container.dispose();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(database.close);
  });

  testWidgets('library artists grid can order by song count', (tester) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    await database.upsertTracks([
      TracksCompanion.insert(
        id: 'a1',
        name: 'Solo',
        artist: const Value('Zebra'),
        artistItems: const Value('[{"id":"zebra","name":"Zebra"}]'),
      ),
      TracksCompanion.insert(
        id: 'b1',
        name: 'Duo one',
        artist: const Value('Alpha'),
        artistItems: const Value('[{"id":"alpha","name":"Alpha"}]'),
      ),
      TracksCompanion.insert(
        id: 'b2',
        name: 'Duo two',
        artist: const Value('Alpha'),
        artistItems: const Value('[{"id":"alpha","name":"Alpha"}]'),
      ),
    ]);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(database)],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: buildTheme(), home: const LibraryScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Artists'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Sort artists'), findsOneWidget);
    container
        .read(libraryArtistSortProvider.notifier)
        .set(CollectionSort.mostSongs);
    await tester.pumpAndSettle();

    final titles = tester
        .widgetList<SpotifinCollectionCard>(find.byType(SpotifinCollectionCard))
        .map((card) => card.title)
        .toList();
    expect(titles.first, 'Alpha');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
    container.dispose();
    await tester.pump(const Duration(milliseconds: 1));
    await tester.runAsync(database.close);
  });
}
