import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sunrise_school/theme/theme.dart';
import 'package:sunrise_school/theme/tokens.dart';

double _lum(Color c) => c.computeLuminance();
double contrast(Color a, Color b) {
  final l1 = _lum(a), l2 = _lum(b);
  final hi = l1 > l2 ? l1 : l2, lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final entry in {'light': AppColors.light, 'dark': AppColors.dark}.entries) {
    final c = entry.value;
    group('${entry.key} palette contrast (WCAG AA)', () {
      test('body text on canvas and surface', () {
        expect(contrast(c.text1, c.canvas), greaterThanOrEqualTo(4.5));
        expect(contrast(c.text1, c.surface), greaterThanOrEqualTo(4.5));
        expect(contrast(c.text2, c.surface), greaterThanOrEqualTo(4.5));
      });
      test('badge text on its tint', () {
        expect(contrast(c.okText, c.okTint), greaterThanOrEqualTo(4.5));
        expect(contrast(c.badText, c.badTint), greaterThanOrEqualTo(4.5));
        expect(contrast(c.sunText, c.sunTint), greaterThanOrEqualTo(4.5));
        expect(contrast(c.infoText, c.infoTint), greaterThanOrEqualTo(4.5));
        expect(contrast(c.brandText, c.brandTint), greaterThanOrEqualTo(4.5));
      });
      test('white text on the primary button', () {
        expect(contrast(Colors.white, c.brand), greaterThanOrEqualTo(4.5));
      });
    });
  }

  test('lerp keeps both ends', () {
    final mid = AppColors.light.lerp(AppColors.dark, 0.5);
    expect(mid.canvas, isNot(AppColors.light.canvas));
    expect(AppColors.light.lerp(AppColors.dark, 0).canvas, AppColors.light.canvas);
    expect(AppColors.light.lerp(AppColors.dark, 1).canvas, AppColors.dark.canvas);
  });

  test('both themes carry the token extension', () {
    expect(AppTheme.light(fonts: false).extension<AppColors>(), isNotNull);
    expect(AppTheme.dark(fonts: false).extension<AppColors>(), isNotNull);
  });
}
