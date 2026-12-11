import 'package:just_audio/just_audio.dart';

import '../../storage/database.dart';
import '../jellyfin/remote_session.dart';
import 'active_playback_state.dart';
import 'mobile_queue.dart';

const remoteSessionCapabilities = {
  PlaybackCapability.transport,
  PlaybackCapability.volume,
  PlaybackCapability.selection,
  PlaybackCapability.queueEditing,
  PlaybackCapability.shuffle,
  PlaybackCapability.repeat,
};

ActivePlaybackState remoteSessionPlaybackState(
  RemoteSession session, {
  required Map<String, Track> catalog,
  required DateTime receivedAt,
  required bool busy,
  required String? error,
}) {
  final entries = _knownQueueEntries(session, catalog);
  final queue = [for (final entry in entries) entry.track];
  final index = _currentIndex(session, entries);
  final track = index < 0 ? null : queue[index];
  final shownIndex = index < 0 ? null : index;
  return ActivePlaybackState(
    destination: PlaybackDestination.remoteSession,
    track: track,
    index: shownIndex,
    entryId: session.playlistItemId,
    queue: queue,
    upcoming: MobileQueueView.upcoming(queue, shownIndex),
    upcomingOffset: MobileQueueView.offsetFor(shownIndex, queue.length),
    history: const [],
    playing: session.isPlaying,
    position: interpolatedRemotePosition(session, receivedAt),
    duration: track == null ? null : session.duration,
    volumeSlider: session.volume / 100,
    shuffle: session.shuffle,
    repeatMode: loopModeFromJellyfin(session.repeatMode),
    busy: busy,
    recovering: false,
    error: error,
    capabilities: {
      ...remoteSessionCapabilities,
      if (session.canSeek) PlaybackCapability.seek,
    },
    connectedDeviceName: session.deviceName,
  );
}

typedef _QueueEntry = ({RemoteQueueItem item, Track track});

/// The device's queue as library tracks; unknown items are skipped except
/// the current one, which falls back to the metadata the server reports.
List<_QueueEntry> _knownQueueEntries(
  RemoteSession session,
  Map<String, Track> catalog,
) {
  final current = session.nowPlayingItemId;
  final items = session.queue.isEmpty && current != null
      ? [
          RemoteQueueItem(
            itemId: current,
            playlistItemId: session.playlistItemId,
          ),
        ]
      : session.queue;
  return [
    for (final item in items)
      if (catalog[item.itemId] case final track?)
        (item: item, track: track)
      else if (item.itemId == current)
        (item: item, track: _trackFromSession(session)),
  ];
}

int _currentIndex(RemoteSession session, List<_QueueEntry> entries) {
  final current = session.nowPlayingItemId;
  if (current == null) return -1;
  final playlistItemId = session.playlistItemId;
  if (playlistItemId != null) {
    final exact = entries.indexWhere(
      (entry) => entry.item.playlistItemId == playlistItemId,
    );
    if (exact >= 0) return exact;
  }
  return entries.indexWhere((entry) => entry.item.itemId == current);
}

Duration interpolatedRemotePosition(RemoteSession session, DateTime since) {
  if (!session.isPlaying) return session.position;
  final position = session.position + DateTime.now().difference(since);
  if (session.duration > Duration.zero && position > session.duration) {
    return session.duration;
  }
  return position;
}

LoopMode loopModeFromJellyfin(String mode) => switch (mode) {
  'RepeatAll' => LoopMode.all,
  'RepeatOne' => LoopMode.one,
  _ => LoopMode.off,
};

String nextJellyfinRepeatMode(String current) => switch (current) {
  'RepeatNone' => 'RepeatAll',
  'RepeatAll' => 'RepeatOne',
  _ => 'RepeatNone',
};

Track _trackFromSession(RemoteSession session) => Track(
  id: session.nowPlayingItemId!,
  name: session.nowPlayingItemName ?? 'Unknown track',
  album: session.nowPlayingAlbum ?? '',
  artist: session.nowPlayingArtist ?? 'Unknown artist',
  artistItems: '[]',
  labels: '[]',
  durationTicks: session.duration.inMicroseconds * 10,
  container: '',
  favorite: false,
  playCount: 0,
);
