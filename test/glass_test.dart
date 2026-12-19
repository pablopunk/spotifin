import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:spotifin/app/theme.dart';
import 'package:spotifin/features/common/glass.dart';
import 'package:spotifin/platform/omarchy_appearance.dart';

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

  test('reads Omarchy palette entries with comments and different quoting', () {
    expect(
      parseOmarchyPalette("""
        accent = '#7aa2f7' # Tokyo Night
        background = #1A1B26
        foreground = "#a9b1d6"
      """),
      (accent: const Color(0xFF7AA2F7), background: const Color(0xFF1A1B26)),
    );
    expect(parseOmarchyPalette('accent = "#xyzxyz"\nbackground = "#101010"'), (
      accent: null,
      background: const Color(0xFF101010),
    ));
  });

  testWidgets('Omarchy square corners and tint apply to liquid glass', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    const accent = Color(0xFF7AA2F7);
    final theme = buildTheme(
      omarchy: (accent: accent, background: const Color(0xFF596A91), radius: 0),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Column(
          children: [
            GlassSurface(child: Text('Panel')),
            GlassSurface.circle(child: Text('Circle')),
          ],
        ),
      ),
    );
    final glass = tester.widgetList<GlassContainer>(
      find.byType(GlassContainer),
    );
    expect((glass.first.shape as LiquidRoundedSuperellipse).borderRadius, 0);
    expect(glass.first.settings!.glassColor.a, closeTo(.5, .001));
    expect(
      glass.first.settings!.glassColor.withValues(alpha: 1),
      theme.colorScheme.surface,
    );
    expect(glass.last.shape, isA<LiquidOval>());
    expect(theme.colorScheme.primary, accent);
    debugDefaultTargetPlatformOverride = null;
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
