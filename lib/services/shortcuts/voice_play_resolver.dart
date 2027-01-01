import '../../features/car/car_content.dart';
import '../../storage/database.dart';
import '../../storage/track_artists.dart';
import '../search/search_text.dart';

const voiceSearchResultLimit = 50;

class VoiceRequest {
  const VoiceRequest(this.query, {this.artist = ''});

  final String query;
  final String artist;
}

class VoicePlayPlan {
  const VoicePlayPlan(this.tracks, {this.startIndex, required this.shuffle});

  final List<Track> tracks;
  final int? startIndex;
  final bool shuffle;
}

final _nonLetterOrDigit = RegExp(r'[^\p{L}\p{N}]', unicode: true);

/// Case-, accent- and punctuation-free key that keeps every script, so
/// "blink 182" matches "blink-182" and "кино" matches "Кино".
String voiceMatchKey(String text) =>
    normalizeSearchText(text).replaceAll(_nonLetterOrDigit, '');

/// Picks what a voice request ("play Rosalía", "play Motomami") should queue.
///
/// A spoken artist narrows the library first. Exact names then win in this
/// order: playlist, artist, album. Anything else falls back to track search.
VoicePlayPlan? resolveVoicePlay(
  VoiceRequest request,
  List<Track> library,
  List<Playlist> playlists,
) {
  final artistTracks = _tracksByArtist(voiceMatchKey(request.artist), library);
  final scope = artistTracks.isEmpty ? library : artistTracks;
  if (request.query.trim().isEmpty) {
    return scope.isEmpty ? null : VoicePlayPlan(scope, shuffle: true);
  }
  final key = voiceMatchKey(request.query);
  if (key.isEmpty) return null;
  return (artistTracks.isEmpty
          ? _playlistPlan(key, library, playlists)
          : null) ??
      _artistPlan(key, scope) ??
      _albumPlan(key, scope) ??
      _searchPlan(request.query, key, scope);
}

List<Track> _tracksByArtist(String key, List<Track> library) => key.isEmpty
    ? const []
    : [
        for (final track in library)
          if (track.artistCredits.any(
            (credit) => voiceMatchKey(credit.name) == key,
          ))
            track,
      ];

VoicePlayPlan? _playlistPlan(
  String key,
  List<Track> library,
  List<Playlist> playlists,
) {
  final byId = {for (final track in library) track.id: track};
  for (final playlist in playlists) {
    if (voiceMatchKey(playlist.name) != key) continue;
    final tracks = [for (final id in playlistTrackIds(playlist)) ?byId[id]];
    if (tracks.isNotEmpty) {
      return VoicePlayPlan(tracks, startIndex: 0, shuffle: false);
    }
  }
  return null;
}

VoicePlayPlan? _artistPlan(String key, List<Track> scope) {
  final tracks = _tracksByArtist(key, scope);
  return tracks.isEmpty ? null : VoicePlayPlan(tracks, shuffle: true);
}

VoicePlayPlan? _albumPlan(String key, List<Track> scope) {
  final first = scope.where((t) => voiceMatchKey(t.album) == key).firstOrNull;
  if (first == null) return null;
  final albumKey = _albumIdentity(first);
  final tracks = scope.where((t) => _albumIdentity(t) == albumKey).toList()
    ..sort((a, b) => a.name.compareTo(b.name));
  return VoicePlayPlan(tracks, startIndex: 0, shuffle: false);
}

String _albumIdentity(Track track) {
  final id = track.albumId?.trim();
  return id == null || id.isEmpty ? 'name::${track.album.trim()}' : id;
}

VoicePlayPlan? _searchPlan(String query, String key, List<Track> scope) {
  final byId = {for (final track in scope) track.id: track};
  final ranked = [
    for (final ref in searchCatalog(
      scope,
      query,
      limit: voiceSearchResultLimit,
    ))
      ?byId[ref.id],
  ];
  final tracks = ranked.isNotEmpty ? ranked : _substringMatches(key, scope);
  return tracks.isEmpty
      ? null
      : VoicePlayPlan(tracks, startIndex: 0, shuffle: false);
}

/// Catches scripts the Latin-only ranked search cannot tokenize.
List<Track> _substringMatches(String key, List<Track> scope) => scope
    .where(
      (t) => voiceMatchKey('${t.name} ${t.artist} ${t.album}').contains(key),
    )
    .take(voiceSearchResultLimit)
    .toList();
