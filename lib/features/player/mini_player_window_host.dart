// ignore_for_file: implementation_imports, invalid_use_of_internal_member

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

class MiniPlayerWindowHost extends ConsumerStatefulWidget {
  const MiniPlayerWindowHost({super.key});

  @override
  ConsumerState<MiniPlayerWindowHost> createState() =>
      MiniPlayerWindowHostState();
}

class MiniPlayerWindowHostState extends ConsumerState<MiniPlayerWindowHost> {
  late final RegularWindowController _controller = RegularWindowController(
    size: _initialSize,
    title: 'Spotifin Mini Player',
    delegate: _CloseMiniPlayerOnDestroy(ref.read(miniPlayerProvider.notifier)),
  );

  Size get _initialSize => MiniPlayerWindow.sizeWithPanel(
    open: ref.read(miniPlayerPanelProvider) != null,
  );

  @override
  void initState() {
    super.initState();
    _styleAsFloatingWidget(_controller.nativeWindow);
    _controller.setSize(_initialSize);
  }

  @override
  void dispose() {
    _controller.destroy();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      miniPlayerPanelProvider,
      (_, panel) => _resizeKeepingBottomEdge(
        MiniPlayerWindow.sizeWithPanel(open: panel != null),
      ),
    );
    return _window();
  }

  void _resizeKeepingBottomEdge(Size content) {
    final window = _controller.nativeWindow;
    if (window == null) return;
    final frame = window.bounds.toRect();
    final heightDelta = content.height - _controller.contentSize.height;
    window.bounds = Rect.fromLTWH(
      frame.left,
      frame.top - heightDelta,
      frame.width,
      frame.height + heightDelta,
    ).toNative();
  }

  Widget _window() => RegularWindow(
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
