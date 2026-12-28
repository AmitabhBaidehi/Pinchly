import 'package:pinchly/domain/entities/note_schema.dart';

class SocialShareFormatter {
  const SocialShareFormatter();

  /// Formats a [NoteSchema] into a beautifully styled, emoji-rich, structured
  /// message perfect for WhatsApp, Telegram, Slack, or any text messenger.
  static String formatForShare(NoteSchema schema, {String? sourceUrl}) {
    final buffer = StringBuffer();

    // 1. Emoji Header by Category
    final headerEmoji = switch (schema.category) {
      NoteCategory.recipe => '🍳 *RECIPE:*',
      NoteCategory.travel => '✈️ *TRIP GUIDE:*',
      NoteCategory.tutorial => '📚 *TUTORIAL:*',
      NoteCategory.educational => '🎓 *EDUCATIONAL:*',
      NoteCategory.directory => '🛠️ *DIRECTORY / TOOLS:*',
      NoteCategory.productivity => '⚡ *PRODUCTIVITY:*',
      NoteCategory.business => '💼 *BUSINESS:*',
      NoteCategory.comparison => '⚖️ *COMPARISON:*',
      NoteCategory.general => '📌 *NOTE:*',
    };

    buffer.writeln('$headerEmoji *${schema.title.trim()}*\n');

    // 2. Summary
    if (schema.summary.trim().isNotEmpty) {
      buffer.writeln('📝 *Summary:*\n${schema.summary.trim()}\n');
    }

    // 3. Sections
    for (final section in schema.sections) {
      switch (section) {
        case RecipeSection s:
          final meta = <String>[];
          if (s.servings != null) meta.add('👥 Serves: ${s.servings}');
          if (s.prepTime != null) meta.add('⏱️ Prep: ${s.prepTime}');
          if (s.cookTime != null) meta.add('🔥 Cook: ${s.cookTime}');
          if (meta.isNotEmpty) {
            buffer.writeln(meta.join(' | '));
            buffer.writeln();
          }

          if (s.ingredients.isNotEmpty) {
            buffer.writeln('🛒 *Ingredients:*');
            for (final ing in s.ingredients) {
              final qty = ing.quantity != null ? '${ing.quantity} ' : '';
              final unit = ing.unit != null ? '${ing.unit} ' : '';
              final note = ing.note != null ? ' (${ing.note})' : '';
              buffer.writeln('• $qty$unit${ing.name}$note');
            }
            buffer.writeln();
          }

          if (s.steps.isNotEmpty) {
            buffer.writeln('👩‍🍳 *Instructions:*');
            for (var i = 0; i < s.steps.length; i++) {
              buffer.writeln('${i + 1}. ${s.steps[i]}');
            }
            buffer.writeln();
          }

          if (s.tips.isNotEmpty) {
            buffer.writeln('💡 *Chef Tips:*');
            for (final tip in s.tips) {
              buffer.writeln('• $tip');
            }
            buffer.writeln();
          }

        case ItinerarySection s:
          final meta = <String>[];
          if (s.bestTime != null) meta.add('🗓️ Best Time: ${s.bestTime}');
          if (s.budgetNote != null) meta.add('💰 Budget: ${s.budgetNote}');
          if (meta.isNotEmpty) {
            buffer.writeln(meta.join(' | '));
            buffer.writeln();
          }

          for (final day in s.days) {
            final dayTitle = day.title != null && day.title!.isNotEmpty ? ' - ${day.title}' : '';
            buffer.writeln('📍 *${day.label}$dayTitle*');
            for (final item in day.items) {
              final time = item.time != null ? '${item.time}: ' : '';
              final act = item.activity != null ? ' (${item.activity})' : '';
              final cost = item.costEstimate != null ? ' [${item.costEstimate}]' : '';
              buffer.writeln('  • $time${item.place}$act$cost');
            }
            buffer.writeln();
          }

          if (s.tips.isNotEmpty) {
            buffer.writeln('🎒 *Travel Tips:*');
            for (final tip in s.tips) {
              buffer.writeln('• $tip');
            }
            buffer.writeln();
          }

        case ToolListSection s:
          if (s.heading != null && s.heading!.isNotEmpty) {
            buffer.writeln('🛠️ *${s.heading}:*');
          } else {
            buffer.writeln('🛠️ *Recommended Tools:*');
          }
          for (final tool in s.items) {
            final pricing = tool.pricing.isNotEmpty && tool.pricing.toLowerCase() != 'unknown'
                ? ' [${tool.pricing.toUpperCase()}]'
                : '';
            final link = tool.url != null ? ' (${tool.url})' : '';
            buffer.writeln('• *${tool.name}*$pricing$link');
            if (tool.purpose.isNotEmpty) {
              buffer.writeln('  ${tool.purpose}');
            }
          }
          buffer.writeln();

        case NumberedStepsSection s:
          if (s.heading != null && s.heading!.isNotEmpty) {
            buffer.writeln('📋 *${s.heading}:*');
          }
          for (var i = 0; i < s.steps.length; i++) {
            buffer.writeln('${i + 1}. ${s.steps[i]}');
          }
          buffer.writeln();

        case BulletListSection s:
          if (s.heading != null && s.heading!.isNotEmpty) {
            buffer.writeln('✨ *${s.heading}:*');
          }
          for (final item in s.items) {
            buffer.writeln('• $item');
          }
          buffer.writeln();

        case TextSection s:
          if (s.heading != null && s.heading!.isNotEmpty) {
            buffer.writeln('*${s.heading}:*');
          }
          buffer.writeln('${s.text}\n');

        case CodeSection s:
          if (s.heading != null && s.heading!.isNotEmpty) {
            buffer.writeln('💻 *${s.heading}:*');
          }
          buffer.writeln('```\n${s.code}\n```\n');
      }
    }

    // 4. Action items
    if (schema.actionItems.isNotEmpty) {
      buffer.writeln('✅ *Key Action Items:*');
      for (final a in schema.actionItems) {
        buffer.writeln('□ $a');
      }
      buffer.writeln();
    }

    // 5. Source Reference footer
    final url = (sourceUrl != null && sourceUrl.isNotEmpty)
        ? sourceUrl
        : (schema.source.url.isNotEmpty ? schema.source.url : null);

    if (url != null) {
      buffer.writeln('🔗 *Original Video/Source:* $url');
    }

    buffer.writeln('⚡ _Organized with Pinchly_');

    return buffer.toString().trim();
  }
}
