import 'dart:convert';
import 'package:html/parser.dart' as html_parser;

class YouTubeWatchPageData {
  const YouTubeWatchPageData({
    this.title,
    this.description,
    this.durationSeconds,
    this.author,
    this.captionTracks = const [],
  });

  final String? title;
  final String? description;
  final int? durationSeconds;
  final String? author;
  final List<YouTubeCaptionTrack> captionTracks;
}

class YouTubeCaptionTrack {
  const YouTubeCaptionTrack({
    required this.baseUrl,
    required this.languageCode,
    this.name,
    this.kind,
  });

  final String baseUrl;
  final String languageCode;
  final String? name;
  final String? kind;

  factory YouTubeCaptionTrack.fromJson(Map<String, dynamic> json) {
    return YouTubeCaptionTrack(
      baseUrl: json['baseUrl'] as String? ?? '',
      languageCode: json['languageCode'] as String? ?? '',
      name: json['name']?['simpleText'] as String?,
      kind: json['kind'] as String?,
    );
  }
}

class YouTubeWatchPageParser {
  const YouTubeWatchPageParser();

  YouTubeWatchPageData parseHtml(String html) {
    String? title;
    String? description;
    int? durationSeconds;
    String? author;
    final captionTracks = <YouTubeCaptionTrack>[];

    // Try HTML OpenGraph and meta tags first
    final doc = html_parser.parse(html);
    for (final meta in doc.querySelectorAll('meta')) {
      final name = meta.attributes['name']?.toLowerCase() ??
          meta.attributes['property']?.toLowerCase();
      final content = meta.attributes['content']?.trim();
      if (content != null && content.isNotEmpty) {
        if (name == 'og:title' || name == 'title') {
          title ??= content;
        } else if (name == 'og:description' || name == 'description') {
          description ??= content;
        } else if (name == 'author') {
          author ??= content;
        }
      }
    }

    // Try ytInitialPlayerResponse JSON embedded in page
    final playerResponseRegex = RegExp(r'ytInitialPlayerResponse\s*=\s*(\{.+?\});\s*(?:var|</script>)', dotAll: true);
    final match = playerResponseRegex.firstMatch(html);
    if (match != null) {
      try {
        final jsonStr = match.group(1);
        if (jsonStr != null) {
          final data = json.decode(jsonStr) as Map<String, dynamic>;
          final videoDetails = data['videoDetails'] as Map<String, dynamic>?;
          if (videoDetails != null) {
            title ??= videoDetails['title'] as String?;
            author ??= videoDetails['author'] as String?;
            description ??= videoDetails['shortDescription'] as String?;
            final lengthSeconds = videoDetails['lengthSeconds'] as String?;
            if (lengthSeconds != null) {
              durationSeconds = int.tryParse(lengthSeconds);
            }
          }

          final captions = data['captions']?['playerCaptionsTracklistRenderer']?['captionTracks'];
          if (captions is List) {
            for (final item in captions) {
              if (item is Map<String, dynamic>) {
                captionTracks.add(YouTubeCaptionTrack.fromJson(item));
              }
            }
          }
        }
      } catch (_) {
        // Tolerant to malformed player response
      }
    }

    return YouTubeWatchPageData(
      title: title,
      description: description,
      durationSeconds: durationSeconds,
      author: author,
      captionTracks: captionTracks,
    );
  }
}
