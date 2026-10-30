import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../theme/category_visuals.dart';

class NoteCoverBanner extends StatelessWidget {
  final String? imageUrl;
  final String category;
  final double height;
  final double borderRadius;
  final Widget? overlayChild;

  const NoteCoverBanner({
    super.key,
    this.imageUrl,
    required this.category,
    this.height = 180,
    this.borderRadius = 16,
    this.overlayChild,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gradient = CategoryVisuals.getGradient(category, isDark: isDark);
    final icon = CategoryVisuals.getIcon(category);

    final hasValidUrl = imageUrl != null &&
        imageUrl!.trim().isNotEmpty &&
        (imageUrl!.startsWith('http://') || imageUrl!.startsWith('https://'));

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Stack(
        children: [
          Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(gradient: gradient),
            child: hasValidUrl
                ? CachedNetworkImage(
                    imageUrl: imageUrl!,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      decoration: BoxDecoration(gradient: gradient),
                      child: const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        ),
                      ),
                    ),
                    errorWidget: (context, url, error) => _buildFallbackBanner(icon),
                  )
                : _buildFallbackBanner(icon),
          ),
          // Subtle Dark Gradient Overlay for text contrast & aesthetic look
          Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.1),
                  Colors.black.withValues(alpha: 0.55),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          if (overlayChild != null)
            Positioned.fill(
              child: overlayChild!,
            ),
        ],
      ),
    );
  }

  Widget _buildFallbackBanner(IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: Colors.white.withValues(alpha: 0.85)),
          const SizedBox(height: 6),
          Text(
            category.toUpperCase(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              letterSpacing: 2.0,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
