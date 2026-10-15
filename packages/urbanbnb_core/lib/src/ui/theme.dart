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
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.green,
    brightness: brightness,
    primary: dark ? Brand.green : Brand.greenDeep,
    secondary: Brand.forest,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);

  return base.copyWith(
    scaffoldBackgroundColor: dark ? const Color(0xFF0F1512) : Colors.white,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xFF0F1512) : Colors.white,
      foregroundColor: dark ? Colors.white : Brand.ink,
      elevation: 0,
      scrolledUnderElevation: 1,
      centerTitle: false,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700, color: dark ? Colors.white : Brand.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.green,
        foregroundColor: Brand.onGreen,
        minimumSize: const Size(64, 50),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: dark ? Colors.white24 : Brand.line),
        foregroundColor: dark ? Colors.white : Brand.ink,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF1A221E) : Brand.shell.withValues(alpha: 0.6),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Brand.green, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: dark ? const Color(0xFF161E1A) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: dark ? Colors.white12 : Brand.line),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      side: BorderSide(color: dark ? Colors.white24 : Brand.line),
    ),
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: Brand.wash,
      backgroundColor: dark ? const Color(0xFF0F1512) : Colors.white,
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    dividerTheme: DividerThemeData(color: dark ? Colors.white12 : Brand.line, space: 1),
  );
}
