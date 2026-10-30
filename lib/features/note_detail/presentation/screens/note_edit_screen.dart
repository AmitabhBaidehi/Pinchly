import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../../../app/providers.dart';
import '../../../../domain/entities/note.dart';
import '../../../library/presentation/controllers/library_controller.dart';

const List<String> kNoteCategories = <String>[
  'General',
  'Recipe',
  'Directory',
  'Tutorial',
  'Educational',
  'Comparison',
  'Travel',
  'Productivity',
  'Business',
];

IconData getCategoryIcon(String category) {
  switch (category) {
    case 'Recipe':
      return Icons.restaurant;
    case 'Directory':
      return Icons.apps;
    case 'Tutorial':
      return Icons.code;
    case 'Educational':
      return Icons.school;
    case 'Comparison':
      return Icons.compare_arrows;
    case 'Travel':
      return Icons.place;
    case 'Productivity':
      return Icons.bolt;
    case 'Business':
      return Icons.work;
    case 'General':
    default:
      return Icons.notes;
  }
}

class NoteEditScreen extends ConsumerStatefulWidget {
  final String? noteId;

  const NoteEditScreen({
    this.noteId,
    super.key,
  });

  @override
  ConsumerState<NoteEditScreen> createState() => _NoteEditScreenState();
}

class _NoteEditScreenState extends ConsumerState<NoteEditScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();
  final TextEditingController _tagInputController = TextEditingController();

  String _selectedCategory = 'General';
  String _sourceUrl = '';
  String _sourcePlatform = 'Manual';
  List<String> _tags = <String>[];
  bool _isLoading = false;
  bool _isSaving = false;
  bool _hasUnsavedChanges = false;
  Note? _existingNote;

  @override
  void initState() {
    super.initState();
    if (widget.noteId != null) {
      _loadNote();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _tagInputController.dispose();
    super.dispose();
  }

  Future<void> _loadNote() async {
    setState(() => _isLoading = true);
    final repo = ref.read(noteRepositoryProvider);
    final result = await repo.getNoteById(widget.noteId!);

    if (!mounted) return;
    result.when(
      success: (note) {
        _existingNote = note;
        _titleController.text = note.title;
        _bodyController.text = note.contentMarkdown;
        _selectedCategory = kNoteCategories.contains(note.category) ? note.category : 'General';
        _sourceUrl = note.sourceUrl;
        _sourcePlatform = note.sourcePlatform;
        _tags = List<String>.from(note.tags);
        setState(() => _isLoading = false);
      },
      failure: (_) {
        setState(() => _isLoading = false);
      },
    );
  }

  void _markDirty() {
    if (!_hasUnsavedChanges) {
      setState(() => _hasUnsavedChanges = true);
    }
  }

  void _addTag(String tag) {
    final clean = tag.trim();
    if (clean.isNotEmpty && !_tags.contains(clean)) {
      setState(() {
        _tags.add(clean);
        _hasUnsavedChanges = true;
      });
      _tagInputController.clear();
    }
  }

  void _removeTag(String tag) {
    setState(() {
      _tags.remove(tag);
      _hasUnsavedChanges = true;
    });
  }

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard Unsaved Changes?'),
        content: const Text('You have unsaved changes. Do you really want to discard them?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep Editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  Future<void> _saveNote() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a note title')),
      );
      return;
    }

    setState(() => _isSaving = true);
    final repo = ref.read(noteRepositoryProvider);
    final now = DateTime.now();

    final note = Note(
      id: _existingNote?.id ?? const Uuid().v4(),
      title: title,
      category: _selectedCategory,
      summary: _existingNote?.summary ?? '',
      contentJson: _existingNote?.contentJson ?? '{}',
      contentMarkdown: _bodyController.text.trim(),
      sourceUrl: _sourceUrl,
      sourcePlatform: _sourcePlatform,
      extractionStatus: _existingNote?.extractionStatus ?? 'manual',
      aiProvider: _existingNote?.aiProvider ?? 'none',
      createdAt: _existingNote?.createdAt ?? now,
      updatedAt: now,
      isFavourite: _existingNote?.isFavourite ?? false,
      tags: _tags,
    );

    final result = await repo.saveNote(note);
    if (!mounted) return;
    setState(() => _isSaving = false);

    result.when(
      success: (_) {
        ref.read(libraryControllerProvider.notifier).loadNotes();
        _hasUnsavedChanges = false;
        context.pop();
      },
      failure: (err) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save note: $err')),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isNew = widget.noteId == null;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          context.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isNew ? 'New Note' : 'Edit Note'),
          elevation: 0,
          actions: <Widget>[
            TextButton(
              onPressed: _isSaving ? null : _saveNote,
              child: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextField(
                controller: _titleController,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                decoration: const InputDecoration(
                  labelText: 'Title',
                  hintText: 'Note title',
                ),
                onChanged: (_) => _markDirty(),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                decoration: const InputDecoration(labelText: 'Category'),
                items: kNoteCategories.map((cat) {
                  return DropdownMenuItem<String>(
                    value: cat,
                    child: Row(
                      children: <Widget>[
                        Icon(getCategoryIcon(cat), size: 18),
                        const SizedBox(width: 8),
                        Text(cat),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _selectedCategory = val;
                      _hasUnsavedChanges = true;
                    });
                  }
                },
              ),
              if (_sourceUrl.isNotEmpty) ...[
                const SizedBox(height: 16),
                TextField(
                  readOnly: true,
                  enabled: false,
                  controller: TextEditingController(text: _sourceUrl),
                  decoration: const InputDecoration(
                    labelText: 'Original Source (Read-only)',
                    prefixIcon: Icon(Icons.link),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'Tags',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  ..._tags.map(
                    (tag) => Chip(
                      label: Text(tag),
                      onDeleted: () => _removeTag(tag),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _tagInputController,
                      decoration: const InputDecoration(
                        hintText: 'Add a tag (e.g. tutorial)',
                        isDense: true,
                      ),
                      onSubmitted: _addTag,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: () => _addTag(_tagInputController.text),
                    tooltip: 'Add tag',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _bodyController,
                maxLines: 12,
                decoration: const InputDecoration(
                  labelText: 'Body / Markdown Content',
                  alignLabelWithHint: true,
                ),
                onChanged: (_) => _markDirty(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
