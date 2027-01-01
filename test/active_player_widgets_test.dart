import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mocktail/mocktail.dart';
import 'package:spotifin/app/providers.dart';
import 'package:spotifin/app/state/app_controller.dart';
import 'package:spotifin/app/theme.dart';
import 'package:spotifin/features/common/artwork.dart';
import 'package:spotifin/features/player/player_bar.dart';
import 'package:spotifin/features/player/playback_position_slider.dart';
import 'package:spotifin/features/player/player_card.dart';
import 'package:spotifin/features/shell/shell_controller.dart';
import 'package:spotifin/features/shell/shell_screen.dart';
import 'package:spotifin/features/shell/sidebar.dart';
import 'package:spotifin/services/cast/cast_controller.dart';
import 'package:spotifin/services/cast/cast_sender.dart';
import 'package:spotifin/services/jellyfin/session.dart';
import 'package:spotifin/services/lyrics/lyrics_service.dart';
import 'package:spotifin/services/lyrics/lyric_line.dart';
import 'package:spotifin/services/playback/active_playback_state.dart';
import 'package:spotifin/services/playback/remote_session_service.dart';
import 'package:spotifin/storage/database.dart';

import 'support/fake_active_playback.dart';

class _MockRemoteSessions extends Mock implements RemoteSessionService {}

class _MockCast extends Mock implements CastController {}

class _MockLyrics extends Mock implements LyricsService {}

class _AuthenticatedAppController extends AppController {
  @override
  AppState build() => const AppState(
    status: AppStatus.ready,
    session: JellyfinSession(
      serverUrl: 'https://jellyfin.example.com',
      serverId: 'server',
      deviceId: 'device',
      userId: 'user',
      userName: 'Pablo',
      accessToken: 'token',
    ),
  );
}

class _FakeSession extends Fake implements JellyfinSession {}

class _FakeTrack extends Fake implements Track {}

Track _track(String id, String name) => Track(
  id: id,
  name: name,
  album: 'Album',
  albumId: 'album-$id',
  artist: 'Artist $id',
  artistItems: '[]',
  labels: '[]',
  durationTicks: 1800000000,
  favorite: false,
  playCount: 0,
  normalizationGain: null,
  albumNormalizationGain: null,
  container: 'mp3',
);

ActivePlaybackState _localState(
  Track track, {
  Duration duration = const Duration(minutes: 3),
}) => ActivePlaybackState(
  destination: PlaybackDestination.local,
  track: track,
  index: 0,
  entryId: 'entry-local',
  queue: [track],
  upcoming: [track],
  upcomingOffset: 0,
  history: const [],
  playing: true,
  position: const Duration(seconds: 10),
  duration: duration,
  volumeSlider: 1,
  shuffle: false,
  repeatMode: LoopMode.off,
  busy: false,
  recovering: false,
  capabilities: PlaybackCapability.values.toSet(),
);

ActivePlaybackState _castState({
  required Track track,
  bool playing = true,
  Duration position = const Duration(seconds: 30),
  bool recovering = false,
}) => ActivePlaybackState(
  destination: PlaybackDestination.cast,
  track: track,
  index: 0,
  entryId: 'entry-remote',
  queue: [track],
  upcoming: [track],
  upcomingOffset: 0,
  history: const [],
  playing: playing,
  position: position,
  duration: const Duration(minutes: 3),
  volumeSlider: 0.4,
  shuffle: false,
  repeatMode: LoopMode.off,
  busy: false,
  recovering: recovering,
  capabilities: recovering
      ? const {}
      : const {
          PlaybackCapability.transport,
          PlaybackCapability.seek,
          PlaybackCapability.volume,
          PlaybackCapability.selection,
          PlaybackCapability.queueEditing,
          PlaybackCapability.shuffle,
        },
  connectedDeviceName: 'Living Room',
);

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeTrack());
    registerFallbackValue(_FakeSession());
    registerFallbackValue(const Duration(seconds: 1));
  });

  Future<void> pumpBar(
    WidgetTester tester,
    FakeActivePlayback active, {
    LyricsService? lyrics,
    Size size = const Size(390, 844),
    Widget child = const PlayerBar(),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final remote = _MockRemoteSessions();
    when(() => remote.addListener(any())).thenReturn(null);
    when(() => remote.removeListener(any())).thenReturn(null);
    when(() => remote.sessions).thenReturn([]);
    // The device picker controller is stubbed so no real sender, database,
    // or discovery work starts while the owner drives the UI.
    final cast = _MockCast();
    when(() => cast.addListener(any())).thenReturn(null);
    when(() => cast.removeListener(any())).thenReturn(null);
    when(() => cast.isSupported).thenReturn(false);
    when(() => cast.isCasting).thenReturn(false);
    when(() => cast.connectionState)
        .thenReturn(CastConnectionState.disconnected);
    when(() => cast.connectedDeviceName).thenReturn(null);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activePlaybackProvider.overrideWithValue(active),
          appControllerProvider.overrideWith(_AuthenticatedAppController.new),
          remoteSessionProvider.overrideWithValue(remote),
          downloadStatusesProvider.overrideWith(
            (ref) => Stream.value(const {}),
          ),
          allTracksStreamProvider.overrideWithValue(const Stream.empty()),
          castControllerProvider.overrideWithValue(cast),
          if (lyrics != null) lyricsProvider.overrideWithValue(lyrics),
        ],
        child: MaterialApp(home: Scaffold(body: child)),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows the remote track while casting', (tester) async {
    final active = FakeActivePlayback();
    await pumpBar(tester, active);

    active.emit(_localState(_track('local', 'Local Song')));
    await tester.pump();
    expect(find.text('Local Song'), findsOneWidget);

    active.emit(_castState(track: _track('remote', 'Remote Song')));
    await tester.pump();
    expect(find.text('Remote Song'), findsOneWidget);
    expect(find.text('Casting to Living Room · Artist remote'), findsOneWidget);
    expect(find.text('Local Song'), findsNothing);
  });

  testWidgets('desktop places one devices button along the bottom', (
    tester,
  ) async {
    final controller = ShellController();
    addTearDown(controller.dispose);
    final active = FakeActivePlayback();
    const size = Size(1000, 800);
    await pumpBar(
      tester,
      active,
      size: size,
      child: MediaQuery(
        data: const MediaQueryData(size: size),
        child: ShellScreen(controller: controller),
      ),
    );

    final devices = find.byTooltip('Connect to a device');
    expect(devices, findsOneWidget);
    expect(tester.getCenter(devices).dx, greaterThan(900));
    expect(tester.getCenter(devices).dy, greaterThan(750));

    active.emit(_localState(_track('local', 'Local Song')));
    await tester.pump();

    expect(devices, findsOneWidget);
    expect(
      find.descendant(of: find.byType(PlayerBar), matching: devices),
      findsOneWidget,
    );
    final sidebar = find.byType(SpotifinSidebar);
    final original = tester.widget<SpotifinSidebar>(sidebar);
    active.emit(_localState(_track('next', 'Next Song')));
    await tester.pump();

    expect(find.text('Next Song'), findsOneWidget);
    expect(tester.widget<SpotifinSidebar>(sidebar), same(original));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('paused cast routes toggle to the owner', (tester) async {
    final active = FakeActivePlayback();
    await pumpBar(tester, active);
    active.emit(
      _castState(track: _track('remote', 'Remote Song'), playing: false),
    );
    await tester.pump();

    expect(find.text('Remote Song'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pump();
    expect(active.actions, ['toggle']);
  });

  testWidgets('compact player keeps transport and device options reachable', (
    tester,
  ) async {
    final active = FakeActivePlayback();
    await pumpBar(tester, active, size: const Size(320, 844));
    active.emit(_localState(_track('local', 'Hold My Hand')));
    await tester.pump();

    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Pause'));
    await tester.tap(find.byTooltip('Next'));
    expect(active.actions, ['toggle', 'next']);

    await tester.tap(find.text('Hold My Hand'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Previous'), findsOneWidget);
    expect(find.byTooltip('Connect to a device'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unknown track duration does not break the compact player', (
    tester,
  ) async {
    final active = FakeActivePlayback();
    await pumpBar(tester, active);
    active.emit(
      _localState(_track('local', 'Unknown duration'), duration: Duration.zero),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    final progress = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(progress.value!.isFinite, isTrue);
  });

  testWidgets('local to cast to local updates', (tester) async {
    final active = FakeActivePlayback();
    await pumpBar(tester, active);

    active.emit(_localState(_track('a', 'Song A')));
    await tester.pump();
    expect(find.text('Song A'), findsOneWidget);

    active.emit(_castState(track: _track('b', 'Song B')));
    await tester.pump();
    expect(find.text('Song B'), findsOneWidget);

    active.emit(_localState(_track('a', 'Song A')));
    await tester.pump();
    expect(find.text('Song A'), findsOneWidget);
    expect(find.text('Song B'), findsNothing);
  });

  testWidgets('desktop sliders have labels and respect receiver recovery', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final active = FakeActivePlayback();
    final track = _track('remote', 'Remote Song');
    await pumpBar(tester, active, size: const Size(1440, 1000));
    active.emit(_castState(track: track, playing: false));
    await tester.pump();

    expect(find.byTooltip('Play'), findsOneWidget);
    final position = tester.getSemantics(
      find.bySemanticsLabel('Playback position'),
    );
    expect(position.getSemanticsData().value, '0:30 of 3:00');
    active.emitPosition(const Duration(seconds: 42));
    await tester.pump();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Playback position'))
          .getSemanticsData()
          .value,
      '0:42 of 3:00',
    );
    expect(find.text('0:42'), findsOneWidget);
    final volume = tester.getSemantics(find.bySemanticsLabel('Volume'));
    expect(volume.getSemanticsData().value, '40%');
    await tester.tap(find.byType(Slider).first);
    expect(active.actions, ['seek']);

    active.emit(_castState(track: track, recovering: true));
    await tester.pump();
    for (final slider in tester.widgetList<Slider>(find.byType(Slider))) {
      expect(slider.onChanged, isNull);
    }
    semantics.dispose();
  });

  testWidgets('player card shows the track, controls and three panel tabs', (
    tester,
  ) async {
    final active = FakeActivePlayback();
    await pumpBar(
      tester,
      active,
      size: const Size(372, 560),
      child: const PlayerCard(),
    );
    active.emit(_localState(_track('local', 'Local Song')));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Local Song'), findsOneWidget);
    expect(find.byTooltip('Previous'), findsOneWidget);
    expect(find.byTooltip('Lyrics'), findsOneWidget);
    expect(find.byTooltip('Queue'), findsOneWidget);
    expect(find.byTooltip('History'), findsOneWidget);
    expect(find.byTooltip('Now playing'), findsNothing);
    expect(find.byType(Slider), findsOneWidget);
  });

  testWidgets('player card gives spare height to the artwork', (tester) async {
    final active = FakeActivePlayback();
    await pumpBar(
      tester,
      active,
      size: const Size(330, 356),
      child: const SizedBox(height: 356, child: PlayerCard()),
    );
    active.emit(_localState(_track('local', 'Local Song')));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(Artwork).evaluate().length, 1);
    expect(tester.getSize(find.byType(Artwork)).width, greaterThan(64));
  });

  testWidgets('wide player card puts the artwork beside the details', (
    tester,
  ) async {
    final active = FakeActivePlayback();
    await pumpBar(
      tester,
      active,
      size: const Size(653, 356),
      child: const SizedBox(height: 356, child: PlayerCard()),
    );
    active.emit(_localState(_track('local', 'Local Song')));
    await tester.pump();

    expect(tester.takeException(), isNull);
    final artwork = tester.getRect(find.byType(Artwork));
    final title = tester.getTopLeft(find.text('Local Song'));
    expect(artwork.right, lessThanOrEqualTo(title.dx));
    expect(find.byType(Slider), findsOneWidget);
    final slider = tester.getRect(find.byType(Slider));
    expect(slider.top, greaterThan(artwork.bottom - 1));
    expect(slider.width, greaterThan(400));
  });

  testWidgets('player card stays usable in a short half screen', (
    tester,
  ) async {
    final active = FakeActivePlayback();
    await pumpBar(
      tester,
      active,
      size: const Size(330, 300),
      child: const SizedBox(height: 300, child: PlayerCard()),
    );
    active.emit(_localState(_track('local', 'Local Song')));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Local Song'), findsOneWidget);
  });

  testWidgets('desktop bar fits an unfolded iPhone Duo in landscape', (
    tester,
  ) async {
    final active = FakeActivePlayback();
    await pumpBar(tester, active, size: const Size(951, 669));
    active.emit(_localState(_track('local', 'Local Song')));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Queue'), findsOneWidget);
    final sliderWidth = tester
        .getSize(find.byType(PlaybackPositionSlider))
        .width;
    expect(sliderWidth, greaterThan(951 * 0.6));
  });

  testWidgets('receiver loss retains the recovery display', (tester) async {
    final active = FakeActivePlayback();
    await pumpBar(tester, active);

    active.emit(
      _castState(track: _track('remote', 'Remote Song'), recovering: true),
    );
    await tester.pump();

    // The bar stays visible with the recovery track even though no local
    // track is selected.
    expect(find.text('Remote Song'), findsOneWidget);
  });

  testWidgets('remote lyric progress seeks through the owner', (tester) async {
    const phoneSize = Size(390, 1400);
    const longLine =
        'This line is long enough to wrap across multiple lines on a phone.';
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = phoneSize;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final lyrics = _MockLyrics();
    when(() => lyrics.find(any(), any())).thenAnswer(
      (_) async => const [
        LyricLine('hello', Duration(seconds: 10)),
        LyricLine('world', Duration(seconds: 60)),
        LyricLine(longLine, null),
      ],
    );
    final active = FakeActivePlayback();
    await pumpBar(tester, active, lyrics: lyrics, size: phoneSize);
    active.emit(_castState(track: _track('remote', 'Remote Song')));
    await tester.pump();

    // Open the now-playing sheet and switch to the Lyrics tab.
    await tester.tap(find.text('Remote Song'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Lyrics'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('hello'), findsOneWidget);
    expect(find.text('world'), findsOneWidget);
    final shortLyric = find.text('hello');
    final lyricTheme = Theme.of(tester.element(shortLyric)).textTheme;
    expect(
      tester.widget<Text>(shortLyric).style?.fontSize,
      lyricTheme.headlineSmall?.fontSize,
    );
    expect(
      tester.getSize(find.text(longLine)).height,
      greaterThan(tester.getSize(shortLyric).height),
    );
    Color? lineColor(String line) =>
        tester.widget<Text>(find.text(line)).style?.color;
    expect(lineColor('hello'), SpotifinColors.accent);
    active.emitPosition(const Duration(seconds: 65));
    await tester.pump();
    expect(lineColor('hello'), SpotifinColors.textMuted);
    expect(lineColor('world'), SpotifinColors.accent);

    await tester.tap(find.text('world'));
    await tester.pump();
    expect(active.actions, contains('seek'));
    expect(active.actionArguments['seek'], [const Duration(seconds: 60)]);
  });

  testWidgets('queue actions route through the owner while casting', (
    tester,
  ) async {
    final active = FakeActivePlayback();
    await pumpBar(tester, active, size: const Size(390, 1400));
    active.emit(_castState(track: _track('remote', 'Remote Song')));
    await tester.pump();

    await tester.tap(find.text('Remote Song'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    final tabBar = find.byType(TabBar);
    final tabStrip = find.descendant(
      of: tabBar,
      matching: find.byType(SingleChildScrollView),
    );
    expect(tester.widget<TabBar>(tabBar).tabAlignment, TabAlignment.center);
    expect(tester.getCenter(tabStrip).dx, closeTo(195, 1));

    final selectedTile = tester.widget<ListTile>(
      find.byWidgetPredicate((widget) => widget is ListTile && widget.selected),
    );
    expect(selectedTile.selectedTileColor, SpotifinColors.controlFill);

    await tester.tap(find.byTooltip('Next').last);
    await tester.pump();
    expect(active.actions, contains('next'));
  });
}
