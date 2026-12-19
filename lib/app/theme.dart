import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../platform/omarchy_appearance.dart';

abstract final class SpotifinColors {
  static const voidBlack = Color(0xFF000000);
  static const background = Color(0xFF000000);
  static const surface = Color(0xFF1C1C1E);
  static const interactive = Color(0xFF2C2C2E);
  static const raised = Color(0xFF2C2C2E);
  static const hover = Color(0xFF3A3A3C);
  static const border = Color(0xFF38383A);
  static const borderStrong = Color(0xFF636366);
  static const accent = Color(0xFF39F4D1);
  static const brandBlue = Color(0xFF33BFFF);
  static const brandViolet = Color(0xFF9B68FF);
  static const text = Color(0xFFFFFFFF);
  static const textMuted = Color(0xFF98989F);
  static const negative = Color(0xFFFF453A);
  static const warning = Color(0xFFFF9F0A);
  static const announcement = Color(0xFF0A84FF);
  static const glassFill = Color(0x14FFFFFF);
  static const controlFill = Color(0x1FFFFFFF);
}

abstract final class SpotifinGradients {
  static const brand = LinearGradient(
    colors: [
      SpotifinColors.accent,
      SpotifinColors.brandBlue,
      SpotifinColors.brandViolet,
    ],
  );
}

abstract final class SpotifinRadii {
  static const small = 6.0;
  static const card = 10.0;
  static const panel = 16.0;
  static const glass = 26.0;
  static const pill = 999.0;
}

abstract final class SpotifinShadows {
  static const dialog = BoxShadow(
    color: Color(0x80000000),
    offset: Offset(0, 8),
    blurRadius: 24,
  );
}

TargetPlatform applePlatformFor(TargetPlatform platform) => switch (platform) {
  TargetPlatform.iOS || TargetPlatform.android => TargetPlatform.iOS,
  _ => TargetPlatform.macOS,
};

bool get _rendersSystemFont =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS);

class SpotifinChromeTheme extends ThemeExtension<SpotifinChromeTheme> {
  const SpotifinChromeTheme({this.radius, this.accent, this.glassTint});

  final double? radius;
  final Color? accent;
  final Color? glassTint;

  static SpotifinChromeTheme of(BuildContext context) =>
      Theme.of(context).extension<SpotifinChromeTheme>() ??
      const SpotifinChromeTheme();

  static double radiusOf(BuildContext context, double fallback) =>
      of(context).radius ?? fallback;

  static Color accentOf(BuildContext context) =>
      of(context).accent ?? SpotifinColors.accent;

  @override
  SpotifinChromeTheme copyWith({
    double? radius,
    Color? accent,
    Color? glassTint,
  }) => SpotifinChromeTheme(
    radius: radius ?? this.radius,
    accent: accent ?? this.accent,
    glassTint: glassTint ?? this.glassTint,
  );

  @override
  SpotifinChromeTheme lerp(SpotifinChromeTheme? other, double t) =>
      t < .5 ? this : other ?? const SpotifinChromeTheme();
}

ThemeData buildTheme({OmarchyAppearance? omarchy}) {
  final accent = omarchy?.accent ?? SpotifinColors.accent;
  final onAccent = accent.computeLuminance() > .179
      ? Colors.black
      : Colors.white;
  final desktopBackground = omarchy?.background;
  final glassTint = desktopBackground == null
      ? SpotifinColors.surface
      : Color.lerp(SpotifinColors.surface, desktopBackground, .35)!;
  final radius = omarchy?.radius;
  double rounding(double fallback) => radius ?? fallback;
  final scheme = ColorScheme.dark(
    primary: accent,
    onPrimary: onAccent,
    primaryContainer: SpotifinColors.interactive,
    onPrimaryContainer: SpotifinColors.text,
    secondary: SpotifinColors.text,
    onSecondary: Colors.black,
    surface: glassTint,
    onSurface: SpotifinColors.text,
    error: SpotifinColors.negative,
    onError: Colors.black,
    outline: SpotifinColors.border,
    outlineVariant: SpotifinColors.border,
  );
  const textTheme = TextTheme(
    headlineLarge: TextStyle(fontSize: 34, fontWeight: FontWeight.w700),
    headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
    headlineSmall: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
    titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
    titleMedium: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
    titleSmall: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    bodyLarge: TextStyle(fontSize: 17, fontWeight: FontWeight.w400),
    bodyMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w400),
    bodySmall: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w400,
      color: SpotifinColors.textMuted,
    ),
    labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    labelMedium: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
  );
  final OutlinedBorder controlShape = radius == null
      ? const StadiumBorder()
      : RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
  final panelShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(rounding(SpotifinRadii.panel)),
  );
  final pillInput = OutlineInputBorder(
    borderRadius: BorderRadius.circular(rounding(SpotifinRadii.pill)),
    borderSide: BorderSide.none,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    platform: applePlatformFor(defaultTargetPlatform),
    colorScheme: scheme,
    extensions: [
      SpotifinChromeTheme(
        radius: radius,
        accent: omarchy?.accent,
        glassTint: glassTint,
      ),
    ],
    scaffoldBackgroundColor: SpotifinColors.background,
    canvasColor: SpotifinColors.background,
    fontFamily: _rendersSystemFont ? null : 'Manrope',
    fontFamilyFallback: const [
      'Helvetica Neue',
      'Helvetica',
      'Arial',
      'sans-serif',
    ],
    textTheme: textTheme,
    visualDensity: VisualDensity.standard,
    splashFactory: NoSplash.splashFactory,
    highlightColor: SpotifinColors.hover.withValues(alpha: .6),
    hoverColor: SpotifinColors.glassFill,
    focusColor: accent.withValues(alpha: .4),
    appBarTheme: const AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      backgroundColor: Colors.transparent,
      foregroundColor: SpotifinColors.text,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        color: SpotifinColors.text,
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      color: SpotifinColors.glassFill,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(
          Radius.circular(rounding(SpotifinRadii.panel)),
        ),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: SpotifinColors.textMuted,
      textColor: SpotifinColors.text,
      titleTextStyle: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w500,
      ),
      subtitleTextStyle: const TextStyle(
        fontSize: 13,
        color: SpotifinColors.textMuted,
      ),
      minTileHeight: 56,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(
          Radius.circular(rounding(SpotifinRadii.card)),
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: onAccent,
        disabledBackgroundColor: SpotifinColors.interactive,
        disabledForegroundColor: SpotifinColors.textMuted,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        textStyle: textTheme.labelLarge,
        shape: controlShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: SpotifinColors.text,
        backgroundColor: SpotifinColors.controlFill,
        minimumSize: const Size(48, 44),
        side: BorderSide.none,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        textStyle: textTheme.labelLarge,
        shape: controlShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accent,
        minimumSize: const Size(44, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        textStyle: textTheme.labelLarge,
        shape: controlShape,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: SpotifinColors.text,
        hoverColor: SpotifinColors.glassFill,
        highlightColor: SpotifinColors.interactive,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: SpotifinColors.controlFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      labelStyle: const TextStyle(color: SpotifinColors.textMuted),
      hintStyle: const TextStyle(color: SpotifinColors.textMuted),
      prefixIconColor: SpotifinColors.textMuted,
      suffixIconColor: SpotifinColors.textMuted,
      border: pillInput,
      enabledBorder: pillInput,
      focusedBorder: pillInput.copyWith(
        borderSide: BorderSide(color: accent, width: 2),
      ),
      errorBorder: pillInput.copyWith(
        borderSide: const BorderSide(color: SpotifinColors.negative),
      ),
    ),
    searchBarTheme: SearchBarThemeData(
      backgroundColor: const WidgetStatePropertyAll(SpotifinColors.controlFill),
      hintStyle: const WidgetStatePropertyAll(
        TextStyle(color: SpotifinColors.textMuted),
      ),
      elevation: const WidgetStatePropertyAll(0),
      shape: WidgetStatePropertyAll(controlShape),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 16),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      dividerColor: Colors.transparent,
      indicator: BoxDecoration(
        color: SpotifinColors.controlFill,
        borderRadius: BorderRadius.circular(rounding(SpotifinRadii.pill)),
      ),
      indicatorSize: TabBarIndicatorSize.tab,
      labelPadding: const EdgeInsets.symmetric(horizontal: 16),
      labelColor: SpotifinColors.text,
      unselectedLabelColor: SpotifinColors.textMuted,
      labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      unselectedLabelStyle: const TextStyle(fontSize: 15),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: SpotifinColors.text,
      inactiveTrackColor: SpotifinColors.hover,
      thumbColor: SpotifinColors.text,
      overlayColor: Colors.transparent,
      trackHeight: 4,
    ),
    dividerTheme: const DividerThemeData(
      color: SpotifinColors.border,
      thickness: .5,
      space: 1,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: accent,
      linearTrackColor: SpotifinColors.hover,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(SpotifinColors.text),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? accent
            : SpotifinColors.hover,
      ),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? accent
            : SpotifinColors.textMuted,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: SpotifinColors.raised,
      surfaceTintColor: Colors.transparent,
      elevation: 24,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(rounding(SpotifinRadii.glass)),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: SpotifinColors.raised,
      surfaceTintColor: Colors.transparent,
      elevation: 16,
      menuPadding: const EdgeInsets.symmetric(vertical: 6),
      shape: panelShape,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: SpotifinColors.raised,
      contentTextStyle: TextStyle(color: SpotifinColors.text, fontSize: 15),
      behavior: SnackBarBehavior.floating,
      shape: StadiumBorder(),
    ),
  );
}
