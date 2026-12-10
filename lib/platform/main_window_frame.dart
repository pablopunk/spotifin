import 'dart:ui' show Rect, Size;

import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

class MainWindowFrame {
  MainWindowFrame._(this._preferences);

  static const defaultSize = Size(1200, 800);
  static const minimumSize = Size(480, 360);
  static const _key = 'main_window.frame';

  final SharedPreferences _preferences;

  static Future<MainWindowFrame> load() async =>
      MainWindowFrame._(await SharedPreferences.getInstance());

  Rect? get saved {
    final values = _preferences
        .getStringList(_key)
        ?.map(double.tryParse)
        .toList();
    if (values == null || values.length != 4 || values.contains(null)) {
      return null;
    }
    final rect = Rect.fromLTWH(values[0]!, values[1]!, values[2]!, values[3]!);
    final tooSmall =
        rect.width < minimumSize.width || rect.height < minimumSize.height;
    return tooSmall ? null : rect;
  }

  void applyAndTrack(Window window) {
    window.minimumSize = minimumSize.toNative();
    final rect = saved;
    if (rect != null) {
      window.bounds = rect.toNative();
    } else {
      window.center();
    }
    window.addListener((event) {
      if (event is WindowMovedEvent || event is WindowResizedEvent) {
        _save(window.bounds.toRect());
      }
    });
  }

  void _save(Rect rect) => _preferences.setStringList(_key, [
    for (final value in [rect.left, rect.top, rect.width, rect.height])
      '$value',
  ]);
}
