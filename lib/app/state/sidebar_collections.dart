import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/jellyfin/account_scope.dart';
import '../../storage/database.dart';
import '../providers.dart';

enum SidebarCollectionKind { playlist, album, artist, mix }

class SidebarCollection {
  const SidebarCollection(
    this.kind,
    this.id,
    this.title, {
    this.trackIds = const [],
  });

  factory SidebarCollection.playlist(Playlist playlist) => SidebarCollection(
    SidebarCollectionKind.playlist,
    playlist.id,
    playlist.name,
  );

  factory SidebarCollection.mix(String title, List<Track> tracks) =>
      SidebarCollection(
        SidebarCollectionKind.mix,
        title,
        title,
        trackIds: [for (final track in tracks) track.id],
      );

  final SidebarCollectionKind kind;
  final String? id;
  final String title;
  final List<String> trackIds;

  (SidebarCollectionKind, String?, String?) get key =>
      (kind, id, id == null ? title : null);

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'id': id,
    'title': title,
    if (trackIds.isNotEmpty) 'tracks': trackIds,
  };

  static SidebarCollection? fromJson(Object? json) {
    if (json is! Map || json['title'] is! String) return null;
    final kind = SidebarCollectionKind.values
        .where((kind) => kind.name == json['kind'])
        .firstOrNull;
    if (kind == null) return null;
    final id = json['id'];
    final tracks = json['tracks'];
    return SidebarCollection(
      kind,
      id is String ? id : null,
      json['title'] as String,
      trackIds: tracks is List ? tracks.whereType<String>().toList() : const [],
    );
  }
}

class SidebarCollections {
  const SidebarCollections({
    this.pinned = const [],
    this.hiddenPlaylists = const {},
  });

  final List<SidebarCollection> pinned;
  final Set<String> hiddenPlaylists;

  bool isPinned(SidebarCollection collection) =>
      pinned.any((item) => item.key == collection.key);

  bool showsPlaylist(Playlist playlist) =>
      !hiddenPlaylists.contains(playlist.id);
}

final sidebarOwnerProvider = Provider<String>((ref) {
  final session = ref.watch(
    appControllerProvider.select((state) => state.session),
  );
  return session == null ? '' : accountOwnerKeyForSession(session);
});

final sidebarCollectionsProvider =
    AsyncNotifierProvider.family<
      SidebarCollectionsController,
      SidebarCollections,
      String
    >(SidebarCollectionsController.new);

class SidebarCollectionsController extends AsyncNotifier<SidebarCollections> {
  SidebarCollectionsController(this._owner);

  final String _owner;
  String get _key => 'sidebarCollections:$_owner';
  Future<void> _writes = Future.value();

  @override
  Future<SidebarCollections> build() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    if (saved == null) return const SidebarCollections();
    try {
      final json = jsonDecode(saved);
      if (json is! Map) return const SidebarCollections();
      final pins = json['pins'];
      final hidden = json['hiddenPlaylists'];
      return SidebarCollections(
        pinned: pins is List
            ? pins
                  .map(SidebarCollection.fromJson)
                  .whereType<SidebarCollection>()
                  .toList()
            : const [],
        hiddenPlaylists: hidden is List
            ? hidden.whereType<String>().toSet()
            : const {},
      );
    } on FormatException {
      return const SidebarCollections();
    }
  }

  Future<void> pin(SidebarCollection collection) => _update((current) {
    if (current.isPinned(collection) &&
        collection.kind != SidebarCollectionKind.mix) {
      return current;
    }
    return SidebarCollections(
      pinned: [
        ...current.pinned.where((item) => item.key != collection.key),
        collection,
      ],
      hiddenPlaylists: {
        ...current.hiddenPlaylists.where(
          (id) =>
              collection.kind != SidebarCollectionKind.playlist ||
              id != collection.id,
        ),
      },
    );
  });

  Future<void> remove(SidebarCollection collection) => _update(
    (current) => SidebarCollections(
      pinned: current.pinned
          .where((item) => item.key != collection.key)
          .toList(),
      hiddenPlaylists: {
        ...current.hiddenPlaylists,
        if (collection.kind == SidebarCollectionKind.playlist) collection.id!,
      },
    ),
  );

  Future<void> _update(SidebarCollections Function(SidebarCollections) edit) {
    final operation = _writes.then((_) async {
      final current = await future;
      final next = edit(current);
      if (identical(current, next)) return;
      final prefs = await SharedPreferences.getInstance();
      final written = await prefs.setString(
        _key,
        jsonEncode({
          'pins': next.pinned.map((collection) => collection.toJson()).toList(),
          'hiddenPlaylists': next.hiddenPlaylists.toList(),
        }),
      );
      if (!written) throw StateError('Could not save sidebar collections.');
      if (ref.mounted) state = AsyncData(next);
    });
    _writes = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }
}
