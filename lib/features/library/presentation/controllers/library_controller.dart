import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/providers.dart';
import '../../../../domain/entities/note.dart';

class LibraryState {
  final List<Note> notes;
  final bool isLoading;
  final String? errorMessage;
  final String searchQuery;

  const LibraryState({
    this.notes = const <Note>[],
    this.isLoading = false,
    this.errorMessage,
    this.searchQuery = '',
  });

  LibraryState copyWith({
    List<Note>? notes,
    bool? isLoading,
    String? errorMessage,
    String? searchQuery,
  }) {
    return LibraryState(
      notes: notes ?? this.notes,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class LibraryController extends Notifier<LibraryState> {
  @override
  LibraryState build() {
    return const LibraryState();
  }

  Future<void> loadNotes() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final repo = ref.read(noteRepositoryProvider);
    final result = await repo.getAllNotes();

    result.when(
      success: (notes) {
        state = state.copyWith(notes: notes, isLoading: false);
      },
      failure: (error) {
        state = state.copyWith(errorMessage: error, isLoading: false);
      },
    );
  }

  Future<void> search(String query) async {
    state = state.copyWith(searchQuery: query, isLoading: true);
    final repo = ref.read(noteRepositoryProvider);
    if (query.trim().isEmpty) {
      await loadNotes();
      return;
    }

    final result = await repo.searchNotes(query);
    result.when(
      success: (notes) {
        state = state.copyWith(notes: notes, isLoading: false);
      },
      failure: (error) {
        state = state.copyWith(errorMessage: error, isLoading: false);
      },
    );
  }

  Future<void> deleteNote(String id) async {
    final repo = ref.read(noteRepositoryProvider);
    await repo.deleteNote(id);
    await loadNotes();
  }
}

final libraryControllerProvider =
    NotifierProvider<LibraryController, LibraryState>(LibraryController.new);
