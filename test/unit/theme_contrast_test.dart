import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinchly/core/theme/app_colors.dart';

double _linearize(double srgb) {
  if (srgb <= 0.04045) {
    return srgb / 12.92;
  }
  return math.pow((srgb + 0.055) / 1.055, 2.4).toDouble();
}

double _relativeLuminance(Color color) {
  final r = _linearize(color.r);
  final g = _linearize(color.g);
  final b = _linearize(color.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double calculateContrastRatio(Color foreground, Color background) {
  final l1 = _relativeLuminance(foreground);
  final l2 = _relativeLuminance(background);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('WCAG 2.1 Contrast Ratio Verification (>= 4.5:1)', () {
    test('Light theme contrast ratios exceed 4.5:1', () {
      // 1. Text on Background
      final textOnBg = calculateContrastRatio(AppColors.lightTextPrimary, AppColors.lightBackground);
      expect(textOnBg, greaterThanOrEqualTo(4.5), reason: 'Light: text on background must be >= 4.5 (was $textOnBg)');

      // 2. Text on Surface
      final textOnSurface = calculateContrastRatio(AppColors.lightTextPrimary, AppColors.lightSurface);
      expect(textOnSurface, greaterThanOrEqualTo(4.5), reason: 'Light: text on surface must be >= 4.5 (was $textOnSurface)');

      // 3. onPrimary on Primary
      final onPrimaryRatio = calculateContrastRatio(AppColors.lightOnPrimary, AppColors.lightPrimary);
      expect(onPrimaryRatio, greaterThanOrEqualTo(4.5), reason: 'Light: onPrimary on primary must be >= 4.5 (was $onPrimaryRatio)');

      // 4. Deep aubergine on Coral (Text on Coral is ALWAYS aubergine)
      final textOnCoral = calculateContrastRatio(AppColors.lightOnCoral, AppColors.lightCoral);
      expect(textOnCoral, greaterThanOrEqualTo(4.5), reason: 'Light: aubergine on coral must be >= 4.5 (was $textOnCoral)');

      // 5. Deep aubergine on Apricot (Text on Apricot is ALWAYS aubergine)
      final textOnApricot = calculateContrastRatio(AppColors.lightOnApricot, AppColors.lightApricot);
      expect(textOnApricot, greaterThanOrEqualTo(4.5), reason: 'Light: aubergine on apricot must be >= 4.5 (was $textOnApricot)');

      // 6. textSecondary on Background
      final secTextOnBg = calculateContrastRatio(AppColors.lightTextSecondary, AppColors.lightBackground);
      expect(secTextOnBg, greaterThanOrEqualTo(4.5), reason: 'Light: textSecondary on background must be >= 4.5 (was $secTextOnBg)');
    });

    test('Dark theme contrast ratios exceed 4.5:1', () {
      // 1. Text on Background
      final textOnBg = calculateContrastRatio(AppColors.darkTextPrimary, AppColors.darkBackground);
      expect(textOnBg, greaterThanOrEqualTo(4.5), reason: 'Dark: text on background must be >= 4.5 (was $textOnBg)');

      // 2. Text on Surface
      final textOnSurface = calculateContrastRatio(AppColors.darkTextPrimary, AppColors.darkSurface);
      expect(textOnSurface, greaterThanOrEqualTo(4.5), reason: 'Dark: text on surface must be >= 4.5 (was $textOnSurface)');

      // 3. onPrimary on Primary
      final onPrimaryRatio = calculateContrastRatio(AppColors.darkOnPrimary, AppColors.darkPrimary);
      expect(onPrimaryRatio, greaterThanOrEqualTo(4.5), reason: 'Dark: onPrimary on primary must be >= 4.5 (was $onPrimaryRatio)');

      // 4. Deep aubergine on Coral (Text on Coral is ALWAYS aubergine)
      final textOnCoral = calculateContrastRatio(AppColors.darkOnCoral, AppColors.darkCoral);
      expect(textOnCoral, greaterThanOrEqualTo(4.5), reason: 'Dark: aubergine on coral must be >= 4.5 (was $textOnCoral)');

      // 5. Deep aubergine on Apricot (Text on Apricot is ALWAYS aubergine)
      final textOnApricot = calculateContrastRatio(AppColors.darkOnApricot, AppColors.darkApricot);
      expect(textOnApricot, greaterThanOrEqualTo(4.5), reason: 'Dark: aubergine on apricot must be >= 4.5 (was $textOnApricot)');

      // 6. textSecondary on Background
      final secTextOnBg = calculateContrastRatio(AppColors.darkTextSecondary, AppColors.darkBackground);
      expect(secTextOnBg, greaterThanOrEqualTo(4.5), reason: 'Dark: textSecondary on background must be >= 4.5 (was $secTextOnBg)');
    });
  });
}
