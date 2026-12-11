import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../services/jellyfin/remote_session.dart';
import '../common/artwork.dart';
import 'playback_device_menu.dart';

/// Shown when nothing plays here but another Spotifin device is active;
/// tapping it makes the main player control that device.
class RemoteNowPlayingBar extends ConsumerWidget {
  const RemoteNowPlayingBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(remoteSessionProvider);
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        if (service.sessions.isEmpty) return const SizedBox.shrink();
        final session = service.sessions.firstWhere(
          (session) => session.nowPlayingItemId != null,
          orElse: () => service.sessions.first,
        );
        return Material(
          type: MaterialType.transparency,
          child: ListTile(
            minTileHeight: 72,
            onTap: session.nowPlayingItemId == null
                ? () => showPlaybackDeviceMenu(context, ref)
                : () => _control(context, ref, session),
            leading: session.nowPlayingItemId == null
                ? const SizedBox.square(
                    dimension: 48,
                    child: Icon(Icons.devices_rounded),
                  )
                : Artwork(
                    itemId: session.nowPlayingItemId!,
                    size: 48,
                    borderRadius: SpotifinRadii.small,
                  ),
            title: Text(
              session.nowPlayingItemName ?? session.deviceName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              session.nowPlayingItemName == null
                  ? 'Nothing playing'
                  : 'Playing on ${session.deviceName} · ${session.nowPlayingArtist ?? 'Unknown artist'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const PlaybackDeviceButton(),
          ),
        );
      },
    );
  }

  Future<void> _control(
    BuildContext context,
    WidgetRef ref,
    RemoteSession session,
  ) async {
    try {
      await ref
          .read(playbackDeviceSwitcherProvider)
          .playOnRemoteDevice(session);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }
}
