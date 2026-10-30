import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Golden Hour Light Palette (60-30-10)
  // 60% Cream Background & Clean Surface
  static const Color lightBackground = Color(0xFFFFF8F3);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFF9EFE7);
  static const Color lightOutline = Color(0xFFE6DCE8);

  // 30% Deep Aubergine (Primary brand, headings, app bar, navigation)
  static const Color lightPrimary = Color(0xFF4A2A5E);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightPrimaryContainer = Color(0xFFF0E5F7);
  static const Color lightOnPrimaryContainer = Color(0xFF231530);

  // 10% Accents: Coral (Primary CTA) & Apricot (Chips/Highlights)
  // Text on Coral & Apricot is ALWAYS deep aubergine (#231530), NEVER white!
  static const Color lightCoral = Color(0xFFFF6B4A);
  static const Color lightOnCoral = Color(0xFF231530);
  static const Color lightSecondary = Color(0xFFFF6B4A);
  static const Color lightOnSecondary = Color(0xFF231530);
  static const Color lightSecondaryContainer = Color(0xFFFFDDD4);
  static const Color lightOnSecondaryContainer = Color(0xFF231530);

  static const Color lightApricot = Color(0xFFFFB26B);
  static const Color lightOnApricot = Color(0xFF231530);
  static const Color lightTertiary = Color(0xFFFFB26B);
  static const Color lightOnTertiary = Color(0xFF231530);
  static const Color lightTertiaryContainer = Color(0xFFFFE8D4);
  static const Color lightOnTertiaryContainer = Color(0xFF231530);

  // Text
  static const Color lightTextPrimary = Color(0xFF231530);
  static const Color lightTextSecondary = Color(0xFF6B5A78);

  // Status & Category specific
  static const Color lightSuccess = Color(0xFF2E9E5B);
  static const Color lightError = Color(0xFFD92D20);
  static const Color lightWarning = Color(0xFFE28200);

  // Category specific semantic colors
  static const Color lightRecipe = Color(0xFFFF6B4A); // Coral
  static const Color lightTrip = Color(0xFF7A5C99);   // Dusk Purple
  static const Color lightTech = Color(0xFFFFB26B);   // Apricot

  // ==========================================
  // Golden Hour Dark Palette
  // ==========================================
  static const Color darkBackground = Color(0xFF170F1F);
  static const Color darkSurface = Color(0xFF221730);
  static const Color darkSurfaceVariant = Color(0xFF2E2040);
  static const Color darkOutline = Color(0xFF3A2C48);

  // Primary Aubergine Tint
  static const Color darkPrimary = Color(0xFFD5B6F0);
  static const Color darkOnPrimary = Color(0xFF231530);
  static const Color darkPrimaryContainer = Color(0xFF3B214C);
  static const Color darkOnPrimaryContainer = Color(0xFFF3EAF7);

  // Secondary Coral Accent
  static const Color darkCoral = Color(0xFFFF8A70);
  static const Color darkOnCoral = Color(0xFF231530);
  static const Color darkSecondary = Color(0xFFFF8A70);
  static const Color darkOnSecondary = Color(0xFF231530);
  static const Color darkSecondaryContainer = Color(0xFF4D2018);
  static const Color darkOnSecondaryContainer = Color(0xFFFFDCD5);

  // Tertiary Apricot Accent
  static const Color darkApricot = Color(0xFFFFC58F);
  static const Color darkOnApricot = Color(0xFF231530);
  static const Color darkTertiary = Color(0xFFFFC58F);
  static const Color darkOnTertiary = Color(0xFF231530);
  static const Color darkTertiaryContainer = Color(0xFF4A321B);
  static const Color darkOnTertiaryContainer = Color(0xFFFFEAD8);

  // Text
  static const Color darkTextPrimary = Color(0xFFF3EAF7);
  static const Color darkTextSecondary = Color(0xFFB8A9C4);

  // Status & Category specific
  static const Color darkSuccess = Color(0xFF5BD18B);
  static const Color darkError = Color(0xFFFF8B80);
  static const Color darkWarning = Color(0xFFFFC070);

  // Category specific semantic colors
  static const Color darkRecipe = Color(0xFFFF8A70); // Coral
  static const Color darkTrip = Color(0xFFB79ADB);   // Dusk Purple
  static const Color darkTech = Color(0xFFFFC58F);   // Apricot
}
