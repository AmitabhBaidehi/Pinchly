import 'package:flutter/material.dart';

class CategoryVisuals {
  CategoryVisuals._();

  static IconData getIcon(String category) {
    switch (category.toLowerCase()) {
      case 'recipe':
        return Icons.restaurant_menu;
      case 'travel':
        return Icons.flight_takeoff;
      case 'tutorial':
        return Icons.code;
      case 'directory':
        return Icons.apps;
      case 'comparison':
        return Icons.compare_arrows;
      case 'educational':
        return Icons.school;
      case 'productivity':
        return Icons.bolt;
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
                colors: [Color(0xFF8D3B1B), Color(0xFFE07A5F)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [Color(0xFFE07A5F), Color(0xFFF4A261)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              );
      case 'travel':
        return isDark
            ? const LinearGradient(
                colors: [Color(0xFF1B4965), Color(0xFF62B6CB)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [Color(0xFF0077B6), Color(0xFF90E0EF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              );
      case 'tutorial':
      case 'productivity':
        return isDark
            ? const LinearGradient(
                colors: [Color(0xFF2B2D42), Color(0xFF4A4E69)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [Color(0xFF4361EE), Color(0xFF7209B7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              );
      case 'business':
        return isDark
            ? const LinearGradient(
                colors: [Color(0xFF143601), Color(0xFF538D22)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [Color(0xFF2D6A4F), Color(0xFF74C69D)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              );
      case 'educational':
        return isDark
            ? const LinearGradient(
                colors: [Color(0xFF3A0CA3), Color(0xFF7209B7)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [Color(0xFF5A189A), Color(0xFF9D4EDD)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              );
      default:
        return isDark
            ? const LinearGradient(
                colors: [Color(0xFF1F2430), Color(0xFF343B4E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [Color(0xFF3F4BB8), Color(0xFF6C79E0)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              );
    }
  }

  static Color getAccentColor(String category) {
    switch (category.toLowerCase()) {
      case 'recipe':
        return const Color(0xFFE07A5F);
      case 'travel':
        return const Color(0xFF0077B6);
      case 'tutorial':
        return const Color(0xFF4361EE);
      case 'productivity':
        return const Color(0xFF7209B7);
      case 'business':
        return const Color(0xFF2D6A4F);
      case 'educational':
        return const Color(0xFF5A189A);
      default:
        return const Color(0xFF3F4BB8);
    }
  }
}
