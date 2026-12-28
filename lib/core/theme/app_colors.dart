import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // ==========================================
  // Apple iOS Clean Light Palette
  // ==========================================
  // iOS System Grouped Background (#F2F2F7) & Pure White Surface (#FFFFFF)
  static const Color lightBackground = Color(0xFFF2F2F7);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFE5E5EA);
  static const Color lightOutline = Color(0xFFD1D1D6);

  // iOS System Blue as Primary (#007AFF)
  static const Color lightPrimary = Color(0xFF007AFF);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightPrimaryContainer = Color(0xFFE5F1FF);
  static const Color lightOnPrimaryContainer = Color(0xFF004085);

  // Accents: Clean iOS System Orange & Indigo
  static const Color lightCoral = Color(0xFFFF9500); // iOS System Orange
  static const Color lightOnCoral = Color(0xFFFFFFFF);
  static const Color lightSecondary = Color(0xFF5856D6); // iOS Indigo
  static const Color lightOnSecondary = Color(0xFFFFFFFF);
  static const Color lightSecondaryContainer = Color(0xFFEBEBFA);
  static const Color lightOnSecondaryContainer = Color(0xFF2C2A80);

  static const Color lightApricot = Color(0xFFFF9500);
  static const Color lightOnApricot = Color(0xFFFFFFFF);
  static const Color lightTertiary = Color(0xFF34C759); // iOS Mint Green
  static const Color lightOnTertiary = Color(0xFFFFFFFF);
  static const Color lightTertiaryContainer = Color(0xFFE8F9ED);
  static const Color lightOnTertiaryContainer = Color(0xFF0D5E22);

  // iOS Text Hierarchy (San Francisco Style)
  static const Color lightTextPrimary = Color(0xFF000000);
  static const Color lightTextSecondary = Color(0xFF8E8E93);

  // iOS System Status Colors
  static const Color lightSuccess = Color(0xFF34C759); // iOS Green
  static const Color lightError = Color(0xFFFF3B30);   // iOS Red
  static const Color lightWarning = Color(0xFFFF9500); // iOS Orange

  // Category specific semantic colors
  static const Color lightRecipe = Color(0xFFFF9500); // Orange
  static const Color lightTrip = Color(0xFF007AFF);   // System Blue
  static const Color lightTech = Color(0xFF5856D6);   // Indigo

  // ==========================================
  // Apple iOS Dark Palette
  // ==========================================
  // True Deep Black / Dark Charcoal Background & Card Surface
  static const Color darkBackground = Color(0xFF000000);
  static const Color darkSurface = Color(0xFF1C1C1E);
  static const Color darkSurfaceVariant = Color(0xFF2C2C2E);
  static const Color darkOutline = Color(0xFF3A3A3C);

  // iOS Dark Blue
  static const Color darkPrimary = Color(0xFF0A84FF);
  static const Color darkOnPrimary = Color(0xFFFFFFFF);
  static const Color darkPrimaryContainer = Color(0xFF003875);
  static const Color darkOnPrimaryContainer = Color(0xFFD0E6FF);

  // iOS Dark Accents
  static const Color darkCoral = Color(0xFFFF9F0A);
  static const Color darkOnCoral = Color(0xFF000000);
  static const Color darkSecondary = Color(0xFF5E5CE6);
  static const Color darkOnSecondary = Color(0xFFFFFFFF);
  static const Color darkSecondaryContainer = Color(0xFF2E2C78);
  static const Color darkOnSecondaryContainer = Color(0xFFE0E0FF);

  static const Color darkApricot = Color(0xFFFF9F0A);
  static const Color darkOnApricot = Color(0xFF000000);
  static const Color darkTertiary = Color(0xFF30D158);
  static const Color darkOnTertiary = Color(0xFF000000);
  static const Color darkTertiaryContainer = Color(0xFF104C20);
  static const Color darkOnTertiaryContainer = Color(0xFFD2F7DC);

  // iOS Dark Text Hierarchy
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFF8E8E93);

  // Status & Category specific
  static const Color darkSuccess = Color(0xFF30D158);
  static const Color darkError = Color(0xFFFF453A);
  static const Color darkWarning = Color(0xFFFF9F0A);

  // Category specific semantic colors
  static const Color darkRecipe = Color(0xFFFF9F0A);
  static const Color darkTrip = Color(0xFF0A84FF);
  static const Color darkTech = Color(0xFF5E5CE6);
}
