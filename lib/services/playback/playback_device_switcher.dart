import '../cast/cast_controller.dart';
import '../cast/cast_device.dart';
import '../jellyfin/remote_session.dart';
import 'playback_service.dart';
import 'remote_session_service.dart';

/// Moves the main player between this device, other Spotifin devices and
/// Chromecasts, so only one destination plays at a time.
class PlaybackDeviceSwitcher {
  const PlaybackDeviceSwitcher({
    required PlaybackService local,
    required CastController cast,
    required RemoteSessionService remote,
    // ignore: prefer_initializing_formals
  }) : _local = local,
       // ignore: prefer_initializing_formals
       _cast = cast,
       // ignore: prefer_initializing_formals
       _remote = remote;

  static const _maxHandedOffTracks = 100;

  final PlaybackService _local;
  final CastController _cast;
  final RemoteSessionService _remote;

  Future<void> playOnThisDevice() async {
    if (_cast.ownership != CastOwnership.local) {
      await _cast.disconnect();
      return;
    }
    await _remote.playHere();
  }

  Future<void> playOnRemoteDevice(RemoteSession target) async {
    if (_cast.ownership != CastOwnership.local) {
      await _cast.disconnect(resumeLocal: false);
    }
    _remote.releaseControl();
    if (target.nowPlayingItemId == null) {
      await _handOffLocalQueue(target);
    } else if (_local.playing) {
      await _local.pause();
    }
    await _remote.control(target);
  }

  Future<void> castTo(CastDevice device) async {
    _remote.releaseControl();
    await _cast.connect(device);
  }

  Future<void> _handOffLocalQueue(RemoteSession target) async {
    final index = _local.currentIndex;
    if (index == null || _local.currentTrack == null) return;
    final queue = _local.queue;
    final end = (index + _maxHandedOffTracks).clamp(0, queue.length);
    final itemIds = [for (final track in queue.sublist(index, end)) track.id];
    final position = _local.player.position;
    final wasPlaying = _local.playing;
    await _local.pause();
    await _remote.playItems(target, itemIds, position: position);
    if (!wasPlaying) await _remote.pause(target);
  }
}
