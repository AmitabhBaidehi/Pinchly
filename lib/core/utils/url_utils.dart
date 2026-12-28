class UrlUtils {
  UrlUtils._();

  static bool isValidWebUrl(String? url) {
    if (url == null || url.trim().isEmpty) return false;
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return false;
    return (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty;
  }

  static String? extractFirstUrl(String text) {
    final urlRegex = RegExp(r'https?://[^\s]+');
    final match = urlRegex.firstMatch(text);
    return match?.group(0);
  }

  /// Extracts surrounding caption/text accompanying a URL (e.g. from a shared Instagram post)
  static String? extractAccompanyingText(String text, String? url) {
    if (url == null || url.isEmpty) return text.trim().isEmpty ? null : text.trim();
    final remaining = text.replaceAll(url, '').trim();
    return remaining.isNotEmpty ? remaining : null;
  }

  static String normalizeUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return url.trim();

    // Remove tracking query parameters (utm_*, fbclid, igshid, si, etc.)
    final filteredParams = Map<String, String>.from(uri.queryParameters)
      ..removeWhere((key, _) =>
          key.startsWith('utm_') ||
          key == 'fbclid' ||
          key == 'igshid' ||
          key == 'si');

    Uri cleanUri;
    if (filteredParams.isEmpty) {
      cleanUri = uri.replace(query: '', queryParameters: null);
    } else {
      cleanUri = uri.replace(queryParameters: filteredParams);
    }
    final result = cleanUri.toString();
    return result.endsWith('?') ? result.substring(0, result.length - 1) : result;
  }

  static String detectPlatform(String url) {
    final lower = url.toLowerCase();
    if (lower.contains('youtube.com') || lower.contains('youtu.be')) {
      return 'YouTube';
    } else if (lower.contains('instagram.com')) {
      return 'Instagram';
    } else if (lower.contains('facebook.com') || lower.contains('fb.watch')) {
      return 'Facebook';
    } else {
      return 'Web';
    }
  }

  static String extractHostOrTitle(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri != null && uri.host.isNotEmpty) {
      final host = uri.host.replaceFirst(RegExp(r'^www\.'), '');
      return host;
    }
    return 'Web Resource';
  }

  /// Extracts YouTube Video ID from standard watch URLs, youtu.be, shorts, and embed URLs.
  static String? extractYouTubeVideoId(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return null;

    final host = uri.host.toLowerCase();
    if (!host.contains('youtube.com') && !host.contains('youtu.be')) {
      return null;
    }

    if (host.contains('youtu.be')) {
      final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      return segs.isNotEmpty ? segs.first : null;
    }

    if (uri.path.contains('/shorts/')) {
      final segs = uri.pathSegments;
      final idx = segs.indexOf('shorts');
      if (idx != -1 && idx + 1 < segs.length) {
        return segs[idx + 1];
      }
    }

    if (uri.path.contains('/embed/')) {
      final segs = uri.pathSegments;
      final idx = segs.indexOf('embed');
      if (idx != -1 && idx + 1 < segs.length) {
        return segs[idx + 1];
      }
    }

    if (uri.queryParameters.containsKey('v')) {
      final v = uri.queryParameters['v'];
      if (v != null && v.isNotEmpty) {
        return v;
      }
    }

    return null;
  }
}
