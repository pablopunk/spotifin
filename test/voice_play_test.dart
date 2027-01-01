import 'package:flutter_test/flutter_test.dart';
import 'package:spotifin/services/shortcuts/play_library_handler.dart';
import 'package:spotifin/services/shortcuts/voice_play_resolver.dart';
import 'package:spotifin/storage/database.dart';

Track _track(
  String id,
  String name, {
  String artist = 'X',
  String album = '',
}) => Track(
  id: id,
  name: name,
  album: album,
  artist: artist,
  artistItems: '[]',
  labels: '[]',
  durationTicks: 0,
  container: 'mp3',
  favorite: false,
  playCount: 0,
);

final _library = [
  _track('1', 'Saoko', artist: 'ROSALÍA', album: 'Motomami'),
  _track('2', 'Candy', artist: 'ROSALÍA', album: 'Motomami'),
  _track('3', 'Malamente', artist: 'ROSALÍA', album: 'El Mal Querer'),
  _track('4', 'Despechá', artist: 'Bad Bunny, ROSALÍA', album: 'Single'),
  _track('5', 'Motomami Intro', artist: 'Someone', album: 'Other'),
  _track('6', 'Dammit', artist: 'blink-182', album: 'Dude Ranch'),
  _track('7', 'Dammit', artist: 'Cover Band', album: 'Covers'),
  _track('8', 'Группа крови', artist: 'Кино', album: 'Группа крови'),
  _track('9', 'Lemon', artist: '米津玄師', album: 'STRAY SHEEP'),
];

const _gym = Playlist(id: 'p', name: 'Gym', trackIds: '["3","1"]');

void main() {
  test('parses spoken requests only from play links', () {
    final request = playSearchRequest(
      'spotifin://play?q=Dammit&artist=blink%20182',
    )!;
    expect(request.query, 'Dammit');
    expect(request.artist, 'blink 182');
    expect(
      playSearchRequest('spotifin://play?q=Rosal%C3%ADa')!.query,
      'Rosalía',
    );
    expect(playSearchRequest('spotifin://play?q=')!.query, '');
    expect(playSearchRequest('spotifin://play-library'), isNull);
    expect(playSearchRequest('https://play?q=x'), isNull);
    expect(playSearchRequest(null), isNull);
  });

  test('an empty query shuffles the library', () {
    final plan = resolveVoicePlay(VoiceRequest(' '), _library, const [])!;
    expect(plan.tracks, hasLength(_library.length));
    expect(plan.shuffle, isTrue);
  });

  test('a playlist name plays it in order', () {
    final plan = resolveVoicePlay(VoiceRequest('gym'), _library, const [_gym])!;
    expect(plan.tracks.map((t) => t.id), ['3', '1']);
    expect(plan.startIndex, 0);
    expect(plan.shuffle, isFalse);
  });

  test('an artist name shuffles every track they appear on', () {
    final plan = resolveVoicePlay(VoiceRequest('rosalia'), _library, const [])!;
    expect(plan.tracks.map((t) => t.id), ['1', '2', '3', '4']);
    expect(plan.shuffle, isTrue);
  });

  test('an album name beats a track that contains it', () {
    final plan = resolveVoicePlay(
      VoiceRequest('Motomami'),
      _library,
      const [],
    )!;
    expect(plan.tracks.map((t) => t.id), ['2', '1']);
    expect(plan.shuffle, isFalse);
  });

  test('other queries start at the best track match', () {
    final plan = resolveVoicePlay(
      VoiceRequest('malamente'),
      _library,
      const [],
    )!;
    expect(plan.tracks.first.id, '3');
    expect(plan.startIndex, 0);
  });

  test('no match plays nothing', () {
    expect(resolveVoicePlay(VoiceRequest('zzzz'), _library, const []), isNull);
  });

  test('a spoken artist picks their version of a song', () {
    final plan = resolveVoicePlay(
      const VoiceRequest('dammit', artist: 'blink 182'),
      _library,
      const [],
    )!;
    expect(plan.tracks.map((t) => t.id), ['6']);
  });

  test('an artist alone shuffles their tracks', () {
    final plan = resolveVoicePlay(
      const VoiceRequest('', artist: 'Blink-182'),
      _library,
      const [],
    )!;
    expect(plan.tracks.map((t) => t.id), ['6']);
    expect(plan.shuffle, isTrue);
  });

  test('non Latin names match instead of shuffling everything', () {
    final artist = resolveVoicePlay(
      const VoiceRequest('кино'),
      _library,
      const [],
    )!;
    expect(artist.tracks.map((t) => t.id), ['8']);
    final track = resolveVoicePlay(
      const VoiceRequest('米津'),
      _library,
      const [],
    )!;
    expect(track.tracks.map((t) => t.id), ['9']);
    expect(
      resolveVoicePlay(const VoiceRequest('!!!'), _library, const []),
      isNull,
    );
  });
}
