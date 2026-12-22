import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'tokens.dart';

class AppTheme {
  static ThemeData light({bool fonts = true}) => _build(AppColors.light, Brightness.light, fonts);
  static ThemeData dark({bool fonts = true}) => _build(AppColors.dark, Brightness.dark, fonts);

  static ThemeData _build(AppColors c, Brightness b, bool fonts) {
    final scheme = ColorScheme.fromSeed(seedColor: c.brand, brightness: b).copyWith(
      primary: c.brand, onPrimary: Colors.white, surface: c.surface, onSurface: c.text1,
      error: c.bad, onError: c.onBad, outline: c.border2, outlineVariant: c.border,
    );
    final base = ThemeData(brightness: b, colorScheme: scheme, useMaterial3: true, scaffoldBackgroundColor: c.canvas, extensions: [c]);
    final text = fonts ? GoogleFonts.plusJakartaSansTextTheme(base.textTheme) : base.textTheme;
    final themed = text.apply(bodyColor: c.text1, displayColor: c.text1);
    OutlineInputBorder border(Color col, [double w = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.md), borderSide: BorderSide(color: col, width: w));
    return base.copyWith(
      textTheme: themed,
      dividerColor: c.border,
      cardColor: c.surface,
      dialogTheme: DialogThemeData(backgroundColor: c.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.xl))),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: c.surface, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)))),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: c.surface, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: border(c.border2), enabledBorder: border(c.border2), focusedBorder: border(c.brand, 2), errorBorder: border(c.bad),
        labelStyle: TextStyle(color: c.text2), hintStyle: TextStyle(color: c.text3),
      ),
      snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: c.nav, contentTextStyle: const TextStyle(color: Colors.white)),
      tooltipTheme: TooltipThemeData(decoration: BoxDecoration(color: c.nav, borderRadius: BorderRadius.circular(8)), textStyle: const TextStyle(color: Colors.white, fontSize: 12)),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: ZoomPageTransitionsBuilder(),
        TargetPlatform.macOS: ZoomPageTransitionsBuilder(),
        TargetPlatform.linux: ZoomPageTransitionsBuilder(),
      }),
    );
  }
}
