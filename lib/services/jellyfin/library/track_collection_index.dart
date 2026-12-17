import '../../../storage/database.dart';
import '../../../storage/track_artists.dart';
import '../../search/search_text.dart';

/// Album and artist collections for an ordered library snapshot.
class TrackCollectionIndex {
  TrackCollectionIndex(this._tracks);

  final List<Track> _tracks;

  late final List<TrackCollection> albums = _albumGroups();
  late final List<TrackCollection> artists = _artistGroups();

  List<TrackCollection> _albumGroups() {
    final groups = <(String?, String?), _CollectionBuilder>{};
    for (final track in _tracks) {
      if (track.album.isEmpty) continue;
      _addTrack(groups, track.albumId, track.album, track);
    }
    return _byName(groups.values);
  }

  List<TrackCollection> _artistGroups() {
    final groups = <(String?, String?), _CollectionBuilder>{};
    for (final track in _tracks) {
      for (final artist in track.artistCredits) {
        _addTrack(groups, artist.id, artist.name, track);
      }
    }
    return _byName(groups.values);
  }

  static void _addTrack(
    Map<(String?, String?), _CollectionBuilder> groups,
    String? id,
    String name,
    Track track,
  ) {
    final key = id == null ? (null, name) : (id, null);
    final group = groups.putIfAbsent(key, () => _CollectionBuilder(id, name));
    group.names.add(name);
    group.tracks.add(track);
  }

  static List<TrackCollection> _byName(Iterable<_CollectionBuilder> groups) {
    final collections = groups.map((group) => group.build()).toList();
    collections.sort((a, b) => a._sortName.compareTo(b._sortName));
    return List.unmodifiable(collections);
  }
}

class TrackCollection {
  TrackCollection._(this.id, this.name, this.tracks, this._names);

  final String? id;
  final String name;
  final List<Track> tracks;
  final Set<String> _names;

  String get artItemId => tracks.first.albumId ?? tracks.first.id;

  late final String _sortName = name.toLowerCase();
  late final List<String> _searchNames = _names.map(compactSearchText).toList();

  /// Alternate names for the same Jellyfin ID can also find the collection.
  bool matches(List<String> tokens) =>
      tokens.isNotEmpty &&
      _searchNames.any((name) => tokens.every(name.contains));
}

class _CollectionBuilder {
  _CollectionBuilder(this.id, this.name);

  final String? id;
  final String name;
  final Set<String> names = {};
  final List<Track> tracks = [];

  TrackCollection build() =>
      TrackCollection._(id, name, List.unmodifiable(tracks), names);
}
