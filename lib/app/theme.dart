import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Contextual ambient illumination profiles matching the ExaHub reference design.
enum AmbientVariant {
  /// Default calm luminous blue/ice backdrop.
  catalog,

  /// Academic years, appearance, and admin hub (subtle forest-green bottom glow).
  years,

  /// Errors, retry screens, and delete confirmation overlays (subtle burgundy glow).
  error,

  /// Administrative forms and settings (deep navy/blue ambient glow).
  admin,
}

/// Core ExaHub brand palette and theme-aware surface tokens.
abstract final class ExaColors {
  // Brand identity
  static const navy = Color(0xFF011047);
  static const navyLight = Color(0xFF154185);
  static const navyDeep = Color(0xFF010B33);
  static const slate = Color(0xFF294074);
  static const slateLight = Color(0xFF4A669C);
  static const burgundy = Color(0xFF360302);
  static const burgundyMid = Color(0xFF5E1110);
  static const burgundyLight = Color(0xFF8C2D2B);
  static const forest = Color(0xFF38602F);
  static const forestLight = Color(0xFF528148);
  static const forestDark = Color(0xFF264221);
  static const blue = Color(0xFF216EA1);
  static const blueBright = Color(0xFF2E6FAA);
  static const blueSoft = Color(0xFF8ABFFF);

  // Light ambient canvas
  static const lightCanvas = Color(0xFFFFFFFF);
  static const lightIce = Color(0xFFF5F8FC);
  static const lightMist = Color(0xFFE7F0F8);
  static const lightSky = Color(0xFFD2E5F3);
  static const lightHorizon = Color(0xFFBCD7EB);

  // Dark ambient canvas
  static const darkAbyss = Color(0xFF050C17);
  static const darkCanvas = Color(0xFF071223);
  static const darkNavy = Color(0xFF0B1729);

  // Ink tokens
  static const lightTextPrimary = Color(0xFF0F1B30);
  static const lightTextSecondary = Color(0xFF51637C);
  static const lightSectionLabel = Color(0xFF364861);
  static const lightDestructiveText = Color(0xFF8B2E2C);

  static const darkTextPrimary = Color(0xFFF2F6FC);
  static const darkTextSecondary = Color(0xFF9EB0C7);
  static const darkSectionLabel = Color(0xFFC0CFE2);
  static const darkDestructiveText = Color(0xFFDF8B89);

  // Hairline dividers
  static const lightDivider = Color(0x1F0F274A);
  static const darkDivider = Color(0x1FCFE6FF);
}

/// Consistent spacing constants across all screens.
abstract final class ExaSpacing {
  static const double screenHorizontal = 20;
  static const double sectionGap = 18;
  static const double cardGap = 11;
  static const double elementGap = 12;
  static const double compactGap = 8;
  static const double appBarHeight = 58;
  static const double bottomActionPadding = 20;
}

/// Consistent corner radii matching the reference geometry.
abstract final class ExaRadii {
  static const double card = 16;
  static const double tile = 12;
  static const double field = 14;
  static const double menu = 16;
  static const double dialog = 24;
  static const double sheet = 28;
  static const double pill = 999;
}

/// Restrained physical motion durations (150–300 ms).
abstract final class ExaDurations {
  static const Duration press = Duration(milliseconds: 120);
  static const Duration segment = Duration(milliseconds: 280);
  static const Duration state = Duration(milliseconds: 280);
  static const Duration route = Duration(milliseconds: 320);
  static const Duration sheet = Duration(milliseconds: 300);
  static const Duration shimmer = Duration(milliseconds: 1250);
}

abstract final class ExaMotionCurves {
  static const Curve enter = Curves.easeOutQuart;
  static const Curve exit = Curves.easeInCubic;
  static const Curve state = Curves.easeInOutCubic;
}

/// Shared keyed state transition that follows the platform motion preference.
class ExaMotionSwitcher extends StatelessWidget {
  const ExaMotionSwitcher({
    super.key,
    required this.child,
    this.duration = ExaDurations.state,
    this.offset = const Offset(0, 0.025),
  });

  final Widget child;
  final Duration duration;
  final Offset offset;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: duration,
    switchInCurve: ExaMotionCurves.enter,
    switchOutCurve: ExaMotionCurves.exit,
    transitionBuilder: (child, animation) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final motion = CurvedAnimation(
        parent: animation,
        curve: ExaMotionCurves.enter,
        reverseCurve: ExaMotionCurves.exit,
      );
      return FadeTransition(
        opacity: motion,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: offset,
            end: Offset.zero,
          ).animate(motion),
          child: child,
        ),
      );
    },
    child: child,
  );
}

/// Compact Google Sans type scale matching the references.
abstract final class ExaTypography {
  static const String fontFamily = 'Google Sans';

  static TextStyle appBarTitle(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 19,
    fontWeight: FontWeight.w400,
    height: 1.2,
    letterSpacing: -0.2,
    color: color,
  );

  static TextStyle appBarSubtitle(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    height: 1.25,
    color: color,
  );

  static TextStyle sectionLabel(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 13.5,
    fontWeight: FontWeight.w400,
    height: 1.25,
    letterSpacing: -0.05,
    color: color,
  );

  static TextStyle cardTitle(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.25,
    letterSpacing: -0.1,
    color: color,
  );

  static TextStyle cardSubtitle(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    height: 1.3,
    color: color,
  );

  static TextStyle body(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 14.5,
    fontWeight: FontWeight.w400,
    height: 1.38,
    color: color,
  );

  static TextStyle button(Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 14.5,
    fontWeight: FontWeight.w500,
    height: 1.2,
    letterSpacing: -0.05,
    color: color,
  );

  static TextStyle tileCode({double size = 16}) => TextStyle(
    fontFamily: fontFamily,
    fontSize: size,
    fontWeight: FontWeight.w500,
    height: 1.0,
    letterSpacing: 0.2,
    color: Colors.white,
  );
}

final ValueNotifier<ThemeMode> appThemeMode = ValueNotifier(ThemeMode.system);
const _themeStorage = FlutterSecureStorage();
const _themeStorageKey = 'appearance.themeMode';

Future<void> loadThemeMode() async {
  try {
    final stored = await _themeStorage.read(key: _themeStorageKey);
    appThemeMode.value = switch (stored) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  } on Object {
    // Keep default system theme if secure storage is unavailable.
  }
}

Future<void> saveThemeMode(ThemeMode value) async {
  appThemeMode.value = value;
  try {
    await _themeStorage.write(
      key: _themeStorageKey,
      value: switch (value) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      },
    );
  } on Object {
    // Keep the in-memory theme choice if secure storage is unavailable.
  }
}

/// Builds a smooth, restrained slide-scale-and-fade route transition.
PageRoute<T> buildGlassRoute<T>({
  required WidgetBuilder builder,
  RouteSettings? settings,
}) => PageRouteBuilder<T>(
  settings: settings,
  transitionDuration: ExaDurations.route,
  reverseTransitionDuration: const Duration(milliseconds: 240),
  pageBuilder: (context, animation, secondaryAnimation) => builder(context),
  transitionsBuilder: (context, animation, secondaryAnimation, child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: ExaMotionCurves.enter,
      reverseCurve: ExaMotionCurves.exit,
    );
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.975, end: 1.0).animate(curved),
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.055, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      ),
    );
  },
);

ThemeData buildAppTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final primaryInk = dark
      ? ExaColors.darkTextPrimary
      : ExaColors.lightTextPrimary;
  final secondaryInk = dark
      ? ExaColors.darkTextSecondary
      : ExaColors.lightTextSecondary;
  final surfaceColor = dark ? ExaColors.darkNavy : ExaColors.lightIce;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: dark ? ExaColors.blueSoft : ExaColors.navy,
    onPrimary: dark ? ExaColors.darkAbyss : Colors.white,
    secondary: dark ? const Color(0xFF6FB0E3) : ExaColors.blue,
    onSecondary: Colors.white,
    error: dark ? const Color(0xFFD96D6A) : ExaColors.burgundyLight,
    onError: Colors.white,
    surface: surfaceColor,
    onSurface: primaryInk,
    onSurfaceVariant: secondaryInk,
    outline: dark ? const Color(0x38CBE6FF) : const Color(0x33204068),
    outlineVariant: dark ? ExaColors.darkDivider : ExaColors.lightDivider,
  );

  final textTheme = TextTheme(
    titleLarge: ExaTypography.appBarTitle(primaryInk),
    titleMedium: TextStyle(
      fontFamily: ExaTypography.fontFamily,
      fontSize: 16.5,
      fontWeight: FontWeight.w500,
      height: 1.25,
      letterSpacing: -0.15,
      color: primaryInk,
    ),
    titleSmall: ExaTypography.sectionLabel(
      dark ? ExaColors.darkSectionLabel : ExaColors.lightSectionLabel,
    ),
    bodyLarge: ExaTypography.cardTitle(primaryInk),
    bodyMedium: ExaTypography.body(primaryInk),
    bodySmall: ExaTypography.cardSubtitle(secondaryInk),
    labelLarge: ExaTypography.button(primaryInk),
    labelMedium: ExaTypography.cardSubtitle(secondaryInk),
    labelSmall: TextStyle(
      fontFamily: ExaTypography.fontFamily,
      fontSize: 11.5,
      fontWeight: FontWeight.w400,
      color: secondaryInk,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: ExaTypography.fontFamily,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? ExaColors.darkAbyss : ExaColors.lightCanvas,
    dividerColor: dark ? ExaColors.darkDivider : ExaColors.lightDivider,
    splashFactory: InkSparkle.splashFactory,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: primaryInk,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: ExaTypography.appBarTitle(primaryInk),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: dark ? const Color(0xE610243C) : const Color(0xEBFFFFFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: dark ? const Color(0x40B8DFFF) : const Color(0xCCFFFFFF),
          width: 0.8,
        ),
      ),
      textStyle: ExaTypography.cardSubtitle(primaryInk),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: dark ? ExaColors.blueSoft : ExaColors.navy,
      selectionColor: (dark ? ExaColors.blue : ExaColors.navy).withValues(
        alpha: 0.25,
      ),
      selectionHandleColor: dark ? ExaColors.blueSoft : ExaColors.navy,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      elevation: 0,
    ),
  );
}
