// ignore_for_file: implementation_imports, invalid_use_of_internal_member

import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/src/widgets/_window.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';
import 'package:window_manager/windowing.dart';

import '../../app/providers.dart';
import '../../app/state/mini_player_controller.dart';
import '../../app/theme.dart';
import '../../platform/mini_player_window.dart';
import 'mini_player.dart';

class SpotifinWindows extends ConsumerWidget {
  const SpotifinWindows({required this.mainWindow, super.key});

  final Widget mainWindow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mini = ref.watch(miniPlayerProvider);
    return ViewCollection(
      views: [
        View(
          view: PlatformDispatcher.instance.implicitView!,
          child: mainWindow,
        ),
        if (mini) const _MiniPlayerWindowHost(),
      ],
    );
  }
}

class _MiniPlayerWindowHost extends ConsumerStatefulWidget {
  const _MiniPlayerWindowHost();

  @override
  ConsumerState<_MiniPlayerWindowHost> createState() =>
      _MiniPlayerWindowHostState();
}

class _MiniPlayerWindowHostState extends ConsumerState<_MiniPlayerWindowHost> {
  late final RegularWindowController _controller = RegularWindowController(
    size: MiniPlayerWindow.size,
    title: 'Spotifin Mini Player',
    delegate: _CloseMiniPlayerOnDestroy(ref.read(miniPlayerProvider.notifier)),
  );

  @override
  void initState() {
    super.initState();
    _styleAsFloatingWidget(_controller.nativeWindow);
  }

  @override
  void dispose() {
    _controller.destroy();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RegularWindow(
    controller: _controller,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const Material(
        type: MaterialType.transparency,
        child: MiniPlayer(),
      ),
    ),
  );

  void _styleAsFloatingWidget(Window? window) {
    window
      ?..titleBarStyle = TitleBarStyle.hidden
      ..isWindowControlButtonsVisible = false
      ..isResizable = false
      ..isMinimizable = false
      ..isMaximizable = false
      ..isFullScreenable = false
      ..isAlwaysOnTop = true;
  }
}

class _CloseMiniPlayerOnDestroy with RegularWindowControllerDelegate {
  _CloseMiniPlayerOnDestroy(this._miniPlayer);

  final MiniPlayerController _miniPlayer;

  @override
  void onWindowDestroyed() {
    super.onWindowDestroyed();
    _miniPlayer.close();
  }
}
