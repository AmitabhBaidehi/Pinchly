import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pinchly/core/utils/social_share_formatter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../app/providers.dart';
import '../../../../core/theme/category_visuals.dart';
import '../../../../core/widgets/delete_confirm_dialog.dart';
import '../../../../core/widgets/note_cover_banner.dart';
import '../../../../domain/entities/note.dart';
import '../../../../domain/entities/note_schema.dart';
import '../../../library/presentation/controllers/library_controller.dart';

class NoteDetailScreen extends ConsumerStatefulWidget {
  final String noteId;

  const NoteDetailScreen({
    required this.noteId,
    super.key,
  });

  @override
  ConsumerState<NoteDetailScreen> createState() => _NoteDetailScreenState();
}

class _NoteDetailScreenState extends ConsumerState<NoteDetailScreen> {
  Note? _note;
  NoteSchema? _parsedSchema;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    unawaited(_loadNote());
  }

  Future<void> _loadNote() async {
    setState(() => _isLoading = true);
    final repo = ref.read(noteRepositoryProvider);
    final result = await repo.getNoteById(widget.noteId);

    if (!mounted) return;
    result.when(
      success: (note) {
        NoteSchema? schema;
        if (note.contentJson.isNotEmpty && note.contentJson != '{}') {
          try {
            final decoded = json.decode(note.contentJson) as Map<String, dynamic>;
            schema = NoteSchema.fromJson(decoded);
          } catch (_) {
            // fallback to plain markdown view
          }
        }

        setState(() {
          _note = note;
          _parsedSchema = schema;
          _isLoading = false;
        });
      },
      failure: (err) {
        setState(() {
          _errorMessage = err;
          _isLoading = false;
        });
      },
    );
  }

  Future<void> _toggleFavourite() async {
    if (_note == null) return;
    final updated = _note!.copyWith(isFavourite: !_note!.isFavourite);
    final repo = ref.read(noteRepositoryProvider);
    await repo.updateNote(updated);
    setState(() => _note = updated);
    await ref.read(libraryControllerProvider.notifier).loadNotes();
  }

  Future<void> _copyToClipboard() async {
    if (_note == null) return;
    String text;
    final schema = _parsedSchema;
    if (schema != null) {
      text = SocialShareFormatter.formatForShare(schema, sourceUrl: _note!.sourceUrl);
    } else {
      text = '${_note!.title}\n\n${_note!.contentMarkdown}\n\nSource: ${_note!.sourceUrl}\n⚡ Organized with Pinchly';
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Formatted note copied to clipboard!')),
      );
    }
  }

  Future<void> _shareNote() async {
    if (_note == null) return;
    String shareText;
    final schema = _parsedSchema;
    if (schema != null) {
      shareText = SocialShareFormatter.formatForShare(schema, sourceUrl: _note!.sourceUrl);
    } else {
      shareText = '${_note!.title}\n\n${_note!.contentMarkdown}\n\nSource: ${_note!.sourceUrl}\n⚡ Organized with Pinchly';
    }

    await SharePlus.instance.share(
      ShareParams(
        text: shareText,
        subject: _note!.title,
      ),
    );
  }

  Future<void> _deleteNote() async {
    if (_note == null) return;
    final confirmed = await DeleteConfirmDialog.show(context, title: _note!.title);
    if (confirmed && mounted) {
      final repo = ref.read(noteRepositoryProvider);
      await repo.deleteNote(_note!.id);
      await ref.read(libraryControllerProvider.notifier).loadNotes();
      if (mounted) {
        context.pop();
      }
    }
  }

  Future<void> _openSourceUrl() async {
    if (_note == null || _note!.sourceUrl.isEmpty) return;
    final uri = Uri.tryParse(_note!.sourceUrl);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Widget _buildStatusChip(String status, ThemeData theme) {
    Color chipColor;
    Color textColor;
    String label;
    IconData icon;

    switch (status) {
      case 'full':
        chipColor = Colors.green.shade100;
        textColor = Colors.green.shade900;
        label = 'Full Extraction';
        icon = Icons.check_circle;
        break;
      case 'partial':
        chipColor = Colors.orange.shade100;
        textColor = Colors.orange.shade900;
        label = 'Partial Extraction';
        icon = Icons.info;
        break;
      case 'metadataOnly':
        chipColor = Colors.amber.shade100;
        textColor = Colors.amber.shade900;
        label = 'Metadata Only';
        icon = Icons.tag;
        break;
      case 'loginRequired':
        chipColor = Colors.purple.shade100;
        textColor = Colors.purple.shade900;
        label = 'Login Required';
        icon = Icons.lock;
        break;
      case 'unavailable':
        chipColor = Colors.grey.shade300;
        textColor = Colors.black87;
        label = 'Unavailable';
        icon = Icons.block;
        break;
      case 'userProvided':
        chipColor = Colors.teal.shade100;
        textColor = Colors.teal.shade900;
        label = 'User Provided';
        icon = Icons.person;
        break;
      default:
        chipColor = theme.colorScheme.surfaceContainerHighest;
        textColor = theme.colorScheme.onSurfaceVariant;
        label = status;
        icon = Icons.bookmark_border;
    }

    return Chip(
      avatar: Icon(icon, size: 14, color: textColor),
      label: Text(label, style: TextStyle(color: textColor, fontSize: 12, fontWeight: FontWeight.bold)),
      backgroundColor: chipColor,
      side: BorderSide.none,
      padding: EdgeInsets.zero,
    );
  }

  String _getLimitationMessage(String status) {
    switch (status) {
      case 'partial':
        return 'Partial extraction: full transcript or JS content was inaccessible. Only available text was captured.';
      case 'metadataOnly':
        return 'Metadata only: video transcript or webpage body could not be extracted.';
      case 'loginRequired':
        return 'Content requires authentication. Pinchly never collects credentials or bypasses login walls.';
      case 'unavailable':
        return 'Content was deleted, private, or blocked by the source platform.';
      default:
        return 'Content has extraction limitations.';
    }
  }

  Widget _renderNativeSection(NoteSection section, ThemeData theme) {
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (section.heading != null && section.heading!.isNotEmpty) ...[
            Text(
              section.heading!,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
          ],
          switch (section) {
            TextSection s => SelectableText(s.text, style: theme.textTheme.bodyMedium),
            BulletListSection s => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: s.items
                    .map(
                      (item) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                            Expanded(child: SelectableText(item)),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            NumberedStepsSection s => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < s.steps.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${i + 1}. ', style: const TextStyle(fontWeight: FontWeight.bold)),
                          Expanded(child: SelectableText(s.steps[i])),
                        ],
                      ),
                    ),
                ],
              ),
            CodeSection s => Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade900,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          s.language,
                          style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.copy, size: 16, color: Colors.white),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: s.code));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Code copied to clipboard')),
                            );
                          },
                          tooltip: 'Copy Code',
                          constraints: const BoxConstraints(),
                          padding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      s.code,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        color: Colors.greenAccent,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            RecipeSection s => Container(
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: theme.brightness == Brightness.dark
                        ? Colors.white.withValues(alpha: 0.15)
                        : Colors.white,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: colorScheme.secondary.withValues(alpha: 0.12),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(18.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: colorScheme.secondary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.restaurant, color: colorScheme.secondary, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          s.heading ?? 'Recipe Details',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.secondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (s.servings != null || s.prepTime != null || s.cookTime != null) ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (s.servings != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.people_outline, size: 14),
                                  const SizedBox(width: 4),
                                  Text('Serves: ${s.servings}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          if (s.prepTime != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.timer_outlined, size: 14),
                                  const SizedBox(width: 4),
                                  Text('Prep: ${s.prepTime}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          if (s.cookTime != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.local_fire_department_outlined, size: 14),
                                  const SizedBox(width: 4),
                                  Text('Cook: ${s.cookTime}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (s.ingredients.isNotEmpty) ...[
                      Text(
                        'Ingredients Checklist',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      ...s.ingredients.map((ing) {
                        final qty = ing.quantity != null
                            ? '${ing.quantity} '
                            : '(quantity not given) ';
                        final unit = ing.unit != null ? '${ing.unit} ' : '';
                        final note = ing.note != null ? ' (${ing.note})' : '';
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4.0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.check_circle_outline,
                                size: 16,
                                color: colorScheme.secondary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SelectableText(
                                  '$qty$unit${ing.name}$note',
                                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 16),
                    ],
                    if (s.steps.isNotEmpty) ...[
                      Text(
                        'Preparation Steps',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < s.steps.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6.0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: colorScheme.secondary,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      color: colorScheme.onSecondary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: SelectableText(
                                  s.steps[i],
                                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ItinerarySection s => Container(
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: theme.brightness == Brightness.dark
                        ? Colors.white.withValues(alpha: 0.15)
                        : Colors.white,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7A5C99).withValues(alpha: 0.12),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(18.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF7A5C99).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.place, color: Color(0xFF7A5C99), size: 20),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          s.heading ?? 'Travel Itinerary',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF7A5C99),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (s.bestTime != null || s.budgetNote != null) ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (s.bestTime != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.calendar_month_outlined, size: 14),
                                  const SizedBox(width: 4),
                                  Text('Best Time: ${s.bestTime}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          if (s.budgetNote != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.payments_outlined, size: 14),
                                  const SizedBox(width: 4),
                                  Text('Budget: ${s.budgetNote}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    for (final day in s.days) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              day.title != null && day.title!.isNotEmpty ? '${day.label}: ${day.title}' : day.label,
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            for (final item in day.items)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4.0),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Padding(
                                      padding: EdgeInsets.only(top: 4.0),
                                      child: Icon(Icons.location_on, size: 14, color: Color(0xFF7A5C99)),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item.place,
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                ),
                                              ),
                                              if (item.costEstimate != null)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: colorScheme.tertiaryContainer,
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    item.costEstimate!,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: colorScheme.onTertiaryContainer,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          if (item.time != null || item.activity != null)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 2.0),
                                              child: Text(
                                                '${item.time != null ? "${item.time} • " : ""}${item.activity ?? ""}',
                                                style: theme.textTheme.bodySmall,
                                              ),
                                            ),
                                          if (item.notes != null)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 2.0),
                                              child: Text(
                                                item.notes!,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontStyle: FontStyle.italic,
                                                  color: colorScheme.onSurfaceVariant,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (s.tips.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text('Travel Tips', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      for (final tip in s.tips)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2.0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
                              Expanded(child: SelectableText(tip)),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ToolListSection s => Column(
                children: s.items.map((tool) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(tool.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                              ),
                              if (tool.pricing.isNotEmpty && tool.pricing.toLowerCase() != 'unknown')
                                Chip(
                                  label: Text('${tool.pricing}${tool.verified ? ' (Verified)' : ''}'),
                                  side: BorderSide.none,
                                  padding: EdgeInsets.zero,
                                ),
                            ],
                          ),
                          if (tool.purpose.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            SelectableText(tool.purpose, style: theme.textTheme.bodySmall),
                          ],
                          if (tool.url != null) ...[
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: () => _openUrl(tool.url!),
                              child: Text(
                                tool.url!,
                                style: TextStyle(color: colorScheme.primary, decoration: TextDecoration.underline, fontSize: 13),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
          },
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null || _note == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Text(
            _errorMessage ?? 'Note not found',
            style: theme.textTheme.bodyLarge,
          ),
        ),
      );
    }

    final note = _note!;
    final schema = _parsedSchema;

    return Scaffold(
      appBar: AppBar(
        title: Text(note.title),
        elevation: 0,
        actions: <Widget>[
          IconButton(
            icon: Icon(
              note.isFavourite ? Icons.favorite : Icons.favorite_border,
              color: note.isFavourite ? colorScheme.error : null,
            ),
            onPressed: _toggleFavourite,
            tooltip: 'Favourite',
          ),
          IconButton(
            icon: const Icon(Icons.copy),
            onPressed: _copyToClipboard,
            tooltip: 'Copy',
          ),
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: _shareNote,
            tooltip: 'Share',
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              await context.push('/note/${note.id}/edit');
              unawaited(_loadNote());
            },
            tooltip: 'Edit',
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _deleteNote,
            tooltip: 'Delete',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Beautiful High-Res Cover Banner / Thumbnail
            NoteCoverBanner(
              imageUrl: schema?.source.thumbnailUrl,
              category: note.category,
              height: 200,
              borderRadius: 18,
            ),
            const SizedBox(height: 16),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  Chip(
                    avatar: Icon(CategoryVisuals.getIcon(note.category), size: 16),
                    label: Text(note.category),
                    backgroundColor: colorScheme.secondaryContainer,
                    labelStyle: TextStyle(color: colorScheme.onSecondaryContainer, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      note.sourcePlatform,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildStatusChip(note.extractionStatus, theme),
                ],
              ),
            ),
            if (note.extractionStatus == 'partial' ||
                note.extractionStatus == 'metadataOnly' ||
                note.extractionStatus == 'loginRequired' ||
                note.extractionStatus == 'unavailable') ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade300),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 18, color: Colors.amber.shade900),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _getLimitationMessage(note.extractionStatus),
                        style: TextStyle(
                          color: Colors.amber.shade900,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (note.sourceUrl.isNotEmpty) ...[
              InkWell(
                onTap: _openSourceUrl,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.link, size: 18, color: colorScheme.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          note.sourceUrl,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.primary,
                            decoration: TextDecoration.underline,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 24),
            ],

            if (schema != null) ...[
              // Native Schema Rendering
              if (schema.summary.isNotEmpty) ...[
                Text(
                  'Summary',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                SelectableText(schema.summary, style: theme.textTheme.bodyLarge),
                const Divider(height: 24),
              ],
              for (final section in schema.sections) _renderNativeSection(section, theme),
              if (schema.uncertainties.isNotEmpty) ...[
                // Only show uncertainties if there is actionable, critical missing info
                Builder(
                  builder: (context) {
                    final meaningfulUncertainties = schema.uncertainties.where((u) {
                      final lower = u.toLowerCase();
                      return !lower.contains('not provided') &&
                          !lower.contains('not specified') &&
                          !lower.contains('pricing not') &&
                          !lower.contains('url not') &&
                          !lower.contains('unknown');
                    }).toList();

                    if (meaningfulUncertainties.isEmpty) return const SizedBox.shrink();

                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.warning_amber, size: 18, color: Colors.orange.shade900),
                              const SizedBox(width: 8),
                              Text(
                                'Important Notes',
                                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange.shade900),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          for (final u in meaningfulUncertainties)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2.0),
                              child: SelectableText('• $u', style: TextStyle(color: Colors.orange.shade900, fontSize: 13)),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
              const Divider(height: 24),
              Text(
                'Generated by AI (${note.aiProvider != 'none' ? note.aiProvider : schema.generationMetadata.provider}: ${schema.generationMetadata.model}) on ${schema.generationMetadata.generatedAt}',
                style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.outline),
              ),
            ] else ...[
              // Fallback / legacy Markdown Rendering
              if (note.summary.isNotEmpty) ...[
                Text(
                  'Summary',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  note.summary,
                  style: theme.textTheme.bodyLarge,
                ),
                const Divider(height: 24),
              ],
              Text(
                'Content',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              SelectableText(
                note.contentMarkdown.isNotEmpty
                    ? note.contentMarkdown
                    : (note.summary.isNotEmpty ? note.summary : 'No content available.'),
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
