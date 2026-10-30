import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/delete_confirm_dialog.dart';
import '../../../../core/widgets/note_card.dart';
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final state = ref.watch(libraryControllerProvider);
    final controller = ref.read(libraryControllerProvider.notifier);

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
            else if (state.notes.isEmpty)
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
                            ? 'Your library is empty'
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
                  itemCount: state.notes.length,
                  itemBuilder: (context, index) {
                    final note = state.notes[index];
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
