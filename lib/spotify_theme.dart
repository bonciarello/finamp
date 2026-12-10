import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Spotify-inspired palette and theme used by this fork of Finamp.
///
/// Values were sampled from the Spotify Android app (dark UI): near-black
/// background, elevated greys for cards and chips, the signature green as
/// accent and a light grey for secondary text.
/// Open-source typeface close to Spotify's own (bundled in assets/fonts).
const spotifyFontFamily = "Figtree";

/// Geometry of Spotify's library rows.
const double spotifyRowSidePadding = 12;
const double spotifyRowArtworkSize = 64;
const double spotifyRowHeight = spotifyRowArtworkSize + 16;

/// Top row shared by Home, Search and Your Library: same height, same profile picture position,
/// same title style.
const double spotifyTopRowHeight = 52;
const double spotifyTopRowAvatarInset = 14;
const double spotifyTopRowAvatarSize = 34;
const double spotifyTopRowTitleGap = 12;
const TextStyle spotifyTopRowTitleStyle = TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.5);

class SpotifyColors {
  SpotifyColors._();

  static const Color green = Color(0xFF1ED760);
  static const Color greenPressed = Color(0xFF1AB34F);
  static const Color background = Color(0xFF121212);
  static const Color backgroundDeep = Color(0xFF000000);
  static const Color surface = Color(0xFF181818);
  static const Color elevated = Color(0xFF1F1F1F);
  static const Color card = Color(0xFF2A2A2A);
  static const Color highlight = Color(0xFF333333);
  static const Color chip = Color(0xFF2A2A2A);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFB3B3B3);
  static const Color textSubdued = Color(0xFF6A6A6A);
  static const Color divider = Color(0xFF282828);
  static const Color settingsBar = Color(0xFF282828);
  static const Color error = Color(0xFFF15E6C);
  static const Color warning = Color(0xFFFFA42B);
}

ColorScheme spotifyColorScheme() => const ColorScheme(
  brightness: Brightness.dark,
  primary: SpotifyColors.green,
  onPrimary: Colors.black,
  // Spotify keeps menus and inputs neutral grey; green is only for accents
  primaryContainer: SpotifyColors.highlight,
  onPrimaryContainer: SpotifyColors.textPrimary,
  secondary: SpotifyColors.textPrimary,
  onSecondary: Colors.black,
  secondaryContainer: SpotifyColors.card,
  onSecondaryContainer: SpotifyColors.textPrimary,
  tertiary: SpotifyColors.green,
  onTertiary: Colors.black,
  tertiaryContainer: SpotifyColors.highlight,
  onTertiaryContainer: SpotifyColors.textPrimary,
  error: SpotifyColors.error,
  onError: Colors.black,
  errorContainer: Color(0xFF5C1A22),
  onErrorContainer: Color(0xFFFFDADC),
  surface: SpotifyColors.background,
  onSurface: SpotifyColors.textPrimary,
  onSurfaceVariant: SpotifyColors.textSecondary,
  surfaceDim: SpotifyColors.backgroundDeep,
  surfaceBright: SpotifyColors.highlight,
  surfaceContainerLowest: SpotifyColors.backgroundDeep,
  surfaceContainerLow: SpotifyColors.surface,
  surfaceContainer: SpotifyColors.elevated,
  surfaceContainerHigh: SpotifyColors.card,
  surfaceContainerHighest: SpotifyColors.highlight,
  outline: SpotifyColors.textSubdued,
  outlineVariant: SpotifyColors.divider,
  shadow: Colors.black,
  scrim: Colors.black,
  inverseSurface: SpotifyColors.textPrimary,
  onInverseSurface: SpotifyColors.background,
  inversePrimary: SpotifyColors.greenPressed,
  surfaceTint: Colors.transparent,
);

TextTheme _spotifyTextTheme(TextTheme base) {
  const white = SpotifyColors.textPrimary;
  const grey = SpotifyColors.textSecondary;
  return base.copyWith(
    displayLarge: base.displayLarge?.copyWith(fontWeight: FontWeight.w900, color: white, letterSpacing: -1.5),
    displayMedium: base.displayMedium?.copyWith(fontWeight: FontWeight.w900, color: white, letterSpacing: -1.0),
    displaySmall: base.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: white, letterSpacing: -0.5),
    headlineLarge: base.headlineLarge?.copyWith(fontWeight: FontWeight.w800, color: white, letterSpacing: -0.5),
    headlineMedium: base.headlineMedium?.copyWith(fontWeight: FontWeight.w800, color: white, letterSpacing: -0.5),
    headlineSmall: base.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: white, letterSpacing: -0.3),
    titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: white, letterSpacing: -0.2),
    titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: white),
    titleSmall: base.titleSmall?.copyWith(fontWeight: FontWeight.w600, color: white),
    bodyLarge: base.bodyLarge?.copyWith(color: white),
    bodyMedium: base.bodyMedium?.copyWith(color: white),
    bodySmall: base.bodySmall?.copyWith(color: grey),
    labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w700, color: white),
    labelMedium: base.labelMedium?.copyWith(fontWeight: FontWeight.w600, color: grey),
    labelSmall: base.labelSmall?.copyWith(color: grey),
  );
}

/// Builds the full Spotify-like [ThemeData]. Finamp keeps using the
/// [ColorScheme] for dynamic player colors; everything else follows this theme.
ThemeData buildSpotifyTheme({PageTransitionsTheme? pageTransitionsTheme, bool amoled = false}) {
  var scheme = spotifyColorScheme();
  if (amoled) {
    scheme = scheme.copyWith(surface: SpotifyColors.backgroundDeep);
  }
  // Figtree: open-source typeface close to Spotify's own.
  final base = ThemeData(
    brightness: Brightness.dark,
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: spotifyFontFamily,
  );
  const pill = StadiumBorder();

  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    canvasColor: scheme.surface,
    cardColor: SpotifyColors.elevated,
    dividerColor: SpotifyColors.divider,
    splashFactory: InkSparkle.splashFactory,
    highlightColor: Colors.white.withValues(alpha: 0.04),
    textTheme: _spotifyTextTheme(base.textTheme),
    primaryTextTheme: _spotifyTextTheme(base.primaryTextTheme),
    iconTheme: const IconThemeData(color: SpotifyColors.textPrimary),
    appBarTheme: AppBarThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      foregroundColor: SpotifyColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: const TextStyle(
        fontFamily: spotifyFontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: SpotifyColors.textPrimary,
        letterSpacing: -0.4,
      ),
      systemOverlayStyle: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarBrightness: Brightness.dark,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    ),
    cardTheme: CardThemeData(
      color: SpotifyColors.elevated,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      clipBehavior: Clip.antiAlias,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: SpotifyColors.chip,
      selectedColor: SpotifyColors.green,
      disabledColor: SpotifyColors.elevated,
      side: BorderSide.none,
      shape: pill,
      showCheckmark: false,
      labelStyle: const TextStyle(
        fontFamily: spotifyFontFamily,
        color: SpotifyColors.textPrimary,
        fontWeight: FontWeight.w500,
        fontSize: 14,
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: spotifyFontFamily,
        color: Colors.black,
        fontWeight: FontWeight.w600,
        fontSize: 14,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    ),
    // No textColor here: it would also paint subtitles white. Spotify's subtitles are grey.
    listTileTheme: const ListTileThemeData(
      iconColor: SpotifyColors.textSecondary,
      subtitleTextStyle: TextStyle(
        fontFamily: spotifyFontFamily,
        color: SpotifyColors.textSecondary,
        fontSize: 14,
        height: 1.35,
      ),
      titleTextStyle: TextStyle(
        fontFamily: spotifyFontFamily,
        color: SpotifyColors.textPrimary,
        fontSize: 16,
        fontWeight: FontWeight.w400,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: SpotifyColors.green,
        foregroundColor: Colors.black,
        shape: pill,
        textStyle: const TextStyle(fontFamily: spotifyFontFamily, fontWeight: FontWeight.w700, fontSize: 15),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: SpotifyColors.green,
        foregroundColor: Colors.black,
        elevation: 0,
        shape: pill,
        textStyle: const TextStyle(fontFamily: spotifyFontFamily, fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: SpotifyColors.textPrimary,
        side: const BorderSide(color: SpotifyColors.textSubdued),
        shape: pill,
        textStyle: const TextStyle(fontFamily: spotifyFontFamily, fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: SpotifyColors.textPrimary,
        textStyle: const TextStyle(fontFamily: spotifyFontFamily, fontWeight: FontWeight.w700),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: SpotifyColors.green,
      foregroundColor: Colors.black,
      shape: CircleBorder(),
      elevation: 2,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: SpotifyColors.textPrimary,
      inactiveTrackColor: Colors.white.withValues(alpha: 0.3),
      thumbColor: SpotifyColors.textPrimary,
      overlayColor: Colors.white.withValues(alpha: 0.1),
      trackHeight: 4,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: SpotifyColors.green,
      linearTrackColor: SpotifyColors.highlight,
    ),
    // Spotify's switch: green track with a dark thumb when on; dark track, grey outline and
    // small grey thumb when off.
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? SpotifyColors.background : SpotifyColors.textSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? SpotifyColors.green : SpotifyColors.card,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? Colors.transparent : SpotifyColors.textSecondary,
      ),
      trackOutlineWidth: WidgetStateProperty.all(2),
      thumbIcon: WidgetStateProperty.all(null),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? SpotifyColors.green : Colors.transparent,
      ),
      checkColor: WidgetStateProperty.all(Colors.black),
    ),
    radioTheme: RadioThemeData(fillColor: WidgetStateProperty.all(SpotifyColors.green)),
    tabBarTheme: const TabBarThemeData(
      dividerColor: Colors.transparent,
      labelColor: Colors.black,
      unselectedLabelColor: SpotifyColors.textPrimary,
      indicatorSize: TabBarIndicatorSize.tab,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: SpotifyColors.card,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: SpotifyColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
      // Finamp's sheets draw their own handle
      showDragHandle: false,
      dragHandleColor: SpotifyColors.textSubdued,
    ),
    dialogTheme: DialogThemeData(
      // a step darker than the grey text fields, so fields in dialogs stand out
      backgroundColor: SpotifyColors.elevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: SpotifyColors.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    drawerTheme: const DrawerThemeData(backgroundColor: SpotifyColors.background, surfaceTintColor: Colors.transparent),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      elevation: 0,
      height: 60,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: spotifyFontFamily,
          fontSize: 11,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
          color: states.contains(WidgetState.selected) ? SpotifyColors.textPrimary : SpotifyColors.textSecondary,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 26,
          color: states.contains(WidgetState.selected) ? SpotifyColors.textPrimary : SpotifyColors.textSecondary,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      // Spotify's text fields: flat grey box, small radius, no outline; bold grey placeholder
      filled: true,
      fillColor: SpotifyColors.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: const TextStyle(
        fontFamily: spotifyFontFamily,
        color: SpotifyColors.textSecondary,
        fontWeight: FontWeight.w600,
      ),
      labelStyle: const TextStyle(fontFamily: spotifyFontFamily, color: SpotifyColors.textSecondary),
      floatingLabelStyle: const TextStyle(fontFamily: spotifyFontFamily, color: SpotifyColors.textPrimary),
      prefixIconColor: SpotifyColors.textSecondary,
      suffixIconColor: SpotifyColors.textSecondary,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide.none),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(color: SpotifyColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(color: SpotifyColors.error),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: SpotifyColors.green,
      selectionColor: SpotifyColors.green.withValues(alpha: 0.35),
      selectionHandleColor: SpotifyColors.green,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: SpotifyColors.textPrimary,
      contentTextStyle: TextStyle(fontFamily: spotifyFontFamily, color: Colors.black, fontWeight: FontWeight.w600),
      elevation: 10.0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8.0))),
      dismissDirection: DismissDirection.horizontal,
    ),
    tooltipTheme: const TooltipThemeData(waitDuration: Duration(milliseconds: 800), preferBelow: false),
    pageTransitionsTheme: pageTransitionsTheme ?? base.pageTransitionsTheme,
  );
}
