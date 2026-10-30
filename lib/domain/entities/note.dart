enum SourcePlatform {
  youtube,
  instagram,
  facebook,
  web,
  other,
}

class Note {
  final String id;
  final String title;
  final String category;
  final String summary;
  final String contentJson;
  final String contentMarkdown;
  final String sourceUrl;
  final String sourcePlatform;
  final String extractionStatus;
  final String aiProvider;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isFavourite;
  final List<String> tags;

  const Note({
    required this.id,
    required this.title,
    required this.category,
    required this.summary,
    required this.contentJson,
    required this.contentMarkdown,
    required this.sourceUrl,
    required this.sourcePlatform,
    required this.extractionStatus,
    required this.aiProvider,
    required this.createdAt,
    required this.updatedAt,
    this.isFavourite = false,
    this.tags = const <String>[],
  });

  Note copyWith({
    String? id,
    String? title,
    String? category,
    String? summary,
    String? contentJson,
    String? contentMarkdown,
    String? sourceUrl,
    String? sourcePlatform,
    String? extractionStatus,
    String? aiProvider,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isFavourite,
    List<String>? tags,
  }) {
    return Note(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      summary: summary ?? this.summary,
      contentJson: contentJson ?? this.contentJson,
      contentMarkdown: contentMarkdown ?? this.contentMarkdown,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourcePlatform: sourcePlatform ?? this.sourcePlatform,
      extractionStatus: extractionStatus ?? this.extractionStatus,
      aiProvider: aiProvider ?? this.aiProvider,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isFavourite: isFavourite ?? this.isFavourite,
      tags: tags ?? this.tags,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'category': category,
      'summary': summary,
      'content_json': contentJson,
      'content_markdown': contentMarkdown,
      'source_url': sourceUrl,
      'source_platform': sourcePlatform,
      'extraction_status': extractionStatus,
      'ai_provider': aiProvider,
      'created_at': createdAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
      'is_favourite': isFavourite ? 1 : 0,
      'tags': tags,
    };
  }

  factory Note.fromJson(Map<String, dynamic> json) {
    return Note(
      id: json['id'] as String,
      title: json['title'] as String,
      category: json['category'] as String,
      summary: json['summary'] as String? ?? '',
      contentJson: json['content_json'] as String? ?? '{}',
      contentMarkdown: json['content_markdown'] as String? ?? '',
      sourceUrl: json['source_url'] as String? ?? '',
      sourcePlatform: json['source_platform'] as String? ?? 'Web',
      extractionStatus: json['extraction_status'] as String? ?? 'completed',
      aiProvider: json['ai_provider'] as String? ?? 'none',
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(json['updated_at'] as int),
      isFavourite: (json['is_favourite'] as int? ?? 0) == 1,
      tags: (json['tags'] as List<dynamic>?)?.map((dynamic e) => e.toString()).toList() ??
          const <String>[],
    );
  }
}
