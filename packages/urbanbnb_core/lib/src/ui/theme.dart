import 'package:flutter/material.dart';

/// The website's palette, so the apps feel like the same product.
class Brand {
  static const green = Color(0xFF16C047);
  static const greenDark = Color(0xFF12A03B);
  static const greenDeep = Color(0xFF0B6B28);
  static const onGreen = Color(0xFF04280F);
  static const wash = Color(0xFFE7F7EC);
  static const forest = Color(0xFF0E3626);
  static const ink = Color(0xFF1A1A1A);
  static const body = Color(0xFF3F3F3F);
  static const muted = Color(0xFF6A6A6A);
  static const line = Color(0xFFE4E0D8);
  static const shell = Color(0xFFF4F1EA);
  static const vault = Color(0xFFB45309);
  static const vaultWash = Color(0xFFFBEFD6);
  static const danger = Color(0xFFB3261E);
  static const gold = Color(0xFFF2A93B);
  static const clayDark = Color(0xFFA75A28);
  static const cream = Color(0xFFFAF8F3);

  /// The website's typeface. Styles that replace a whole text style must name it.
  static const font = 'packages/urbanbnb_core/Figtree';

  /// For things that sit over a picture.
  static const panelShadow = [BoxShadow(color: Color(0x290E3626), blurRadius: 24, offset: Offset(0, 8))];
}

/// Colours that must change with the theme to stay readable.
extension BrandColors on BuildContext {
  bool get _dark => Theme.of(this).brightness == Brightness.dark;

  /// Supporting text.
  Color get muted => _dark ? const Color(0xFFA9B3AD) : Brand.muted;

  /// Held money and things to act on, as text on the page, a card or [vaultWash].
  Color get vault => _dark ? const Color(0xFFF0A95B) : Brand.vault;

  /// Quiet panels that carry the page's own text.
  Color get vaultWash => _dark ? const Color(0xFF33271A) : Brand.vaultWash;
  Color get dangerWash => _dark ? const Color(0xFF331D1A) : const Color(0xFFFDF3F1);
  Color get wash => _dark ? const Color(0xFF15301F) : Brand.wash;
  Color get shell => _dark ? const Color(0xFF1E2823) : Brand.shell;

  /// The chosen tab or category, and what is written on it.
  Color get picked => _dark ? Brand.green : Brand.forest;
  Color get onPicked => _dark ? Brand.onGreen : Colors.white;
}

final _themes = {for (final b in Brightness.values) b: _buildTheme(b)};

/// The same object every time, so a rebuild does not animate from one theme to an equal one.
ThemeData buildTheme(Brightness brightness) => _themes[brightness]!;

ThemeData _buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.green,
    brightness: brightness,
    primary: dark ? Brand.green : Brand.greenDeep,
    secondary: Brand.forest,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness, fontFamily: Brand.font);

  return base.copyWith(
    scaffoldBackgroundColor: dark ? const Color(0xFF0F1512) : Brand.cream,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF0F1512) : Brand.cream,
      foregroundColor: dark ? Colors.white : Brand.ink,
      elevation: 0,
      scrolledUnderElevation: 1,
      centerTitle: false,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800, letterSpacing: -0.4, color: dark ? Colors.white : Brand.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.green,
        foregroundColor: Brand.onGreen,
        minimumSize: const Size(64, 50),
        textStyle: const TextStyle(fontFamily: Brand.font, fontWeight: FontWeight.w700, fontSize: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        // Lighter at the top, darker below, over whatever colour the button has.
        backgroundBuilder: (_, states, child) => states.contains(WidgetState.disabled)
            ? child!
            : DecoratedBox(
                decoration: const BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x14FFFFFF), Color(0x1F000000)])),
                child: child),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        backgroundColor: dark ? null : Colors.white,
        textStyle: const TextStyle(fontFamily: Brand.font, fontWeight: FontWeight.w600, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: dark ? Colors.white24 : const Color(0xFFCFCABF)),
        foregroundColor: dark ? Colors.white : Brand.ink,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF1A221E) : Colors.white,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: dark ? Colors.white24 : Brand.line)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: dark ? Colors.white24 : Brand.line)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Brand.green, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: dark ? const Color(0xFF161E1A) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: dark ? Colors.white12 : Brand.line),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      side: BorderSide(color: dark ? Colors.white24 : Brand.line),
    ),
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: Brand.green,
      backgroundColor: dark ? const Color(0xFF161E1A) : Colors.white,
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected) ? Brand.onGreen : (dark ? Colors.white70 : Brand.muted))),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontFamily: Brand.font,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: s.contains(WidgetState.selected)
              ? (dark ? Colors.white : Brand.forest)
              : (dark ? Colors.white70 : Brand.muted))),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Brand.green,
      foregroundColor: Brand.onGreen,
      shape: StadiumBorder(),
      extendedTextStyle: TextStyle(fontFamily: Brand.font, fontWeight: FontWeight.w700, fontSize: 15),
    ),
    dividerTheme: DividerThemeData(color: dark ? Colors.white12 : Brand.line, space: 1),
  );
}
