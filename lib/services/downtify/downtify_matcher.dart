import '../../services/search/search_text.dart';
import '../../storage/database.dart';
import 'downtify_models.dart';

class DowntifyMatcher {
  DowntifyMatcher._(this._tracks);

  // Drift emits a new list for each library snapshot. Weak keys let old
  // snapshots go when the last screen stops using them.
  static final _matchers = Expando<DowntifyMatcher>();

  factory DowntifyMatcher.forTracks(List<Track> tracks) =>
      _matchers[tracks] ??= DowntifyMatcher._(tracks);

  final List<Track> _tracks;
  late final _byTitle = _indexTitles();

  Map<String, List<Track>> _indexTitles() {
    final titles = <String, List<Track>>{};
    for (final track in _tracks) {
      (titles[_normalize(track.name)] ??= []).add(track);
    }
    return titles;
  }

  Track? findMatch(DowntifySong song) {
    final candidates = _byTitle[_normalize(song.name)];
    if (candidates == null) return null;
    final artists = song.artists
        .map(_normalize)
        .where((value) => value.isNotEmpty)
        .toSet();
    final matches = candidates.where((track) {
      final localArtists = track.artist
          .split(RegExp(r'[,;]'))
          .map(_normalize)
          .where((value) => value.isNotEmpty);
      return artists.isNotEmpty && localArtists.any(artists.contains);
    }).toList();
    if (matches.length <= 1 || song.duration == null) {
      return matches.firstOrNull;
    }
    return matches.where((track) {
      final difference =
          (track.durationTicks ~/ 10000000) - song.duration!.inSeconds;
      return difference.abs() <= 5;
    }).firstOrNull;
  }

  bool isDuplicate(DowntifySong song) => findMatch(song) != null;

  String _normalize(String value) =>
      normalizeSearchText(value)
          .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
          .trim()
          .replaceAll(RegExp(r'\s+'), ' ');
}
