import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/data/db/app_database.dart';
import 'package:noteloom/data/repositories/note_repository.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';

void main() {
  late AppDatabase db;
  late NoteRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = NoteRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('Database opens with schemaVersion 2 and initializes tables/indexes', () async {
    expect(db.schemaVersion, 2);
    final allNotes = await repository.getAllNotes();
    expect(allNotes.isSuccess, isTrue);
    expect(allNotes.data, isEmpty);
  });

  test('NoteRepository CRUD operations and duplicate check', () async {
    final note = Note(
      id: 'test-uuid-1',
      title: 'Quick Pasta Recipe',
      category: 'Recipe',
      summary: 'Easy pasta under 15 minutes',
      contentJson: '{"steps":["boil water","cook pasta"]}',
      contentMarkdown: '# Quick Pasta\n- Step 1: Boil water',
      sourceUrl: 'https://youtube.com/watch?v=pasta',
      sourcePlatform: 'YouTube',
      extractionStatus: 'completed',
      aiProvider: 'gemini',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      isFavourite: true,
      tags: const <String>['cooking', 'quick'],
    );

    // Save note
    final saveResult = await repository.saveNote(note);
    expect(saveResult.isSuccess, isTrue);

    // Get note by id
    final getResult = await repository.getNoteById('test-uuid-1');
    expect(getResult.isSuccess, isTrue);
    expect(getResult.data?.title, 'Quick Pasta Recipe');
    expect(getResult.data?.isFavourite, isTrue);
    expect(getResult.data?.tags, contains('cooking'));

    // Check duplicate detection
    final dupResult = await repository.findNoteBySourceUrl('https://youtube.com/watch?v=pasta');
    expect(dupResult.isSuccess, isTrue);
    expect(dupResult.data?.id, 'test-uuid-1');

    // Verify saving with ExtractedContent creates source_contents rows
    const extracted = ExtractedContent(
      sourceUrl: 'https://youtube.com/watch?v=pasta',
      canonicalUrl: 'https://youtube.com/watch?v=pasta',
      platform: SourcePlatform.youtube,
      title: 'Quick Pasta Recipe',
      status: ExtractionStatus.full,
      description: 'Tasty homemade pasta tutorial',
      transcriptText: 'Boil water, add pasta, cook for 8 minutes',
      fieldOrigins: {
        'transcriptText': ContentFieldOrigin.extracted,
        'description': ContentFieldOrigin.userProvided,
      },
    );

    final saveWithExtracted = await repository.saveNote(
      note,
      extractedContent: extracted,
      generatedMarkdown: '# AI Markdown',
      generatedJson: '{"ai": true}',
    );
    expect(saveWithExtracted.isSuccess, isTrue);

    final sourceRows = await db.select(db.sourceContentsTable).get();
    expect(sourceRows.length, 4);
    expect(sourceRows.any((r) => r.contentType == 'transcript' && r.origin == 'extracted'), isTrue);
    expect(sourceRows.any((r) => r.contentType == 'description' && r.origin == 'user_provided'), isTrue);
    expect(sourceRows.any((r) => r.contentType == 'ai_markdown' && r.origin == 'ai_generated'), isTrue);
    expect(sourceRows.any((r) => r.contentType == 'ai_json' && r.origin == 'ai_generated'), isTrue);

    // Update note
    final updated = note.copyWith(title: 'Updated Pasta Recipe');
    final updateResult = await repository.updateNote(updated);
    expect(updateResult.isSuccess, isTrue);

    final getUpdated = await repository.getNoteById('test-uuid-1');
    expect(getUpdated.data?.title, 'Updated Pasta Recipe');

    // Search note
    final searchResult = await repository.searchNotes('Pasta');
    expect(searchResult.isSuccess, isTrue);
    expect(searchResult.data?.length, 1);

    // Delete note
    final delResult = await repository.deleteNote('test-uuid-1');
    expect(delResult.isSuccess, isTrue);

    final afterDel = await repository.getNoteById('test-uuid-1');
    expect(afterDel.isSuccess, isFalse);
  });
}
