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
];

const _gym = Playlist(id: 'p', name: 'Gym', trackIds: '["3","1"]');

void main() {
  test('parses spoken queries only from play links', () {
    expect(playSearchQuery('spotifin://play?q=Rosal%C3%ADa'), 'Rosalía');
    expect(playSearchQuery('spotifin://play?q='), '');
    expect(playSearchQuery('spotifin://play-library'), isNull);
    expect(playSearchQuery('https://play?q=x'), isNull);
    expect(playSearchQuery(null), isNull);
  });

  test('an empty query shuffles the library', () {
    final plan = resolveVoicePlay(' ', _library, const [])!;
    expect(plan.tracks, hasLength(5));
    expect(plan.shuffle, isTrue);
  });

  test('a playlist name plays it in order', () {
    final plan = resolveVoicePlay('gym', _library, const [_gym])!;
    expect(plan.tracks.map((t) => t.id), ['3', '1']);
    expect(plan.startIndex, 0);
    expect(plan.shuffle, isFalse);
  });

  test('an artist name shuffles every track they appear on', () {
    final plan = resolveVoicePlay('rosalia', _library, const [])!;
    expect(plan.tracks.map((t) => t.id), ['1', '2', '3', '4']);
    expect(plan.shuffle, isTrue);
  });

  test('an album name beats a track that contains it', () {
    final plan = resolveVoicePlay('Motomami', _library, const [])!;
    expect(plan.tracks.map((t) => t.id), ['1', '2']);
    expect(plan.shuffle, isFalse);
  });

  test('other queries start at the best track match', () {
    final plan = resolveVoicePlay('malamente', _library, const [])!;
    expect(plan.tracks.first.id, '3');
    expect(plan.startIndex, 0);
  });

  test('no match plays nothing', () {
    expect(resolveVoicePlay('zzzz', _library, const []), isNull);
  });
}
