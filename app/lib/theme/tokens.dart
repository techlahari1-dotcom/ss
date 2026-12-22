import 'package:flutter/material.dart';

/// Design tokens. Values mirror the "Sunrise School Portal design" canvas.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.canvas, required this.surface, required this.sunken, required this.nav,
    required this.border, required this.border2, required this.text1, required this.text2, required this.text3,
    required this.brand, required this.brandText, required this.brandTint,
    required this.sun, required this.sunText, required this.sunTint,
    required this.ok, required this.okText, required this.okTint,
    required this.bad, required this.badText, required this.badTint, required this.onBad,
    required this.infoText, required this.infoTint,
  });

  final Color canvas, surface, sunken, nav, border, border2, text1, text2, text3;
  final Color brand, brandText, brandTint, sun, sunText, sunTint;
  final Color ok, okText, okTint, bad, badText, badTint, onBad, infoText, infoTint;

  static const light = AppColors(
    canvas: Color(0xFFF6F8FC), surface: Color(0xFFFFFFFF), sunken: Color(0xFFEDF1F7), nav: Color(0xFF0B1220),
    border: Color(0xFFDCE2EC), border2: Color(0xFFB6C0D3), text1: Color(0xFF0B1220), text2: Color(0xFF4F5F7C), text3: Color(0xFF66758F),
    brand: Color(0xFF3B5BDB), brandText: Color(0xFF3B5BDB), brandTint: Color(0xFFE3E9FF),
    sun: Color(0xFFF59F00), sunText: Color(0xFF8A5A00), sunTint: Color(0xFFFFF1CC),
    ok: Color(0xFF168A5C), okText: Color(0xFF0E6B47), okTint: Color(0xFFDDF6EA),
    bad: Color(0xFFD63B45), badText: Color(0xFFB42A33), badTint: Color(0xFFFDE4E5), onBad: Color(0xFFFFFFFF),
    infoText: Color(0xFF5B34D1), infoTint: Color(0xFFEBE4FF),
  );

  static const dark = AppColors(
    canvas: Color(0xFF0B1220), surface: Color(0xFF111B2E), sunken: Color(0xFF18253D), nav: Color(0xFF070C16),
    border: Color(0xFF243452), border2: Color(0xFF5B6B88), text1: Color(0xFFF6F8FC), text2: Color(0xFFB6C0D3), text3: Color(0xFF93A1BA),
    brand: Color(0xFF4C6EF5), brandText: Color(0xFF9DB0FF), brandTint: Color(0xFF16214F),
    sun: Color(0xFFFFB224), sunText: Color(0xFFFFB224), sunTint: Color(0xFF3D2A00),
    ok: Color(0xFF3DD598), okText: Color(0xFF3DD598), okTint: Color(0xFF0F3A2B),
    bad: Color(0xFFFF6B73), badText: Color(0xFFFF8A90), badTint: Color(0xFF4A1519), onBad: Color(0xFF1A0508),
    infoText: Color(0xFFB9A2FF), infoTint: Color(0xFF2A1A5E),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      canvas: l(canvas, other.canvas), surface: l(surface, other.surface), sunken: l(sunken, other.sunken), nav: l(nav, other.nav),
      border: l(border, other.border), border2: l(border2, other.border2), text1: l(text1, other.text1), text2: l(text2, other.text2), text3: l(text3, other.text3),
      brand: l(brand, other.brand), brandText: l(brandText, other.brandText), brandTint: l(brandTint, other.brandTint),
      sun: l(sun, other.sun), sunText: l(sunText, other.sunText), sunTint: l(sunTint, other.sunTint),
      ok: l(ok, other.ok), okText: l(okText, other.okText), okTint: l(okTint, other.okTint),
      bad: l(bad, other.bad), badText: l(badText, other.badText), badTint: l(badTint, other.badTint), onBad: l(onBad, other.onBad),
      infoText: l(infoText, other.infoText), infoTint: l(infoTint, other.infoTint),
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get c => Theme.of(this).extension<AppColors>()!;
}

class Space {
  static const double xs = 4, sm = 8, md = 12, lg = 16, xl = 20, xxl = 24, x3 = 32, x4 = 40;
}

class Radii {
  static const double sm = 8, md = 12, lg = 16, xl = 24;
}
