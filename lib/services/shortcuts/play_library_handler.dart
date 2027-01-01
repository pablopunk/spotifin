import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/state/app_controller.dart';
import 'voice_play_resolver.dart';

const playLibraryLink = 'spotifin://play-library';
const playLibraryShuffleLink = 'spotifin://play-library-shuffle';
const playLibraryInOrderLink = 'spotifin://play-library-in-order';
const playSearchLinkPrefix = 'spotifin://play?q=';
const deepLinkChannelName = 'spotifin/deep-link';
const playLibraryTimeout = Duration(seconds: 15);
const playLibraryPollInterval = Duration(milliseconds: 200);
const playLibraryDedupeWindow = Duration(seconds: 3);

enum PlayLibraryMode { shuffle, inOrder }

PlayLibraryMode? _modeForLink(String? link) {
  if (link == playLibraryLink || link == playLibraryShuffleLink) {
    return PlayLibraryMode.shuffle;
  }
  if (link == playLibraryInOrderLink) return PlayLibraryMode.inOrder;
  return null;
}

bool isPlayLibraryLink(String? link) => _modeForLink(link) != null;

/// The request of a `spotifin://play?q=&artist=` link sent by Siri or Gemini.
VoiceRequest? playSearchRequest(String? link) {
  if (link == null || !link.startsWith(playSearchLinkPrefix)) return null;
  final uri = Uri.tryParse(link);
  if (uri == null || uri.scheme != 'spotifin' || uri.host != 'play') {
    return null;
  }
  final params = uri.queryParameters;
  return VoiceRequest(params['q'] ?? '', artist: params['artist'] ?? '');
}

bool _isHandledLink(String? link) =>
    isPlayLibraryLink(link) || playSearchRequest(link) != null;

class PlayLibraryDedupe {
  String? lastLink;
  DateTime? lastAt;

  bool shouldHandle(String? link, DateTime now) {
    if (!_isHandledLink(link)) return false;
    if (link == lastLink &&
        lastAt != null &&
        now.difference(lastAt!) < playLibraryDedupeWindow) {
      return false;
    }
    lastLink = link;
    lastAt = now;
    return true;
  }
}

final _dedupe = PlayLibraryDedupe();

Future<void> configurePlayLibraryShortcut(WidgetRef ref) async {
  const channel = MethodChannel(deepLinkChannelName);
  channel.setMethodCallHandler((call) async {
    if (call.method == 'onLink') {
      final arguments = call.arguments;
      await handlePlayLibraryLink(ref, arguments is String ? arguments : null);
    }
  });
  try {
    final initial = await channel
        .invokeMethod<String>('getInitialLink')
        .timeout(playLibraryTimeout);
    await handlePlayLibraryLink(ref, initial);
  } catch (_) {}
}

Future<void> handlePlayLibraryLink(WidgetRef ref, String? link) async {
  if (!_dedupe.shouldHandle(link, DateTime.now())) return;
  final mode = _modeForLink(link);
  final request = playSearchRequest(link);
  try {
    if (mode != null) {
      await _playLibrary(ref, mode).timeout(playLibraryTimeout);
    } else if (request != null) {
      await _playSearch(ref, request).timeout(playLibraryTimeout);
    }
  } catch (_) {}
}

Future<void> _configurePlayback(WidgetRef ref) async {
  final app = await _waitForReadySession(ref);
  final session = app.session;
  if (session == null) throw StateError('no session');
  await ref
      .read(playbackProvider)
      .configure(
        session,
        smallStreaming: app.smallStreaming,
        normalization: app.normalization,
      );
}

Future<void> _playSearch(WidgetRef ref, VoiceRequest request) async {
  await _configurePlayback(ref);
  final database = ref.read(databaseProvider);
  final plan = resolveVoicePlay(
    request,
    await database.allTracksByDateAdded(),
    await database.allPlaylists(),
  );
  if (plan == null) return;
  await ref
      .read(activePlaybackProvider)
      .replaceQueue(
        plan.tracks,
        startIndex: plan.startIndex,
        shuffle: plan.shuffle,
      );
}

Future<void> _playLibrary(WidgetRef ref, PlayLibraryMode mode) async {
  await _configurePlayback(ref);
  final tracks = await ref.read(databaseProvider).allTracksByDateAdded();
  if (tracks.isEmpty) return;
  await ref
      .read(activePlaybackProvider)
      .replaceQueue(
        tracks,
        startIndex: mode == PlayLibraryMode.inOrder ? 0 : null,
        shuffle: mode == PlayLibraryMode.shuffle,
      );
}

Future<AppState> _waitForReadySession(WidgetRef ref) async {
  for (;;) {
    final state = ref.read(appControllerProvider);
    if (state.status == AppStatus.signedOut) {
      throw StateError('signed out');
    }
    if (state.status == AppStatus.ready && state.session != null) return state;
    await Future.delayed(playLibraryPollInterval);
  }
}
