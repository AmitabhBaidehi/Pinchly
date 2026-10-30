import 'package:pinchly/domain/entities/note_schema.dart';

class NoteMarkdownRenderer {
  const NoteMarkdownRenderer();

  String render(NoteSchema schema) {
    final buffer = StringBuffer();

    // 1. Title
    buffer.writeln('# ${schema.title}\n');

    // 2. Metadata line
    buffer.writeln('**Category:** ${schema.category.displayName} | **Language:** ${schema.language.displayName}\n');

    // 3. Source & Extraction Status
    if (schema.source.url.isNotEmpty) {
      buffer.writeln('**Source:** [${schema.source.url}](${schema.source.url}) (${schema.source.platform})\n');
      buffer.writeln('**Extraction Status:** ${schema.source.extractionStatus}\n');
    }

    // 4. Summary
    if (schema.summary.isNotEmpty) {
      buffer.writeln('## Summary\n');
      buffer.writeln('${schema.summary}\n');
    }

    // 5. Sections
    for (final section in schema.sections) {
      if (section.heading != null && section.heading!.isNotEmpty) {
        buffer.writeln('### ${section.heading}\n');
      }

      switch (section) {
        case TextSection s:
          buffer.writeln('${s.text}\n');

        case BulletListSection s:
          for (final item in s.items) {
            buffer.writeln('- $item');
          }
          buffer.writeln();

        case NumberedStepsSection s:
          for (var i = 0; i < s.steps.length; i++) {
            buffer.writeln('${i + 1}. ${s.steps[i]}');
          }
          buffer.writeln();

        case CodeSection s:
          buffer.writeln('```${s.language}');
          buffer.writeln(s.code);
          buffer.writeln('```\n');

        case RecipeSection s:
          if (s.servings != null || s.prepTime != null || s.cookTime != null) {
            final parts = <String>[];
            if (s.servings != null) parts.add('Servings: ${s.servings}');
            if (s.prepTime != null) parts.add('Prep Time: ${s.prepTime}');
            if (s.cookTime != null) parts.add('Cook Time: ${s.cookTime}');
            buffer.writeln('_${parts.join(' | ')}_\n');
          }

          if (s.ingredients.isNotEmpty) {
            buffer.writeln('#### Ingredients\n');
            for (final ing in s.ingredients) {
              final qty = ing.quantity != null ? '${ing.quantity} ' : '';
              final unit = ing.unit != null ? '${ing.unit} ' : '';
              final note = ing.note != null ? ' (${ing.note})' : '';
              buffer.writeln('- $qty$unit${ing.name}$note');
            }
            buffer.writeln();
          }

          if (s.equipment.isNotEmpty) {
            buffer.writeln('#### Equipment Needed\n');
            for (final eq in s.equipment) {
              buffer.writeln('- $eq');
            }
            buffer.writeln();
          }

          if (s.steps.isNotEmpty) {
            buffer.writeln('#### Instructions\n');
            for (var i = 0; i < s.steps.length; i++) {
              buffer.writeln('${i + 1}. ${s.steps[i]}');
            }
            buffer.writeln();
          }

          if (s.tips.isNotEmpty) {
            buffer.writeln('#### Tips\n');
            for (final tip in s.tips) {
              buffer.writeln('- $tip');
            }
            buffer.writeln();
          }

        case ToolListSection s:
          for (final tool in s.items) {
            final link = tool.url != null ? ' [Website](${tool.url})' : '';
            buffer.writeln('#### ${tool.name}$link\n');
            if (tool.purpose.isNotEmpty) {
              buffer.writeln('**Purpose:** ${tool.purpose}\n');
            }
            buffer.writeln('**Pricing:** ${tool.pricing}${tool.verified ? ' (Verified)' : ' (Unverified)'}\n');
            if (tool.features.isNotEmpty) {
              buffer.writeln('Features:');
              for (final f in tool.features) {
                buffer.writeln('- $f');
              }
              buffer.writeln();
            }
            if (tool.limitations != null && tool.limitations!.isNotEmpty) {
              buffer.writeln('**Limitations:** ${tool.limitations}\n');
            }
            if (tool.alternatives.isNotEmpty) {
              buffer.writeln('**Alternatives:** ${tool.alternatives.join(", ")}\n');
            }
          }

        case ItinerarySection s:
          if (s.bestTime != null || s.budgetNote != null) {
            final parts = <String>[];
            if (s.bestTime != null) parts.add('Best Time: ${s.bestTime}');
            if (s.budgetNote != null) parts.add('Budget: ${s.budgetNote}');
            buffer.writeln('_${parts.join(' | ')}_\n');
          }

          for (final day in s.days) {
            final dayTitle = day.title != null && day.title!.isNotEmpty ? ': ${day.title}' : '';
            buffer.writeln('#### ${day.label}$dayTitle\n');
            for (final item in day.items) {
              final time = item.time != null ? '**${item.time}** - ' : '';
              final act = item.activity != null ? ' (${item.activity})' : '';
              final cost = item.costEstimate != null ? ' [Cost: ${item.costEstimate}]' : '';
              final notes = item.notes != null ? ' - ${item.notes}' : '';
              buffer.writeln('- $time${item.place}$act$cost$notes');
            }
            buffer.writeln();
          }

          if (s.tips.isNotEmpty) {
            buffer.writeln('#### Travel Tips\n');
            for (final tip in s.tips) {
              buffer.writeln('- $tip');
            }
            buffer.writeln();
          }
      }
    }

    // 6. Action Items
    if (schema.actionItems.isNotEmpty) {
      buffer.writeln('## Action Items\n');
      for (final action in schema.actionItems) {
        buffer.writeln('- [ ] $action');
      }
      buffer.writeln();
    }

    // 7. Entities / Tags
    if (schema.entities.isNotEmpty) {
      buffer.writeln('## Entities Mentioned\n');
      buffer.writeln(schema.entities.map((e) => '`$e`').join(' '));
      buffer.writeln('\n');
    }

    // 8. Useful Links
    if (schema.links.isNotEmpty) {
      buffer.writeln('## Relevant Links\n');
      for (final link in schema.links) {
        buffer.writeln('- [$link]($link)');
      }
      buffer.writeln();
    }

    // 9. Uncertainties & Disclaimers
    if (schema.uncertainties.isNotEmpty) {
      buffer.writeln('## Uncertainties & Missing Information\n');
      for (final u in schema.uncertainties) {
        buffer.writeln('> ⚠️ $u');
      }
      buffer.writeln();
    }

    // 10. Generation metadata
    buffer.writeln('---');
    buffer.writeln('_Generated by AI (${schema.generationMetadata.provider}: ${schema.generationMetadata.model}) on ${schema.generationMetadata.generatedAt}_');

    return buffer.toString().trim();
  }
}
