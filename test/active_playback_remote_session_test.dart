import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:spotifin/services/cast/cast_controller.dart';
import 'package:spotifin/services/jellyfin/remote_session.dart';
import 'package:spotifin/services/playback/active_playback.dart';
import 'package:spotifin/services/playback/remote_session_service.dart';
import 'package:spotifin/storage/database.dart';

import 'support/playback_harness.dart';

class _MockCast extends Mock implements CastController {}

class _MockRemote extends Mock implements RemoteSessionService {}

RemoteSession _remoteSession({bool paused = false}) => RemoteSession(
  id: 'living-room',
  userId: 'user',
  client: 'Spotifin',
  deviceId: 'living-room-device',
  deviceName: 'Living room Mac',
  supportsMediaControl: true,
  isActive: true,
  position: const Duration(seconds: 30),
  duration: const Duration(minutes: 3),
  paused: paused,
  canSeek: true,
  volume: 40,
  repeatMode: 'RepeatAll',
  shuffle: true,
  queue: const [
    RemoteQueueItem(itemId: 'track-0', playlistItemId: 'a'),
    RemoteQueueItem(itemId: 'track-1', playlistItemId: 'b'),
    RemoteQueueItem(itemId: 'track-2', playlistItemId: 'c'),
  ],
  nowPlayingItemId: 'track-1',
  nowPlayingItemName: 'Song track-1',
  playlistItemId: 'b',
);

void main() {
  late PlaybackHarness harness;
  late _MockCast cast;
  late _MockRemote remote;
  late List<Track> catalog;

  setUpAll(() {
    registerFallbackValue(_remoteSession());
    registerFallbackValue(const Duration(seconds: 1));
    registerFallbackValue(<String>[]);
    registerFallbackValue(() {});
  });

  setUp(() async {
    harness = PlaybackHarness();
    await harness.configure();
    catalog = playbackCatalog(3);
    cast = _MockCast();
    _stubCastIdle(cast);
    remote = _MockRemote();
    when(() => remote.addListener(any())).thenReturn(null);
    when(() => remote.removeListener(any())).thenReturn(null);
    when(() => remote.catalog)
        .thenReturn({for (final track in catalog) track.id: track});
    when(() => remote.sessionsReceivedAt).thenReturn(DateTime.now());
    when(() => remote.controlledSession).thenReturn(_remoteSession());
  });

  tearDown(() => harness.dispose());

  ActivePlayback owner() {
    final active = ActivePlayback(
      local: harness.service,
      cast: cast,
      remote: remote,
    );
    addTearDown(active.dispose);
    return active;
  }

  test('mirrors the controlled device in the player state', () {
    final state = owner().state;

    expect(state.destination, PlaybackDestination.remoteSession);
    expect(state.connectedDeviceName, 'Living room Mac');
    expect(state.track?.id, 'track-1');
    expect(state.index, 1);
    expect(state.queue.map((track) => track.id), [
      'track-0',
      'track-1',
      'track-2',
    ]);
    expect(state.playing, isTrue);
    expect(state.volumeSlider, .4);
    expect(state.shuffle, isTrue);
    expect(state.repeatMode, LoopMode.all);
    expect(state.capabilities, contains(PlaybackCapability.seek));
  });

  test('interpolates position without rebuilding the remote queue', () async {
    final active = owner();
    final initial = active.state;
    var notifications = 0;
    active.addListener(() => notifications++);
    final tick = Completer<Duration>();
    void onPosition() => tick.complete(active.position.value);
    active.position.addListener(onPosition);

    final position = await tick.future.timeout(const Duration(seconds: 3));
    active.position.removeListener(onPosition);

    expect(position, greaterThan(initial.position));
    expect(active.state.position, position);
    expect(active.state.queue, same(initial.queue));
    expect(active.state.upcoming, same(initial.upcoming));
    expect(notifications, 0);
  });

  test('routes transport to the controlled device, not local audio', () async {
    when(() => remote.next(any())).thenAnswer((_) async {});
    when(() => remote.pause(any())).thenAnswer((_) async {});
    final active = owner();

    await active.next();
    await active.toggle();

    verify(() => remote.next(any())).called(1);
    verify(() => remote.pause(any())).called(1);
    expect(harness.player.playing, isFalse);
  });

  test('plays a picked track on the controlled device', () async {
    when(
      () => remote.playItems(
        any(),
        any(),
        startIndex: any(named: 'startIndex'),
        position: any(named: 'position'),
      ),
    ).thenAnswer((_) async {});

    await owner().playTrack(catalog[2], catalog);

    verify(
      () => remote.playItems(
        any(),
        ['track-0', 'track-1', 'track-2'],
        startIndex: 2,
        position: any(named: 'position'),
      ),
    ).called(1);
  });

  test('rejects queue edits the remote protocol cannot express', () {
    expect(
      () => owner().removeAt(0),
      throwsA(isA<PlaybackActionUnavailable>()),
    );
  });

  test('falls back to local playback once control is released', () {
    when(() => remote.controlledSession).thenReturn(null);

    expect(owner().state.destination, PlaybackDestination.local);
  });
}

void _stubCastIdle(_MockCast cast) {
  when(() => cast.ownership).thenReturn(CastOwnership.local);
  when(() => cast.castQueue).thenReturn(const []);
  when(() => cast.remoteIndex).thenReturn(0);
  when(() => cast.remoteTrack).thenReturn(null);
  when(() => cast.remoteEntryId).thenReturn(null);
  when(() => cast.castHistory).thenReturn(const []);
  when(() => cast.remotePlaying).thenReturn(false);
  when(() => cast.remotePosition).thenReturn(Duration.zero);
  when(() => cast.remoteDuration).thenReturn(null);
  when(() => cast.remoteVolume).thenReturn(1.0);
  when(() => cast.castShuffle).thenReturn(false);
  when(() => cast.castRepeatMode).thenReturn(LoopMode.off);
  when(() => cast.positionStream).thenAnswer((_) => Stream<Duration>.empty());
  when(() => cast.addListener(any<VoidCallback>())).thenReturn(null);
  when(() => cast.removeListener(any<VoidCallback>())).thenReturn(null);
}
