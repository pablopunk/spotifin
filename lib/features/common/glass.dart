import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../app/theme.dart';

abstract final class SpotifinGlass {
  static const tint = .8;
  static const _shaderTintScale = .4;
  static const _fallbackTint = .5;
  static const fallbackBackdropBlur = 30.0;
  static const _overContentShaderTint = .6;
  static const _overContentFallbackTint = .75;
  static const _overContentBlur = 20.0;

  static final theme = GlassThemeData.simple(
    blur: 8,
    thickness: 28,
    quality: GlassQuality.premium,
    brightness: Brightness.dark,
  );

  static LiquidGlassSettings get settings => _settingsFor(effectiveTint);

  static LiquidGlassSettings get bottomBarSettings =>
      _reflectiveEdges(_settingsFor(effectiveTint));

  static LiquidGlassSettings get overContentSettings => _settingsFor(
    usesFallbackRenderer ? _overContentFallbackTint : _overContentShaderTint,
  ).copyWith(blur: _overContentBlur);

  static LiquidGlassSettings _reflectiveEdges(LiquidGlassSettings base) =>
      base.copyWith(
        lightIntensity: .35,
        fresnelStrength: .35,
        refractiveIndex: 1.2,
        lensModel: GlassLensModel.paraxial,
        saturation: 1.4,
        rimLight: 1.15,
        rimShade: 1,
        rimShadeEnds: 0,
        edgeAbsorption: .035,
      );

  static LiquidGlassSettings _settingsFor(double alpha) {
    final fallbackRenderer = usesFallbackRenderer;
    return LiquidGlassSettings(
      blur: 8,
      thickness: 28,
      chromaticAberration: 0,
      lightIntensity: .08,
      fresnelStrength: .08,
      refractiveIndex: 1.05,
      glowIntensity: 0,
      shadowElevation: 0,
      glassColor: SpotifinColors.surface.withValues(
        alpha: fallbackRenderer ? alpha : 0,
      ),
      backerColor: fallbackRenderer
          ? null
          : SpotifinColors.surface.withValues(alpha: alpha),
    );
  }

  static double get effectiveTint {
    if (usesFallbackRenderer) return _fallbackTint;
    return tint * _shaderTintScale;
  }

  static bool get usesFallbackRenderer =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;
}

enum GlassStyle { panel, bottomBar, overContent }

class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.radius = SpotifinRadii.glass,
    this.style = GlassStyle.panel,
    super.key,
  });

  const GlassSurface.circle({required this.child, super.key})
    : radius = double.infinity,
      style = GlassStyle.panel;

  const GlassSurface.bottomBar({required this.child, super.key})
    : radius = SpotifinRadii.glass,
      style = GlassStyle.bottomBar;

  const GlassSurface.overContent({
    required this.child,
    this.radius = SpotifinRadii.pill,
    super.key,
  }) : style = GlassStyle.overContent;

  final Widget child;
  final double radius;
  final GlassStyle style;

  bool get _circle => radius == double.infinity;

  @override
  Widget build(BuildContext context) {
    final chrome = SpotifinChromeTheme.of(context);
    final cornerRadius = _circle ? radius : chrome.radius ?? radius;
    final settings = switch (style) {
      GlassStyle.panel => SpotifinGlass.settings,
      GlassStyle.bottomBar => SpotifinGlass.bottomBarSettings,
      GlassStyle.overContent => SpotifinGlass.overContentSettings,
    };
    final tint = chrome.glassTint;
    final glass = GlassContainer(
      useOwnLayer: true,
      quality: GlassQuality.premium,
      settings: tint == null || tint == SpotifinColors.surface
          ? settings
          : settings.copyWith(
              glassColor: tint.withValues(alpha: settings.glassColor.a),
              backerColor: settings.backerColor == null
                  ? null
                  : tint.withValues(alpha: settings.backerColor!.a),
            ),
      shape: _circle
          ? const LiquidOval()
          : LiquidRoundedSuperellipse(borderRadius: cornerRadius),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
    if (!SpotifinGlass.usesFallbackRenderer) return glass;
    return _blurBehindFallbackGlass(glass, cornerRadius);
  }

  Widget _blurBehindFallbackGlass(Widget glass, double cornerRadius) =>
      ClipPath(
        clipper: ShapeBorderClipper(
          shape: _circle
              ? const CircleBorder()
              : RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(cornerRadius),
                ),
        ),
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: SpotifinGlass.fallbackBackdropBlur,
            sigmaY: SpotifinGlass.fallbackBackdropBlur,
          ),
          child: glass,
        ),
      );
}
