import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/mini_player_window.dart';

class MiniPlayerController extends Notifier<bool> {
  final _window = MiniPlayerWindow();

  @override
  bool build() => false;

  void toggle() {
    if (!MiniPlayerWindow.isSupported) return;
    state ? _window.exit() : _window.enter();
    state = !state;
  }
}
