import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/mini_player_window.dart';

class MiniPlayerController extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() {
    if (MiniPlayerWindow.isSupported) state = !state;
  }

  void close() => state = false;
}
