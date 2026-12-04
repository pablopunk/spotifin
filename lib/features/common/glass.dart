import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../app/theme.dart';

abstract final class SpotifinGlass {
  static const tint = .8;
  static const _shaderTintScale = .4;
  static const _fallbackMinimumTint = .35;

  static final theme = GlassThemeData.simple(
    blur: 8,
    thickness: 28,
    quality: GlassQuality.premium,
    brightness: Brightness.dark,
  );

  static LiquidGlassSettings get settings => _settingsFor(effectiveTint);

  static LiquidGlassSettings _settingsFor(double alpha) {
    final fallbackRenderer = _usesFallbackRenderer;
    return LiquidGlassSettings(
      blur: 8,
      thickness: 28,
      chromaticAberration: 0,
      lightIntensity: .08,
      fresnelStrength: .08,
      refractiveIndex: 1.05,
      glowIntensity: 0,
      shadowElevation: 0,
      glassColor: SpotifinColors.voidBlack.withValues(
        alpha: fallbackRenderer ? alpha : 0,
      ),
      backerColor: fallbackRenderer
          ? null
          : SpotifinColors.voidBlack.withValues(alpha: alpha),
    );
  }

  static double get effectiveTint {
    if (_usesFallbackRenderer) return tint.clamp(_fallbackMinimumTint, 1);
    return tint * _shaderTintScale;
  }

  static bool get _usesFallbackRenderer =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;
}

class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.radius = SpotifinRadii.glass,
    super.key,
  });

  const GlassSurface.circle({required this.child, super.key})
    : radius = double.infinity;

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => GlassContainer(
    useOwnLayer: true,
    quality: GlassQuality.premium,
    settings: SpotifinGlass.settings,
    shape: radius == double.infinity
        ? const LiquidOval()
        : LiquidRoundedSuperellipse(borderRadius: radius),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}
