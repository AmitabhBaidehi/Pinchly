import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pinchly/app/app.dart';
import 'package:pinchly/app/providers.dart';
import 'package:pinchly/app/router.dart';
import 'package:pinchly/data/db/app_database.dart';
import 'package:pinchly/data/repositories/note_repository.dart';
import 'package:pinchly/domain/entities/note.dart';
import 'package:pinchly/features/note_detail/presentation/screens/note_detail_screen.dart';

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
        child: PinchlyApp(router: createRouter()),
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

  testWidgets('HomeScreen category cards show counts and tapping navigates to Library with category filter',
      (WidgetTester tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = NoteRepository(db);

    final now = DateTime.now();
    await repo.saveNote(
      Note(
        id: 'recipe-1',
        title: 'Dal Tadka Recipe',
        category: 'Recipe',
        summary: 'Delicious dal recipe',
        contentJson: '{}',
        contentMarkdown: 'Dal steps',
        sourceUrl: 'https://youtube.com/dal',
        sourcePlatform: 'YouTube',
        extractionStatus: 'full',
        aiProvider: 'none',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await repo.saveNote(
      Note(
        id: 'travel-1',
        title: 'Goa 3 Day Trip',
        category: 'Travel',
        summary: 'Beach and cafes',
        contentJson: '{}',
        contentMarkdown: 'Goa itinerary',
        sourceUrl: 'https://youtube.com/goa',
        sourcePlatform: 'YouTube',
        extractionStatus: 'full',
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
        child: PinchlyApp(router: createRouter()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Home should show counts
    expect(find.byKey(const Key('home_recipes_card')), findsOneWidget);
    expect(find.byKey(const Key('home_trips_card')), findsOneWidget);
    expect(find.text('1 saved'), findsWidgets);

    // Tap Recipes card -> navigates to library with Recipes category selected
    await tester.tap(find.byKey(const Key('home_recipes_card')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Dal Tadka Recipe'), findsOneWidget);
    expect(find.text('Goa 3 Day Trip'), findsNothing);

    // Tap Trips chip in Library
    await tester.tap(find.text('Trips'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Goa 3 Day Trip'), findsOneWidget);
    expect(find.text('Dal Tadka Recipe'), findsNothing);

    await db.close();
  });
}
