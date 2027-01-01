import '../../features/car/car_content.dart';
import '../../storage/database.dart';
import '../../storage/track_artists.dart';
import '../search/search_text.dart';

const voiceSearchResultLimit = 50;

class VoicePlayPlan {
  const VoicePlayPlan(this.tracks, {this.startIndex, required this.shuffle});

  final List<Track> tracks;
  final int? startIndex;
  final bool shuffle;
}

/// Picks what a voice request ("play Rosalía", "play Motomami") should queue.
///
/// Exact names win in this order: playlist, artist, album. Anything else
/// falls back to the ranked track search, starting at the best match.
VoicePlayPlan? resolveVoicePlay(
  String query,
  List<Track> library,
  List<Playlist> playlists,
) {
  final key = compactSearchText(query);
  if (key.isEmpty) {
    return library.isEmpty ? null : VoicePlayPlan(library, shuffle: true);
  }
  return _playlistPlan(key, library, playlists) ??
      _artistPlan(key, library) ??
      _albumPlan(key, library) ??
      _searchPlan(query, library);
}

VoicePlayPlan? _playlistPlan(
  String key,
  List<Track> library,
  List<Playlist> playlists,
) {
  final byId = {for (final track in library) track.id: track};
  for (final playlist in playlists) {
    if (compactSearchText(playlist.name) != key) continue;
    final tracks = [for (final id in playlistTrackIds(playlist)) ?byId[id]];
    if (tracks.isNotEmpty) {
      return VoicePlayPlan(tracks, startIndex: 0, shuffle: false);
    }
  }
  return null;
}

VoicePlayPlan? _artistPlan(String key, List<Track> library) {
  final tracks = [
    for (final track in library)
      if (track.artistCredits.any(
        (credit) => compactSearchText(credit.name) == key,
      ))
        track,
  ];
  return tracks.isEmpty ? null : VoicePlayPlan(tracks, shuffle: true);
}

VoicePlayPlan? _albumPlan(String key, List<Track> library) {
  final tracks = [
    for (final track in library)
      if (compactSearchText(track.album) == key) track,
  ];
  return tracks.isEmpty
      ? null
      : VoicePlayPlan(tracks, startIndex: 0, shuffle: false);
}

VoicePlayPlan? _searchPlan(String query, List<Track> library) {
  final byId = {for (final track in library) track.id: track};
  final tracks = [
    for (final ref in searchCatalog(
      library,
      query,
      limit: voiceSearchResultLimit,
    ))
      ?byId[ref.id],
  ];
  return tracks.isEmpty
      ? null
      : VoicePlayPlan(tracks, startIndex: 0, shuffle: false);
}
