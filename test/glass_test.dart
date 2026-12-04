import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:spotifin/app/theme.dart';
import 'package:spotifin/features/common/glass.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('shader renderers tint glass lighter than fallback renderers', () {
    for (final platform in [
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.android,
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      expect(SpotifinGlass.effectiveTint, closeTo(.32, .001));
      expect(SpotifinGlass.settings.glassColor.a, 0);
      expect(SpotifinGlass.settings.backerColor?.a, closeTo(.32, .001));
    }
  });

  test('fallback renderers use shader tint so grouped glass is opaque', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;

    final settings = SpotifinGlass.settings;

    expect(settings.glassColor.a, closeTo(.5, .001));
    expect(settings.backerColor, isNull);
  });

  test('glass theme defaults to the subtle premium renderer', () {
    expect(SpotifinGlass.theme.dark.quality, GlassQuality.premium);
    expect(SpotifinGlass.theme.light.quality, GlassQuality.premium);
  });

  test('only bottom bars catch light on their edges', () {
    final panel = SpotifinGlass.settings;
    final bottomBar = SpotifinGlass.bottomBarSettings;

    expect(panel.rimLight, 0);
    expect(panel.lightIntensity, lessThan(.1));
    expect(panel.fresnelStrength, lessThan(.1));
    expect(bottomBar.rimLight, greaterThan(1));
    expect(bottomBar.lightIntensity, greaterThan(.2));
    expect(bottomBar.refractiveIndex, 1.2);
    for (final settings in [panel, bottomBar]) {
      expect(settings.chromaticAberration, 0);
      expect(settings.glowIntensity, 0);
      expect(settings.shadowElevation, 0);
    }
  });

  test('glass over scrolling content is darker and blurrier', () {
    final panel = SpotifinGlass.settings;
    final overContent = SpotifinGlass.overContentSettings;

    expect(overContent.blur, greaterThan(panel.blur));
    expect(overContent.backerColor!.a, greaterThan(panel.backerColor!.a));
  });

  test('every platform gets Apple behavior', () {
    expect(applePlatformFor(TargetPlatform.android), TargetPlatform.iOS);
    expect(applePlatformFor(TargetPlatform.iOS), TargetPlatform.iOS);
    expect(applePlatformFor(TargetPlatform.windows), TargetPlatform.macOS);
    expect(applePlatformFor(TargetPlatform.linux), TargetPlatform.macOS);
    expect(applePlatformFor(TargetPlatform.macOS), TargetPlatform.macOS);
  });

  testWidgets('glass surface renders its child on every platform', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await tester.pumpWidget(
      const MaterialApp(home: GlassSurface(child: Text('Now playing'))),
    );
    expect(find.text('Now playing'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });
}
