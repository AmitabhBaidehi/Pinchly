import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTextStyles {
  AppTextStyles._();

  static TextTheme textTheme(Color primaryColor, Color secondaryColor) {
    // Primary font: Plus Jakarta Sans for headings & titles
    // Secondary font: Inter for body & captions
    // Graceful fallback to system sans-serif if offline
    final baseHeadings = GoogleFonts.plusJakartaSansTextTheme();
    final baseBody = GoogleFonts.interTextTheme();

    return TextTheme(
      displayLarge: baseHeadings.displayLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: primaryColor,
      ),
      displayMedium: baseHeadings.displayMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: primaryColor,
      ),
      displaySmall: baseHeadings.displaySmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: primaryColor,
      ),
      headlineLarge: baseHeadings.headlineLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: primaryColor,
      ),
      headlineMedium: baseHeadings.headlineMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: primaryColor,
      ),
      headlineSmall: baseHeadings.headlineSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: primaryColor,
      ),
      titleLarge: baseHeadings.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: primaryColor,
      ),
      titleMedium: baseHeadings.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: primaryColor,
      ),
      titleSmall: baseHeadings.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: primaryColor,
      ),
      bodyLarge: baseBody.bodyLarge?.copyWith(
        fontWeight: FontWeight.w400,
        color: primaryColor,
      ),
      bodyMedium: baseBody.bodyMedium?.copyWith(
        fontWeight: FontWeight.w400,
        color: primaryColor,
      ),
      bodySmall: baseBody.bodySmall?.copyWith(
        fontWeight: FontWeight.w400,
        color: secondaryColor,
      ),
      labelLarge: baseBody.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: primaryColor,
      ),
      labelMedium: baseBody.labelMedium?.copyWith(
        fontWeight: FontWeight.w500,
        color: secondaryColor,
      ),
      labelSmall: baseBody.labelSmall?.copyWith(
        fontWeight: FontWeight.w500,
        color: secondaryColor,
      ),
    );
  }
}
