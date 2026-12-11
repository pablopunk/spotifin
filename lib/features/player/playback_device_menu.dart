import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../services/cast/cast_controller.dart';
import '../../services/cast/cast_device.dart';
import '../../services/jellyfin/remote_session.dart';
import '../../services/playback/active_playback.dart';
import '../../services/playback/remote_session_service.dart';
import 'playback_device_menu_rows.dart';

/// One entry point for choosing where the main player plays: this device,
/// another Spotifin device, or a Chromecast.
class PlaybackDeviceButton extends ConsumerWidget {
  const PlaybackDeviceButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activePlaybackProvider);
    return ListenableBuilder(
      listenable: active,
      builder: (context, _) {
        final state = active.state;
        final elsewhere = state.destination != PlaybackDestination.local;
        return IconButton(
          tooltip: elsewhere && state.connectedDeviceName != null
              ? 'Playing on ${state.connectedDeviceName}'
              : 'Connect to a device',
          color: elsewhere ? SpotifinColors.accent : null,
          isSelected: elsewhere,
          onPressed: () => showPlaybackDeviceMenu(context, ref),
          icon: Icon(_iconFor(state.destination)),
        );
      },
    );
  }

  static IconData _iconFor(PlaybackDestination destination) =>
      switch (destination) {
        PlaybackDestination.cast => Icons.cast_connected_rounded,
        _ => Icons.devices_rounded,
      };
}

Future<void> showPlaybackDeviceMenu(BuildContext context, WidgetRef ref) async {
  final cast = ref.read(castControllerProvider);
  final remote = ref.read(remoteSessionProvider);
  final active = ref.read(activePlaybackProvider);
  if (cast.isSupported) unawaited(cast.initialize());
  unawaited(remote.refresh());
  final choice = await showMenu<PlaybackDeviceChoice>(
    context: context,
    useRootNavigator: true,
    constraints: const BoxConstraints(minWidth: 260, maxWidth: 320),
    position: _menuPositionFor(context),
    items: [_LiveDeviceList(cast: cast, remote: remote, active: active)],
  );
  if (choice == null || !context.mounted) return;
  final switcher = ref.read(playbackDeviceSwitcherProvider);
  try {
    await switch (choice) {
      ThisDeviceChoice() => switcher.playOnThisDevice(),
      RemoteDeviceChoice(:final session) => switcher.playOnRemoteDevice(
        session,
      ),
      CastDeviceChoice(:final device) => switcher.castTo(device),
    };
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }
}

RelativeRect _menuPositionFor(BuildContext context) {
  final button = context.findRenderObject()! as RenderBox;
  final overlay =
      Navigator.of(
            context,
            rootNavigator: true,
          ).overlay!.context.findRenderObject()!
          as RenderBox;
  return RelativeRect.fromRect(
    Rect.fromPoints(
      button.localToGlobal(Offset.zero, ancestor: overlay),
      button.localToGlobal(
        button.size.bottomRight(Offset.zero),
        ancestor: overlay,
      ),
    ),
    Offset.zero & overlay.size,
  );
}

/// Rebuilds while open so devices appear as discovery finds them.
class _LiveDeviceList extends PopupMenuEntry<PlaybackDeviceChoice> {
  const _LiveDeviceList({
    required this.cast,
    required this.remote,
    required this.active,
  });

  final CastController cast;
  final RemoteSessionService remote;
  final ActivePlayback active;

  @override
  double get height => kMinInteractiveDimension;

  @override
  bool represents(PlaybackDeviceChoice? value) => false;

  @override
  State<_LiveDeviceList> createState() => _LiveDeviceListState();
}

class _LiveDeviceListState extends State<_LiveDeviceList> {
  void _choose(PlaybackDeviceChoice choice) =>
      Navigator.of(context).pop(choice);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.cast, widget.remote, widget.active]),
    builder: (context, _) {
      final destination = widget.active.state.destination;
      final controlled = widget.remote.controlledSession;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DeviceMenuRow(
            icon: _thisDeviceIcon(),
            title: 'This device',
            selected: destination == PlaybackDestination.local,
            onTap: () => _choose(const ThisDeviceChoice()),
          ),
          const DeviceMenuSectionLabel('Spotifin devices'),
          if (widget.remote.sessions.isEmpty)
            const DeviceMenuHint('Open Spotifin on another device')
          else
            for (final session in widget.remote.sessions)
              DeviceMenuRow(
                icon: Icons.devices_rounded,
                title: session.deviceName,
                subtitle: _nowPlaying(session),
                selected: controlled?.id == session.id,
                busy: widget.remote.pendingSessionIds.contains(session.id),
                onTap: () => _choose(RemoteDeviceChoice(session)),
              ),
          if (widget.cast.isSupported) ..._castRows(destination),
        ],
      );
    },
  );

  List<Widget> _castRows(PlaybackDestination destination) {
    final cast = widget.cast;
    return [
      const DeviceMenuSectionLabel('Chromecast'),
      if (cast.devices.isEmpty)
        DeviceMenuHint(
          cast.initializing ? 'Looking for devices…' : 'No Chromecasts found',
        )
      else
        for (final device in cast.devices)
          DeviceMenuRow(
            icon: Icons.cast_rounded,
            title: device.friendlyName,
            subtitle: device.modelName,
            selected:
                destination == PlaybackDestination.cast &&
                _isConnected(cast, device),
            busy: cast.busy && _isConnected(cast, device),
            onTap: () => _choose(CastDeviceChoice(device)),
          ),
      if (cast.error != null) DeviceMenuHint(cast.error!, error: true),
    ];
  }

  static bool _isConnected(CastController cast, CastDevice device) =>
      cast.connectedDevice?.id == device.id ||
      cast.connectedDeviceName == device.friendlyName;

  static String? _nowPlaying(RemoteSession session) {
    final name = session.nowPlayingItemName;
    if (name == null) return null;
    final artist = session.nowPlayingArtist;
    return artist == null ? name : '$name · $artist';
  }

  static IconData _thisDeviceIcon() => switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.android => Icons.smartphone_rounded,
    _ => Icons.computer_rounded,
  };
}
