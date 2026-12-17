import '../../services/jellyfin/library/track_collection_index.dart';
import '../../storage/database.dart';

class CoverflowItem {
  const CoverflowItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.artItemId,
    required this.tracks,
    this.collection = false,
    this.collectionId,
  });

  final String id;
  final String title;
  final String subtitle;
  final String artItemId;
  final List<Track> tracks;
  final bool collection;
  final String? collectionId;
}

List<CoverflowItem> trackCoverflowItems(List<Track> tracks) => [
  for (final track in tracks)
    CoverflowItem(
      id: 'track:${track.id}',
      title: track.name,
      subtitle: track.artist.isEmpty ? track.album : track.artist,
      artItemId: track.albumId ?? track.id,
      tracks: [track],
    ),
];

List<CoverflowItem> albumCoverflowItems(List<Track> tracks) =>
    collectionCoverflowItems(TrackCollectionIndex(tracks).albums);

List<CoverflowItem> artistCoverflowItems(List<Track> tracks) =>
    collectionCoverflowItems(
      TrackCollectionIndex(tracks).artists,
      artist: true,
    );

List<CoverflowItem> collectionCoverflowItems(
  List<TrackCollection> groups, {
  bool artist = false,
}) {
  final prefix = artist ? 'artist' : 'album';
  final fallback = artist ? 'name' : 'album';
  return [
    for (final group in groups)
      CoverflowItem(
        id: '$prefix:${group.id ?? '$fallback:${group.name}'}',
        title: group.name,
        subtitle: _countLabel(group.tracks.length),
        artItemId: group.artItemId,
        tracks: group.tracks,
        collection: true,
        collectionId: group.id,
      ),
  ];
}

String _countLabel(int count) => '$count ${count == 1 ? 'song' : 'songs'}';
