enum NoteCategory {
  recipe('Recipe'),
  directory('Directory'),
  tutorial('Tutorial'),
  educational('Educational'),
  comparison('Comparison'),
  travel('Travel'),
  productivity('Productivity'),
  business('Business'),
  general('General');

  const NoteCategory(this.displayName);
  final String displayName;

  static NoteCategory fromString(String? value) {
    if (value == null) return NoteCategory.general;
    final lower = value.toLowerCase().trim();
    return NoteCategory.values.firstWhere(
      (c) => c.name.toLowerCase() == lower || c.displayName.toLowerCase() == lower,
      orElse: () => NoteCategory.general,
    );
  }
}

enum NoteLanguage {
  en('en', 'English'),
  hi('hi', 'Hindi'),
  hinglish('hinglish', 'Hinglish');

  const NoteLanguage(this.code, this.displayName);
  final String code;
  final String displayName;

  static NoteLanguage fromString(String? value) {
    if (value == null) return NoteLanguage.en;
    final lower = value.toLowerCase().trim();
    return NoteLanguage.values.firstWhere(
      (l) => l.code == lower || l.displayName.toLowerCase() == lower,
      orElse: () => NoteLanguage.en,
    );
  }
}

enum SectionType {
  text,
  bulletList,
  numberedSteps,
  code,
  recipe,
  toolList,
  itinerary,
}

sealed class NoteSection {
  final SectionType type;
  final String? heading;

  const NoteSection({required this.type, this.heading});

  Map<String, dynamic> toJson();

  static NoteSection fromJson(Map<String, dynamic> json) {
    final typeStr = json['type'] as String? ?? 'text';
    final heading = json['heading'] as String?;
    switch (typeStr) {
      case 'bulletList':
        return BulletListSection(
          heading: heading,
          items: (json['items'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
        );
      case 'numberedSteps':
        return NumberedStepsSection(
          heading: heading,
          steps: (json['steps'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
        );
      case 'code':
        return CodeSection(
          heading: heading,
          code: json['code'] as String? ?? '',
          language: json['language'] as String? ?? 'plaintext',
          isOriginal: json['isOriginal'] as bool? ?? true,
        );
      case 'recipe':
        final rawIngredients = json['ingredients'] as List<dynamic>?;
        final parsedIngredients = <RecipeIngredient>[];
        if (rawIngredients != null) {
          for (final item in rawIngredients) {
            if (item is Map<String, dynamic>) {
              parsedIngredients.add(RecipeIngredient.fromJson(item));
            } else if (item is String && item.trim().isNotEmpty) {
              parsedIngredients.add(RecipeIngredient(name: item.trim()));
            }
          }
        }
        return RecipeSection(
          heading: heading,
          servings: json['servings'] as String?,
          prepTime: json['prepTime'] as String?,
          cookTime: json['cookTime'] as String?,
          ingredients: parsedIngredients,
          equipment: (json['equipment'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
          steps: (json['steps'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
          tips: (json['tips'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
          uncertainQuantities: (json['uncertainQuantities'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              const [],
        );
      case 'toolList':
        return ToolListSection(
          heading: heading,
          items: (json['items'] as List<dynamic>?)
                  ?.map((e) => ToolItem.fromJson(e as Map<String, dynamic>))
                  .toList() ??
              const [],
        );
      case 'itinerary':
        return ItinerarySection(
          heading: heading,
          days: (json['days'] as List<dynamic>?)
                  ?.whereType<Map<String, dynamic>>()
                  .map(ItineraryDay.fromJson)
                  .toList() ??
              const [],
          budgetNote: json['budgetNote'] as String?,
          bestTime: json['bestTime'] as String?,
          tips: (json['tips'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
        );
      case 'text':
      default:
        return TextSection(
          heading: heading,
          text: json['text'] as String? ?? '',
        );
    }
  }
}

class TextSection extends NoteSection {
  final String text;

  const TextSection({super.heading, required this.text}) : super(type: SectionType.text);

  @override
  Map<String, dynamic> toJson() => {
        'type': 'text',
        if (heading != null) 'heading': heading,
        'text': text,
      };
}

class BulletListSection extends NoteSection {
  final List<String> items;

  const BulletListSection({super.heading, required this.items}) : super(type: SectionType.bulletList);

  @override
  Map<String, dynamic> toJson() => {
        'type': 'bulletList',
        if (heading != null) 'heading': heading,
        'items': items,
      };
}

class NumberedStepsSection extends NoteSection {
  final List<String> steps;

  const NumberedStepsSection({super.heading, required this.steps}) : super(type: SectionType.numberedSteps);

  @override
  Map<String, dynamic> toJson() => {
        'type': 'numberedSteps',
        if (heading != null) 'heading': heading,
        'steps': steps,
      };
}

class CodeSection extends NoteSection {
  final String code;
  final String language;
  final bool isOriginal;

  const CodeSection({
    super.heading,
    required this.code,
    this.language = 'plaintext',
    this.isOriginal = true,
  }) : super(type: SectionType.code);

  @override
  Map<String, dynamic> toJson() => {
        'type': 'code',
        if (heading != null) 'heading': heading,
        'code': code,
        'language': language,
        'isOriginal': isOriginal,
      };
}

class RecipeIngredient {
  final String name;
  final String? quantity;
  final String? unit;
  final String? note;

  const RecipeIngredient({
    required this.name,
    this.quantity,
    this.unit,
    this.note,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        if (quantity != null) 'quantity': quantity,
        if (unit != null) 'unit': unit,
        if (note != null) 'note': note,
      };

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    return RecipeIngredient(
      name: json['name'] as String? ?? '',
      quantity: json['quantity'] as String?,
      unit: json['unit'] as String?,
      note: json['note'] as String?,
    );
  }
}

class RecipeSection extends NoteSection {
  final String? servings;
  final String? prepTime;
  final String? cookTime;
  final List<RecipeIngredient> ingredients;
  final List<String> equipment;
  final List<String> steps;
  final List<String> tips;
  final List<String> uncertainQuantities;

  const RecipeSection({
    super.heading,
    this.servings,
    this.prepTime,
    this.cookTime,
    this.ingredients = const [],
    this.equipment = const [],
    this.steps = const [],
    this.tips = const [],
    this.uncertainQuantities = const [],
  }) : super(type: SectionType.recipe);

  @override
  Map<String, dynamic> toJson() => {
        'type': 'recipe',
        if (heading != null) 'heading': heading,
        if (servings != null) 'servings': servings,
        if (prepTime != null) 'prepTime': prepTime,
        if (cookTime != null) 'cookTime': cookTime,
        'ingredients': ingredients.map((i) => i.toJson()).toList(),
        'equipment': equipment,
        'steps': steps,
        'tips': tips,
        'uncertainQuantities': uncertainQuantities,
      };
}

class ItineraryItem {
  final String? time;
  final String place;
  final String? activity;
  final String? costEstimate;
  final String? notes;

  const ItineraryItem({
    this.time,
    required this.place,
    this.activity,
    this.costEstimate,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
        if (time != null) 'time': time,
        'place': place,
        if (activity != null) 'activity': activity,
        if (costEstimate != null) 'costEstimate': costEstimate,
        if (notes != null) 'notes': notes,
      };

  factory ItineraryItem.fromJson(Map<String, dynamic> json) {
    return ItineraryItem(
      time: json['time'] as String?,
      place: json['place'] as String? ?? '',
      activity: json['activity'] as String?,
      costEstimate: json['costEstimate'] as String?,
      notes: json['notes'] as String?,
    );
  }
}

class ItineraryDay {
  final String label;
  final String? title;
  final List<ItineraryItem> items;

  const ItineraryDay({
    required this.label,
    this.title,
    this.items = const [],
  });

  Map<String, dynamic> toJson() => {
        'label': label,
        if (title != null) 'title': title,
        'items': items.map((i) => i.toJson()).toList(),
      };

  factory ItineraryDay.fromJson(Map<String, dynamic> json) {
    return ItineraryDay(
      label: json['label'] as String? ?? 'Day',
      title: json['title'] as String?,
      items: (json['items'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(ItineraryItem.fromJson)
              .toList() ??
          const [],
    );
  }
}

class ItinerarySection extends NoteSection {
  final List<ItineraryDay> days;
  final String? budgetNote;
  final String? bestTime;
  final List<String> tips;

  const ItinerarySection({
    super.heading,
    this.days = const [],
    this.budgetNote,
    this.bestTime,
    this.tips = const [],
  }) : super(type: SectionType.itinerary);

  @override
  Map<String, dynamic> toJson() => {
        'type': 'itinerary',
        if (heading != null) 'heading': heading,
        'days': days.map((d) => d.toJson()).toList(),
        if (budgetNote != null) 'budgetNote': budgetNote,
        if (bestTime != null) 'bestTime': bestTime,
        'tips': tips,
      };
}

class ToolItem {
  final String name;
  final String? url;
  final String purpose;
  final List<String> features;
  final String pricing; // 'unknown', 'free', 'paid', 'freemium'
  final bool verified;
  final String? limitations;
  final List<String> alternatives;

  const ToolItem({
    required this.name,
    this.url,
    this.purpose = '',
    this.features = const [],
    this.pricing = 'unknown',
    this.verified = false,
    this.limitations,
    this.alternatives = const [],
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        if (url != null) 'url': url,
        'purpose': purpose,
        'features': features,
        'pricing': pricing,
        'verified': verified,
        if (limitations != null) 'limitations': limitations,
        'alternatives': alternatives,
      };

  factory ToolItem.fromJson(Map<String, dynamic> json) {
    return ToolItem(
      name: json['name'] as String? ?? '',
      url: json['url'] as String?,
      purpose: json['purpose'] as String? ?? '',
      features: (json['features'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
      pricing: json['pricing'] as String? ?? 'unknown',
      verified: json['verified'] as bool? ?? false,
      limitations: json['limitations'] as String?,
      alternatives: (json['alternatives'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
    );
  }
}

class ToolListSection extends NoteSection {
  final List<ToolItem> items;

  const ToolListSection({super.heading, required this.items}) : super(type: SectionType.toolList);

  @override
  Map<String, dynamic> toJson() => {
        'type': 'toolList',
        if (heading != null) 'heading': heading,
        'items': items.map((i) => i.toJson()).toList(),
      };
}

class NoteSourceMeta {
  final String url;
  final String platform;
  final String extractionStatus;
  final String? thumbnailUrl;

  const NoteSourceMeta({
    required this.url,
    required this.platform,
    required this.extractionStatus,
    this.thumbnailUrl,
  });

  Map<String, dynamic> toJson() => {
        'url': url,
        'platform': platform,
        'extractionStatus': extractionStatus,
        if (thumbnailUrl != null) 'thumbnailUrl': thumbnailUrl,
      };

  factory NoteSourceMeta.fromJson(Map<String, dynamic> json) {
    return NoteSourceMeta(
      url: json['url'] as String? ?? '',
      platform: json['platform'] as String? ?? 'Web',
      extractionStatus: json['extractionStatus'] as String? ?? 'completed',
      thumbnailUrl: json['thumbnailUrl'] as String?,
    );
  }
}

class NoteGenerationMeta {
  final String provider;
  final String model;
  final String generatedAt;

  const NoteGenerationMeta({
    required this.provider,
    required this.model,
    required this.generatedAt,
  });

  Map<String, dynamic> toJson() => {
        'provider': provider,
        'model': model,
        'generatedAt': generatedAt,
      };

  factory NoteGenerationMeta.fromJson(Map<String, dynamic> json) {
    return NoteGenerationMeta(
      provider: json['provider'] as String? ?? 'online',
      model: json['model'] as String? ?? 'gemini-2.5-flash',
      generatedAt: json['generatedAt'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}

class NoteSchema {
  final int schemaVersion;
  final String title;
  final NoteCategory category;
  final NoteLanguage language;
  final String summary;
  final List<NoteSection> sections;
  final List<String> entities;
  final List<String> links;
  final List<String> actionItems;
  final List<String> uncertainties;
  final NoteSourceMeta source;
  final NoteGenerationMeta generationMetadata;

  const NoteSchema({
    this.schemaVersion = 1,
    required this.title,
    required this.category,
    this.language = NoteLanguage.en,
    required this.summary,
    this.sections = const [],
    this.entities = const [],
    this.links = const [],
    this.actionItems = const [],
    this.uncertainties = const [],
    required this.source,
    required this.generationMetadata,
  });

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'title': title,
        'category': category.name,
        'language': language.code,
        'summary': summary,
        'sections': sections.map((s) => s.toJson()).toList(),
        'entities': entities,
        'links': links,
        'actionItems': actionItems,
        'uncertainties': uncertainties,
        'source': source.toJson(),
        'generationMetadata': generationMetadata.toJson(),
      };

  factory NoteSchema.fromJson(Map<String, dynamic> json) {
    // If summary is absent or empty, attempt recovery from description or first text section
    String summary = json['summary'] as String? ?? '';
    if (summary.trim().isEmpty) {
      if (json['description'] != null && (json['description'] as String).trim().isNotEmpty) {
        summary = (json['description'] as String).trim();
      }
    }

    return NoteSchema(
      schemaVersion: json['schemaVersion'] as int? ?? 1,
      title: (json['title'] as String?)?.trim() ?? '',
      category: NoteCategory.fromString(json['category'] as String?),
      language: NoteLanguage.fromString(json['language'] as String?),
      summary: summary,
      sections: (json['sections'] as List<dynamic>?)
              ?.whereType<Map<String, dynamic>>()
              .map(NoteSection.fromJson)
              .toList() ??
          const [],
      entities: (json['entities'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
      links: (json['links'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
      actionItems: (json['actionItems'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
      uncertainties: (json['uncertainties'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
      source: json['source'] != null && json['source'] is Map<String, dynamic>
          ? NoteSourceMeta.fromJson(json['source'] as Map<String, dynamic>)
          : const NoteSourceMeta(url: '', platform: 'Web', extractionStatus: 'not_extracted'),
      generationMetadata: json['generationMetadata'] != null && json['generationMetadata'] is Map<String, dynamic>
          ? NoteGenerationMeta.fromJson(json['generationMetadata'] as Map<String, dynamic>)
          : NoteGenerationMeta(
              provider: 'online',
              model: 'gemini-2.5-flash',
              generatedAt: DateTime.now().toIso8601String(),
            ),
    );
  }
}
