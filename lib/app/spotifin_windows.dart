// ignore_for_file: implementation_imports, invalid_use_of_internal_member

import 'dart:ui' show AppExitType;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/src/widgets/_window.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/windowing.dart';

import '../features/player/mini_player_window_host.dart';
import '../platform/main_window_frame.dart';
import 'providers.dart';

class SpotifinWindows extends ConsumerStatefulWidget {
  const SpotifinWindows({
    required this.mainWindow,
    required this.frame,
    super.key,
  });

  final Widget mainWindow;
  final MainWindowFrame frame;

  @override
  ConsumerState<SpotifinWindows> createState() => _SpotifinWindowsState();
}

class _SpotifinWindowsState extends ConsumerState<SpotifinWindows> {
  late final _main = RegularWindowController(
    size: widget.frame.saved?.size ?? MainWindowFrame.defaultSize,
    title: 'Spotifin',
    delegate: _QuitWhenMainWindowCloses(),
  );

  @override
  void initState() {
    super.initState();
    final window = _main.nativeWindow;
    if (window != null) widget.frame.applyAndTrack(window);
  }

  @override
  Widget build(BuildContext context) {
    final mini = ref.watch(miniPlayerProvider);
    return ViewCollection(
      views: [
        RegularWindow(controller: _main, child: widget.mainWindow),
        if (mini) const MiniPlayerWindowHost(),
      ],
    );
  }
}

class _QuitWhenMainWindowCloses with RegularWindowControllerDelegate {
  @override
  void onWindowDestroyed() {
    super.onWindowDestroyed();
    ServicesBinding.instance.exitApplication(AppExitType.required);
  }
}
