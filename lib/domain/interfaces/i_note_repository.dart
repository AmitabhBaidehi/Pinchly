import '../entities/extracted_content.dart';
import '../entities/note.dart';
import '../../core/result.dart';

abstract class INoteRepository {
  Future<Result<List<Note>>> getAllNotes();
  Future<Result<Note>> getNoteById(String id);
  Future<Result<void>> saveNote(
    Note note, {
    ExtractedContent? extractedContent,
    String? generatedMarkdown,
    String? generatedJson,
  });
  Future<Result<void>> updateNote(Note note);
  Future<Result<void>> deleteNote(String id);
  Future<Result<Note?>> findNoteBySourceUrl(String normalizedUrl);
  Future<Result<List<Note>>> searchNotes(String query);
}
