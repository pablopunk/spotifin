import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show IndexedAudioSource;

import 'support/playback_harness.dart';

void main() {
  test('play next puts the track right after the current one in audio '
      'even when the backend insert appends', () async {
    final harness = PlaybackHarness();
    addTearDown(harness.dispose);
    await harness.configure();
    harness.player.insertAppendsLikeMediaKit = true;

    await harness.service.replaceQueue(playbackCatalog(4), startIndex: 0);
    await harness.settle();
    await harness.service.addNextToQueue([playbackTrack(99)]);
    await harness.settle();

    expect(_audioTrackIds(harness), harness.service.queue.map((t) => t.id));

    await harness.service.playUpcomingIndex(1);
    await harness.settle();

    expect(harness.service.currentTrack?.id, 'track-99');
    expect(harness.player.currentIndex, 1);
    expect(_audioTrackIds(harness)[harness.player.currentIndex!], 'track-99');
  });

  test('play next keeps several tracks in order in audio', () async {
    final harness = PlaybackHarness();
    addTearDown(harness.dispose);
    await harness.configure();
    harness.player.insertAppendsLikeMediaKit = true;

    await harness.service.replaceQueue(playbackCatalog(4), startIndex: 1);
    await harness.settle();
    await harness.service.addNextToQueue([
      playbackTrack(97),
      playbackTrack(98),
    ]);
    await harness.settle();

    expect(_audioTrackIds(harness), [
      'track-0',
      'track-1',
      'track-97',
      'track-98',
      'track-2',
      'track-3',
    ]);
    expect(_audioTrackIds(harness), harness.service.queue.map((t) => t.id));
  });
}

List<String> _audioTrackIds(PlaybackHarness harness) => [
  for (final source in harness.player.sources)
    (source as IndexedAudioSource).tag.id as String,
];
