import 'package:flutter/material.dart';
import 'app_colors.dart';

class CategoryVisuals {
  CategoryVisuals._();

  static IconData getIcon(String category) {
    switch (category.toLowerCase()) {
      case 'recipe':
        return Icons.restaurant_menu;
      case 'travel':
        return Icons.place;
      case 'tutorial':
      case 'productivity':
        return Icons.bolt;
      case 'directory':
        return Icons.apps;
      case 'comparison':
        return Icons.compare_arrows;
      case 'educational':
        return Icons.school;
      case 'business':
        return Icons.trending_up;
      default:
        return Icons.article;
    }
  }

  static LinearGradient getGradient(String category, {bool isDark = false}) {
    switch (category.toLowerCase()) {
      case 'recipe':
        return isDark
            ? const LinearGradient(
                colors: [Color(0xFF4D2018), AppColors.darkCoral],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [AppColors.lightCoral, Color(0xFFFF9E80)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              );
      case 'travel':
        return isDark
            ? const LinearGradient(
                colors: [Color(0xFF332147), AppColors.darkTrip],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [AppColors.lightTrip, Color(0xFFA58BC4)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              );
      case 'tutorial':
      case 'productivity':
      case 'educational':
      case 'directory':
        return isDark
            ? const LinearGradient(
                colors: [Color(0xFF4A321B), AppColors.darkApricot],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [AppColors.lightApricot, Color(0xFFFFD1A4)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              );
      default:
        return isDark
            ? const LinearGradient(
                colors: [AppColors.darkSurfaceVariant, AppColors.darkPrimary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [AppColors.lightPrimary, Color(0xFF6E4389)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              );
    }
  }

  static Color getAccentColor(String category, {bool isDark = false}) {
    switch (category.toLowerCase()) {
      case 'recipe':
        return isDark ? AppColors.darkRecipe : AppColors.lightRecipe;
      case 'travel':
        return isDark ? AppColors.darkTrip : AppColors.lightTrip;
      case 'tutorial':
      case 'productivity':
      case 'educational':
      case 'directory':
        return isDark ? AppColors.darkTech : AppColors.lightTech;
      default:
        return isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    }
  }
}
