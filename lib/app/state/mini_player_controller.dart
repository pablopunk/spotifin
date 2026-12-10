import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/mini_player_window.dart';
import 'player_panel_controller.dart';

class MiniPlayerController extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() {
    if (MiniPlayerWindow.isSupported) state = !state;
  }

  void close() => state = false;
}

class MiniPlayerPanelController extends Notifier<PlayerPanel?> {
  @override
  PlayerPanel? build() => null;

  void toggle(PlayerPanel panel) => state = state == panel ? null : panel;
}
