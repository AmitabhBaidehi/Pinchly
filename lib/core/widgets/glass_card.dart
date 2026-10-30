import 'dart:ui';
import 'package:flutter/material.dart';

/// A premium glassmorphism container with backdrop blur, subtle gradient,
/// fine frosted border, and soft diffuse ambient shadow.
class GlassCard extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double blur;
  final Color? tintColor;
  final double opacity;
  final Border? customBorder;
  final VoidCallback? onTap;

  const GlassCard({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.padding = const EdgeInsets.all(16.0),
    this.margin,
    this.blur = 16.0,
    this.tintColor,
    this.opacity = 0.65,
    this.customBorder,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final defaultTint = tintColor ??
        (isDark ? const Color(0xFF231634) : const Color(0xFFFFFFFF));

    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.7);

    final highlightGradient = LinearGradient(
      colors: isDark
          ? [
              defaultTint.withValues(alpha: opacity * 1.1),
              defaultTint.withValues(alpha: opacity * 0.7),
            ]
          : [
              defaultTint.withValues(alpha: opacity * 1.05),
              defaultTint.withValues(alpha: opacity * 0.8),
            ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    final cardContent = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: highlightGradient,
            borderRadius: BorderRadius.circular(borderRadius),
            border: customBorder ??
                Border.all(
                  color: borderColor,
                  width: 1.2,
                ),
          ),
          child: child,
        ),
      ),
    );

    final outerContainer = Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.35)
                : const Color(0xFF4A2A5E).withValues(alpha: 0.08),
            blurRadius: 20,
            spreadRadius: -2,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: isDark
                ? const Color(0xFFFF6B4A).withValues(alpha: 0.05)
                : const Color(0xFFFFB26B).withValues(alpha: 0.12),
            blurRadius: 14,
            spreadRadius: -4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: cardContent,
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(borderRadius),
          onTap: onTap,
          child: outerContainer,
        ),
      );
    }

    return outerContainer;
  }
}
