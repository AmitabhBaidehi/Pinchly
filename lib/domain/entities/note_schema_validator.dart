import 'package:pinchly/core/result.dart';
import 'package:pinchly/core/utils/url_utils.dart';
import 'package:pinchly/domain/entities/note_schema.dart';

class NoteSchemaValidator {
  const NoteSchemaValidator();

  static String stripHtml(String text) {
    return text
        .replaceAll(RegExp(r'<script[^>]*>([\s\S]*?)</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<style[^>]*>([\s\S]*?)</style>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll(RegExp(r'&nbsp;'), ' ')
        .replaceAll(RegExp(r'&amp;'), '&')
        .replaceAll(RegExp(r'&lt;'), '<')
        .replaceAll(RegExp(r'&gt;'), '>')
        .replaceAll(RegExp(r'&quot;'), '"')
        .trim();
  }

  Result<NoteSchema> validateAndSanitize(NoteSchema schema) {
    final issues = <String>[];

    // 1. Title validation & limits
    var title = stripHtml(schema.title);
    if (title.isEmpty) {
      issues.add('title is required and cannot be empty');
    } else if (title.length > 120) {
      title = title.substring(0, 120);
    }

    // 2. Summary validation & limits
    var summary = stripHtml(schema.summary);
    if (summary.isEmpty) {
      // Lenient recovery: try to build summary from first text section if available
      if (schema.sections.isNotEmpty && schema.sections.first is TextSection) {
        summary = stripHtml((schema.sections.first as TextSection).text);
      }
      if (summary.isEmpty) {
        issues.add('summary is required');
      }
    }
    if (summary.length > 600) {
      summary = summary.substring(0, 600);
    }

    // 3. Sections limit (<= 30)
    var rawSections = schema.sections;
    if (rawSections.length > 30) {
      rawSections = rawSections.sublist(0, 30);
    }

    final sanitizedSections = <NoteSection>[];
    for (final section in rawSections) {
      final sanitized = _sanitizeSection(section, issues);
      if (sanitized != null) {
        sanitizedSections.add(sanitized);
      }
    }

    // 4. Links validation (http/https only)
    final sanitizedLinks = <String>[];
    for (final link in schema.links) {
      final clean = stripHtml(link);
      if (UrlUtils.isValidWebUrl(clean)) {
        sanitizedLinks.add(clean);
      }
    }

    // 5. Entities, action items, uncertainties
    final sanitizedEntities = schema.entities.map(stripHtml).where((e) => e.isNotEmpty).toList();
    final sanitizedActions = schema.actionItems.map(stripHtml).where((e) => e.isNotEmpty).toList();
    final sanitizedUncertainties = schema.uncertainties.map(stripHtml).where((e) => e.isNotEmpty).toList();

    if (issues.isNotEmpty) {
      return Result.failure(issues.join('; '));
    }

    final sanitizedSchema = NoteSchema(
      schemaVersion: schema.schemaVersion,
      title: title,
      category: schema.category,
      language: schema.language,
      summary: summary,
      sections: sanitizedSections,
      entities: sanitizedEntities,
      links: sanitizedLinks,
      actionItems: sanitizedActions,
      uncertainties: sanitizedUncertainties,
      source: schema.source,
      generationMetadata: schema.generationMetadata,
    );

    return Result.success(sanitizedSchema);
  }

  NoteSection? _sanitizeSection(NoteSection section, List<String> issues) {
    final heading = section.heading != null ? stripHtml(section.heading!) : null;

    switch (section) {
      case TextSection s:
        var text = stripHtml(s.text);
        if (text.length > 8000) text = text.substring(0, 8000);
        return TextSection(heading: heading, text: text);

      case BulletListSection s:
        final items = s.items.map(stripHtml).where((i) => i.isNotEmpty).toList();
        return BulletListSection(heading: heading, items: items);

      case NumberedStepsSection s:
        final steps = s.steps.map(stripHtml).where((step) => step.isNotEmpty).toList();
        return NumberedStepsSection(heading: heading, steps: steps);

      case CodeSection s:
        var code = s.code; // Preserve code formatting, but limit length
        if (code.length > 8000) code = code.substring(0, 8000);
        final lang = stripHtml(s.language);
        return CodeSection(
          heading: heading,
          code: code,
          language: lang.isEmpty ? 'plaintext' : lang,
          isOriginal: s.isOriginal,
        );

      case RecipeSection s:
        final sanitizedIngredients = <RecipeIngredient>[];
        for (final ing in s.ingredients) {
          final name = stripHtml(ing.name);
          if (name.isNotEmpty) {
            sanitizedIngredients.add(
              RecipeIngredient(
                name: name,
                quantity: ing.quantity != null ? stripHtml(ing.quantity!) : null,
                unit: ing.unit != null ? stripHtml(ing.unit!) : null,
                note: ing.note != null ? stripHtml(ing.note!) : null,
              ),
            );
          }
        }
        return RecipeSection(
          heading: heading,
          servings: s.servings != null ? stripHtml(s.servings!) : null,
          prepTime: s.prepTime != null ? stripHtml(s.prepTime!) : null,
          cookTime: s.cookTime != null ? stripHtml(s.cookTime!) : null,
          ingredients: sanitizedIngredients,
          equipment: s.equipment.map(stripHtml).where((e) => e.isNotEmpty).toList(),
          steps: s.steps.map(stripHtml).where((step) => step.isNotEmpty).toList(),
          tips: s.tips.map(stripHtml).where((t) => t.isNotEmpty).toList(),
          uncertainQuantities: s.uncertainQuantities.map(stripHtml).where((u) => u.isNotEmpty).toList(),
        );

      case ToolListSection s:
        final sanitizedTools = <ToolItem>[];
        for (final item in s.items) {
          final name = stripHtml(item.name);
          if (name.isEmpty) continue;

          // Pricing must be "unknown" unless verified is true
          String pricing = stripHtml(item.pricing).toLowerCase();
          if (!const ['free', 'paid', 'freemium', 'unknown'].contains(pricing)) {
            pricing = 'unknown';
          }
          if (!item.verified) {
            pricing = 'unknown';
          }

          String? url;
          if (item.url != null) {
            final cleanUrl = stripHtml(item.url!);
            if (UrlUtils.isValidWebUrl(cleanUrl)) {
              url = cleanUrl;
            }
          }

          sanitizedTools.add(
            ToolItem(
              name: name,
              url: url,
              purpose: stripHtml(item.purpose),
              features: item.features.map(stripHtml).where((f) => f.isNotEmpty).toList(),
              pricing: pricing,
              verified: item.verified,
              limitations: item.limitations != null ? stripHtml(item.limitations!) : null,
              alternatives: item.alternatives.map(stripHtml).where((a) => a.isNotEmpty).toList(),
            ),
          );
        }
        return ToolListSection(heading: heading, items: sanitizedTools);

      case ItinerarySection s:
        var rawDays = s.days;
        if (rawDays.length > 30) {
          rawDays = rawDays.sublist(0, 30);
        }
        final sanitizedDays = <ItineraryDay>[];
        for (final day in rawDays) {
          var rawItems = day.items;
          if (rawItems.length > 30) {
            rawItems = rawItems.sublist(0, 30);
          }
          final sanitizedItems = <ItineraryItem>[];
          for (final item in rawItems) {
            final place = stripHtml(item.place);
            if (place.isEmpty) continue;
            sanitizedItems.add(
              ItineraryItem(
                time: item.time != null ? stripHtml(item.time!) : null,
                place: place,
                activity: item.activity != null ? stripHtml(item.activity!) : null,
                costEstimate: item.costEstimate != null ? stripHtml(item.costEstimate!) : null,
                notes: item.notes != null ? stripHtml(item.notes!) : null,
              ),
            );
          }
          sanitizedDays.add(
            ItineraryDay(
              label: stripHtml(day.label),
              title: day.title != null ? stripHtml(day.title!) : null,
              items: sanitizedItems,
            ),
          );
        }
        return ItinerarySection(
          heading: heading,
          days: sanitizedDays,
          budgetNote: s.budgetNote != null ? stripHtml(s.budgetNote!) : null,
          bestTime: s.bestTime != null ? stripHtml(s.bestTime!) : null,
          tips: s.tips.map(stripHtml).where((t) => t.isNotEmpty).toList(),
        );
    }
  }
}
