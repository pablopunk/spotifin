// ignore_for_file: implementation_imports, invalid_use_of_internal_member

import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:flutter/src/foundation/_features.dart' as features;

abstract final class MiniPlayerWindow {
  static const size = Size(340, 112);
  static const panelHeight = 320.0;
  static Size sizeWithPanel({required bool open}) =>
      open ? Size(size.width, size.height + panelHeight) : size;

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  static void enableMultiWindow() {
    if (isSupported) features.isWindowingEnabled = true;
  }
}
