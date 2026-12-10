import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/mini_player_window.dart';

class MiniPlayerController extends Notifier<bool> {
  final _window = MiniPlayerWindow();

  @override
  bool build() => false;

  Future<void> toggle() async {
    if (!MiniPlayerWindow.isSupported) return;
    final entering = !state;
    entering ? await _window.enter() : await _window.exit();
    state = entering;
  }
}
