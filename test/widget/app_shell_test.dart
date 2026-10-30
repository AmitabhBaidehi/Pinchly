import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/app/app.dart';

void main() {
  testWidgets('App shell renders 3 tabs and switches between them',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: NoteLoomApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Verify initial Home tab is displayed
    expect(find.text('NoteLoom'), findsWidgets);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Tap on Library tab
    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Verify Library screen title is shown in the AppBar
    expect(find.widgetWithText(AppBar, 'Library'), findsOneWidget);

    // Tap on Settings tab
    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Verify Settings screen title is shown in the AppBar
    expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);

    // Tap back to Home
    await tester.tap(find.text('Home'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.widgetWithText(AppBar, 'NoteLoom'), findsOneWidget);
  });
}
