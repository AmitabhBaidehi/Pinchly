import 'package:noteloom/domain/entities/note.dart';

enum ExtractionStatus {
  full,
  partial,
  metadataOnly,
  loginRequired,
  unavailable,
  unsupported,
  failed,
  userProvided,
}

enum ContentFieldOrigin {
  extracted,
  userProvided,
}

class ExtractedContent {
  const ExtractedContent({
    required this.sourceUrl,
    required this.canonicalUrl,
    required this.platform,
    required this.title,
    required this.status,
    this.author,
    this.description,
    this.bodyText,
    this.transcriptText,
    this.language,
    this.publishedAt,
    this.durationSeconds,
    this.thumbnailUrl,
    this.links = const [],
    this.headings = const [],
    this.fieldOrigins = const {},
    this.warnings = const [],
  });

  final String sourceUrl;
  final String canonicalUrl;
  final SourcePlatform platform;
  final String title;
  final ExtractionStatus status;
  final String? author;
  final String? description;
  final String? bodyText;
  final String? transcriptText;
  final String? language;
  final DateTime? publishedAt;
  final int? durationSeconds;
  final String? thumbnailUrl;
  final List<String> links;
  final List<String> headings;
  final Map<String, ContentFieldOrigin> fieldOrigins;
  final List<String> warnings;

  ExtractedContent copyWith({
    String? sourceUrl,
    String? canonicalUrl,
    SourcePlatform? platform,
    String? title,
    ExtractionStatus? status,
    String? author,
    String? description,
    String? bodyText,
    String? transcriptText,
    String? language,
    DateTime? publishedAt,
    int? durationSeconds,
    String? thumbnailUrl,
    List<String>? links,
    List<String>? headings,
    Map<String, ContentFieldOrigin>? fieldOrigins,
    List<String>? warnings,
  }) {
    return ExtractedContent(
      sourceUrl: sourceUrl ?? this.sourceUrl,
      canonicalUrl: canonicalUrl ?? this.canonicalUrl,
      platform: platform ?? this.platform,
      title: title ?? this.title,
      status: status ?? this.status,
      author: author ?? this.author,
      description: description ?? this.description,
      bodyText: bodyText ?? this.bodyText,
      transcriptText: transcriptText ?? this.transcriptText,
      language: language ?? this.language,
      publishedAt: publishedAt ?? this.publishedAt,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      links: links ?? this.links,
      headings: headings ?? this.headings,
      fieldOrigins: fieldOrigins ?? this.fieldOrigins,
      warnings: warnings ?? this.warnings,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sourceUrl': sourceUrl,
      'canonicalUrl': canonicalUrl,
      'platform': platform.name,
      'title': title,
      'status': status.name,
      'author': author,
      'description': description,
      'bodyText': bodyText,
      'transcriptText': transcriptText,
      'language': language,
      'publishedAt': publishedAt?.toIso8601String(),
      'durationSeconds': durationSeconds,
      'thumbnailUrl': thumbnailUrl,
      'links': links,
      'headings': headings,
      'fieldOrigins': fieldOrigins.map((k, v) => MapEntry(k, v.name)),
      'warnings': warnings,
    };
  }

  factory ExtractedContent.fromJson(Map<String, dynamic> json) {
    final origins = <String, ContentFieldOrigin>{};
    if (json['fieldOrigins'] is Map) {
      (json['fieldOrigins'] as Map).forEach((k, v) {
        origins[k.toString()] = ContentFieldOrigin.values.firstWhere(
          (o) => o.name == v,
          orElse: () => ContentFieldOrigin.extracted,
        );
      });
    }

    return ExtractedContent(
      sourceUrl: json['sourceUrl'] as String? ?? '',
      canonicalUrl: json['canonicalUrl'] as String? ?? '',
      platform: SourcePlatform.values.firstWhere(
        (p) => p.name == json['platform'],
        orElse: () => SourcePlatform.other,
      ),
      title: json['title'] as String? ?? '',
      status: ExtractionStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => ExtractionStatus.failed,
      ),
      author: json['author'] as String?,
      description: json['description'] as String?,
      bodyText: json['bodyText'] as String?,
      transcriptText: json['transcriptText'] as String?,
      language: json['language'] as String?,
      publishedAt: json['publishedAt'] != null
          ? DateTime.tryParse(json['publishedAt'] as String)
          : null,
      durationSeconds: json['durationSeconds'] as int?,
      thumbnailUrl: json['thumbnailUrl'] as String?,
      links: (json['links'] as List<dynamic>?)?.cast<String>() ?? const [],
      headings: (json['headings'] as List<dynamic>?)?.cast<String>() ?? const [],
      fieldOrigins: origins,
      warnings: (json['warnings'] as List<dynamic>?)?.cast<String>() ?? const [],
    );
  }
}
