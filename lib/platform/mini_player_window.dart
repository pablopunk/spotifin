import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:window_manager/window_manager.dart';

class MiniPlayerWindow {
  static const size = Size(340, 112);
  static const _fullBoundsKey = 'mini_player.full_bounds';
  static const _smallestFullSize = Size(480, 360);
  static const _defaultFullSize = Size(1200, 800);

  static bool get isSupported =>
      !kIsWeb &&
      switch (defaultTargetPlatform) {
        TargetPlatform.macOS ||
        TargetPlatform.windows ||
        TargetPlatform.linux => true,
        _ => false,
      };

  static Future<void> restoreFullWindowAfterQuitInMiniMode() async {
    if (!isSupported) return;
    final window = WindowManager.instance.getCurrent();
    if (window == null) return;
    final saved = await _takeSavedFullBounds();
    if (saved != null) {
      window.bounds = saved.toNative();
    } else if (_isMiniSized(window.bounds.toRect().size)) {
      window
        ..setSize(_defaultFullSize.toNative(), false)
        ..center();
    }
  }

  Size? _restoreMinimumSize;

  Future<void> enter() async {
    final window = WindowManager.instance.getCurrent();
    if (window == null) return;
    final bounds = window.bounds.toRect();
    await _saveFullBounds(bounds);
    _restoreMinimumSize = window.minimumSize.toSize();
    window
      ..titleBarStyle = TitleBarStyle.hidden
      ..isWindowControlButtonsVisible = false
      ..minimumSize = size.toNative()
      ..bounds = _miniBoundsAnchoredToBottomRight(bounds).toNative()
      ..isAlwaysOnTop = true;
  }

  Future<void> exit() async {
    final window = WindowManager.instance.getCurrent();
    if (window == null) return;
    window
      ..isAlwaysOnTop = false
      ..titleBarStyle = TitleBarStyle.normal
      ..isWindowControlButtonsVisible = true;
    final minimum = _restoreMinimumSize;
    if (minimum != null) window.minimumSize = minimum.toNative();
    final bounds = await _takeSavedFullBounds();
    if (bounds != null) window.bounds = bounds.toNative();
  }

  static bool _isMiniSized(Size current) =>
      current.width < _smallestFullSize.width ||
      current.height < _smallestFullSize.height;

  static Future<void> _saveFullBounds(Rect bounds) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_fullBoundsKey, [
      for (final value in [
        bounds.left,
        bounds.top,
        bounds.width,
        bounds.height,
      ])
        '$value',
    ]);
  }

  static Future<Rect?> _takeSavedFullBounds() async {
    final preferences = await SharedPreferences.getInstance();
    final values = preferences
        .getStringList(_fullBoundsKey)
        ?.map(double.tryParse)
        .toList();
    await preferences.remove(_fullBoundsKey);
    if (values == null || values.length != 4 || values.contains(null)) {
      return null;
    }
    return Rect.fromLTWH(values[0]!, values[1]!, values[2]!, values[3]!);
  }

  Rect _miniBoundsAnchoredToBottomRight(Rect full) => Rect.fromLTWH(
    full.right - size.width,
    full.bottom - size.height,
    size.width,
    size.height,
  );
}
