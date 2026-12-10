import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:window_manager/window_manager.dart';

class MiniPlayerWindow {
  static const size = Size(340, 112);

  static bool get isSupported =>
      !kIsWeb &&
      switch (defaultTargetPlatform) {
        TargetPlatform.macOS ||
        TargetPlatform.windows ||
        TargetPlatform.linux => true,
        _ => false,
      };

  Rect? _restoreBounds;
  Size? _restoreMinimumSize;

  void enter() {
    final window = WindowManager.instance.getCurrent();
    if (window == null) return;
    final bounds = window.bounds.toRect();
    _restoreBounds = bounds;
    _restoreMinimumSize = window.minimumSize.toSize();
    window
      ..titleBarStyle = TitleBarStyle.hidden
      ..isWindowControlButtonsVisible = false
      ..minimumSize = size.toNative()
      ..bounds = _miniBoundsAnchoredToBottomRight(bounds).toNative()
      ..isAlwaysOnTop = true;
  }

  void exit() {
    final window = WindowManager.instance.getCurrent();
    if (window == null) return;
    window
      ..isAlwaysOnTop = false
      ..titleBarStyle = TitleBarStyle.normal
      ..isWindowControlButtonsVisible = true;
    final minimum = _restoreMinimumSize;
    if (minimum != null) window.minimumSize = minimum.toNative();
    final bounds = _restoreBounds;
    if (bounds != null) window.bounds = bounds.toNative();
  }

  Rect _miniBoundsAnchoredToBottomRight(Rect full) => Rect.fromLTWH(
    full.right - size.width,
    full.bottom - size.height,
    size.width,
    size.height,
  );
}
