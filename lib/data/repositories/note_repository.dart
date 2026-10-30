import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../core/result.dart';
import '../../domain/entities/extracted_content.dart';
import '../../domain/entities/note.dart';
import '../../domain/interfaces/i_note_repository.dart';
import '../db/app_database.dart';
import '../db/notes_table.dart';

class NoteRepository implements INoteRepository {
  final AppDatabase _db;
  static const _uuid = Uuid();

  NoteRepository(this._db);

  @override
  Future<Result<List<Note>>> getAllNotes() async {
    try {
      final query = _db.select(_db.notesTable)
        ..orderBy([(tbl) => OrderingTerm(expression: tbl.updatedAt, mode: OrderingMode.desc)]);
      final rows = await query.get();
      final notes = rows.map(noteFromRow).toList();
      return Result.success(notes);
    } catch (e) {
      return Result.failure('Failed to load notes: $e');
    }
  }

  @override
  Future<Result<Note>> getNoteById(String id) async {
    try {
      final query = _db.select(_db.notesTable)..where((tbl) => tbl.id.equals(id));
      final row = await query.getSingleOrNull();
      if (row == null) {
        return Result.failure('Note not found');
      }
      return Result.success(noteFromRow(row));
    } catch (e) {
      return Result.failure('Failed to find note: $e');
    }
  }

  @override
  Future<Result<void>> saveNote(
    Note note, {
    ExtractedContent? extractedContent,
    String? generatedMarkdown,
    String? generatedJson,
  }) async {
    try {
      final companion = NotesTableCompanion(
        id: Value(note.id),
        title: Value(note.title),
        category: Value(note.category),
        summary: Value(note.summary),
        contentJson: Value(note.contentJson),
        contentMarkdown: Value(note.contentMarkdown),
        sourceUrl: Value(note.sourceUrl),
        sourcePlatform: Value(note.sourcePlatform),
        extractionStatus: Value(note.extractionStatus),
        aiProvider: Value(note.aiProvider),
        createdAt: Value(note.createdAt.millisecondsSinceEpoch),
        updatedAt: Value(note.updatedAt.millisecondsSinceEpoch),
        isFavourite: Value(note.isFavourite),
        tagsJson: Value(jsonEncode(note.tags)),
      );

      await _db.transaction(() async {
        await _db.into(_db.notesTable).insertOnConflictUpdate(companion);

        final nowMs = DateTime.now().millisecondsSinceEpoch;

        if (extractedContent != null) {
          if (extractedContent.bodyText != null && extractedContent.bodyText!.isNotEmpty) {
            final origin = extractedContent.fieldOrigins['bodyText'] == ContentFieldOrigin.userProvided
                ? 'user_provided'
                : 'extracted';
            await _db.into(_db.sourceContentsTable).insert(
                  SourceContentsTableCompanion(
                    id: Value(_uuid.v4()),
                    noteId: Value(note.id),
                    contentType: const Value('body_text'),
                    contentText: Value(extractedContent.bodyText!),
                    language: Value(extractedContent.language ?? 'en'),
                    origin: Value(origin),
                    createdAt: Value(nowMs),
                  ),
                );
          }

          if (extractedContent.transcriptText != null && extractedContent.transcriptText!.isNotEmpty) {
            final origin = extractedContent.fieldOrigins['transcriptText'] == ContentFieldOrigin.userProvided
                ? 'user_provided'
                : 'extracted';
            await _db.into(_db.sourceContentsTable).insert(
                  SourceContentsTableCompanion(
                    id: Value(_uuid.v4()),
                    noteId: Value(note.id),
                    contentType: const Value('transcript'),
                    contentText: Value(extractedContent.transcriptText!),
                    language: Value(extractedContent.language ?? 'en'),
                    origin: Value(origin),
                    createdAt: Value(nowMs),
                  ),
                );
          }

          if (extractedContent.description != null && extractedContent.description!.isNotEmpty) {
            final origin = extractedContent.fieldOrigins['description'] == ContentFieldOrigin.userProvided
                ? 'user_provided'
                : 'extracted';
            await _db.into(_db.sourceContentsTable).insert(
                  SourceContentsTableCompanion(
                    id: Value(_uuid.v4()),
                    noteId: Value(note.id),
                    contentType: const Value('description'),
                    contentText: Value(extractedContent.description!),
                    language: Value(extractedContent.language ?? 'en'),
                    origin: Value(origin),
                    createdAt: Value(nowMs),
                  ),
                );
          }
        }

        if (generatedMarkdown != null && generatedMarkdown.isNotEmpty) {
          await _db.into(_db.sourceContentsTable).insert(
                SourceContentsTableCompanion(
                  id: Value(_uuid.v4()),
                  noteId: Value(note.id),
                  contentType: const Value('ai_markdown'),
                  contentText: Value(generatedMarkdown),
                  language: const Value('en'),
                  origin: const Value('ai_generated'),
                  createdAt: Value(nowMs),
                ),
              );
        }

        if (generatedJson != null && generatedJson.isNotEmpty) {
          await _db.into(_db.sourceContentsTable).insert(
                SourceContentsTableCompanion(
                  id: Value(_uuid.v4()),
                  noteId: Value(note.id),
                  contentType: const Value('ai_json'),
                  contentText: Value(generatedJson),
                  language: const Value('en'),
                  origin: const Value('ai_generated'),
                  createdAt: Value(nowMs),
                ),
              );
        }
      });

      return Result.success(null);
    } catch (e) {
      return Result.failure('Failed to save note: $e');
    }
  }

  @override
  Future<Result<void>> updateNote(Note note) async {
    return saveNote(note);
  }

  @override
  Future<Result<void>> deleteNote(String id) async {
    try {
      await (_db.delete(_db.notesTable)..where((tbl) => tbl.id.equals(id))).go();
      return Result.success(null);
    } catch (e) {
      return Result.failure('Failed to delete note: $e');
    }
  }

  @override
  Future<Result<Note?>> findNoteBySourceUrl(String normalizedUrl) async {
    try {
      final query = _db.select(_db.notesTable)..where((tbl) => tbl.sourceUrl.equals(normalizedUrl));
      final row = await query.getSingleOrNull();
      if (row == null) {
        return Result.success(null);
      }
      return Result.success(noteFromRow(row));
    } catch (e) {
      return Result.failure('Failed to search duplicate note: $e');
    }
  }

  @override
  Future<Result<List<Note>>> searchNotes(String query) async {
    try {
      final q = query.toLowerCase();
      final selectQuery = _db.select(_db.notesTable)
        ..where((tbl) => tbl.title.lower().like('%$q%') | tbl.summary.lower().like('%$q%') | tbl.contentMarkdown.lower().like('%$q%'))
        ..orderBy([(tbl) => OrderingTerm(expression: tbl.updatedAt, mode: OrderingMode.desc)]);
      final rows = await selectQuery.get();
      return Result.success(rows.map(noteFromRow).toList());
    } catch (e) {
      return Result.failure('Failed to search notes: $e');
    }
  }
}
