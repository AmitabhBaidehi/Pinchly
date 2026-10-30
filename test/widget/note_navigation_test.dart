import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/app/app.dart';
import 'package:noteloom/app/providers.dart';
import 'package:noteloom/data/db/app_database.dart';
import 'package:noteloom/data/repositories/note_repository.dart';
import 'package:noteloom/domain/entities/note.dart';
import 'package:noteloom/features/note_detail/presentation/screens/note_detail_screen.dart';

void main() {
  testWidgets('Library tab loads notes and tapping a note navigates to NoteDetailScreen',
      (WidgetTester tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = NoteRepository(db);

    // Pre-seed a note
    final now = DateTime.now();
    await repo.saveNote(
      Note(
        id: 'widget-test-note-1',
        title: 'Flutter Architecture Guide',
        category: 'Tutorial',
        summary: 'Learn clean architecture in Flutter',
        contentJson: '{}',
        contentMarkdown: 'Full guide text here',
        sourceUrl: 'https://flutter.dev',
        sourcePlatform: 'Web',
        extractionStatus: 'completed',
        aiProvider: 'none',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          noteRepositoryProvider.overrideWithValue(repo),
        ],
        child: const NoteLoomApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Tap Library
    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Note card should be visible
    expect(find.text('Flutter Architecture Guide'), findsOneWidget);

    // Tap note card
    await tester.tap(find.text('Flutter Architecture Guide'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Should navigate to NoteDetailScreen showing the title and content
    expect(find.byType(NoteDetailScreen), findsOneWidget);
    expect(find.text('Flutter Architecture Guide'), findsWidgets);
    expect(find.text('Learn clean architecture in Flutter'), findsOneWidget);
    expect(find.text('Full guide text here'), findsOneWidget);

    await db.close();
  });
}
