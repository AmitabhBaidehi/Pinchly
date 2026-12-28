import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/delete_confirm_dialog.dart';
import '../../../../core/widgets/note_card.dart';
import '../../../../domain/entities/note.dart';
import '../controllers/library_controller.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) {
        await ref.read(libraryControllerProvider.notifier).loadNotes();
      }
    });
  }

  Future<void> _confirmAndDelete(String noteId, String title) async {
    final confirmed = await DeleteConfirmDialog.show(context, title: title);
    if (confirmed && mounted) {
      await ref.read(libraryControllerProvider.notifier).deleteNote(noteId);
    }
  }

  List<Note> _filterNotes(List<Note> notes, String category) {
    if (category == 'All') return notes;
    final target = category.toLowerCase();
    return notes.where((n) {
      final cat = n.category.toLowerCase();
      if (target == 'recipes' || target == 'recipe') {
        return cat == 'recipe';
      }
      if (target == 'trips' || target == 'travel') {
        return cat == 'travel' || cat == 'trip';
      }
      if (target == 'tech & tools' || target == 'directory') {
        return cat == 'directory' || cat.contains('tech') || cat.contains('tool');
      }
      if (target == 'productivity') {
        return cat == 'productivity';
      }
      if (target == 'tutorials' || target == 'tutorial') {
        return cat == 'tutorial' || cat == 'educational';
      }
      if (target == 'other') {
        return cat != 'recipe' && cat != 'travel' && cat != 'trip';
      }
      return cat == target;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final state = ref.watch(libraryControllerProvider);
    final controller = ref.read(libraryControllerProvider.notifier);
    final filteredNotes = _filterNotes(state.notes, state.selectedCategory);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await context.push('/note/new');
          await ref.read(libraryControllerProvider.notifier).loadNotes();
        },
        tooltip: 'New note',
        child: const Icon(Icons.add),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: <Widget>[
            TextField(
              decoration: InputDecoration(
                hintText: 'Search notes by title or content...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: state.searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => controller.search(''),
                      )
                    : null,
              ),
              onChanged: controller.search,
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <String>[
                  'All',
                  'Recipes',
                  'Trips',
                  'Tech & Tools',
                  'Productivity',
                  'Tutorials',
                  'Other'
                ].map((category) {
                  final isSelected = state.selectedCategory == category;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: FilterChip(
                      selected: isSelected,
                      label: Text(category),
                      onSelected: (_) => controller.setCategory(category),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            if (state.isLoading)
              const Expanded(
                child: Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                ),
              )
            else if (filteredNotes.isEmpty)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        Icons.folder_open_outlined,
                        size: 64,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        state.searchQuery.isEmpty
                            ? (state.selectedCategory == 'All'
                                ? 'Your library is empty'
                                : 'No ${state.selectedCategory.toLowerCase()} notes found')
                            : 'No matching notes found',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        state.searchQuery.isEmpty
                            ? 'Saved and generated notes will appear here.'
                            : 'Try searching with different keywords.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: filteredNotes.length,
                  itemBuilder: (context, index) {
                    final note = filteredNotes[index];
                    return CoreNoteCard(
                      note: note,
                      onTap: () async {
                        await context.push('/note/${note.id}');
                        await ref.read(libraryControllerProvider.notifier).loadNotes();
                      },
                      onDelete: () => _confirmAndDelete(note.id, note.title),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
