import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/features/settings/presentation/controllers/settings_controller.dart';
import 'package:noteloom/features/settings/presentation/screens/settings_screen.dart';

class _MockSettingsNotifier extends SettingsNotifier {
  final SettingsState _state;
  _MockSettingsNotifier(this._state);

  @override
  SettingsState build() => _state;
}

void main() {
  testWidgets('SettingsScreen displays both Gemini and Groq sections with obscured fields and without showing keys', (tester) async {
    const state = SettingsState(
      aiMode: AiProviderMode.smartAuto,
      hasGeminiKey: true,
      hasGroqKey: false,
      geminiModelId: 'gemini-2.5-flash',
      groqModelId: 'llama-3.3-70b-versatile',
      geminiConsentGranted: true,
      groqConsentGranted: false,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(() => _MockSettingsNotifier(state)),
        ],
        child: const MaterialApp(
          home: SettingsScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify Provider Mode selector
    expect(find.text('AI Provider Mode'), findsOneWidget);
    expect(find.text('Smart Auto (Recommended)'), findsOneWidget);

    // Verify Gemini section
    expect(find.text('Google Gemini API'), findsOneWidget);
    expect(find.text('Enter Gemini API Key'), findsOneWidget);

    // Scroll down the ListView to reveal Groq section
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();

    // Verify Groq section
    expect(find.text('Groq API Configuration'), findsOneWidget);
    expect(find.text('Enter Groq API Key'), findsOneWidget);

    // Verify both TextField widgets have obscureText = true by default
    final textFields = tester.widgetList<TextField>(find.byType(TextField)).toList();
    final keyFields = textFields.where((tf) => tf.obscureText == true).toList();
    expect(keyFields.length, greaterThanOrEqualTo(2)); // Both Gemini and Groq keys obscured

    // Ensure no raw secret key text is rendered anywhere in widget tree
    expect(find.textContaining('sk-'), findsNothing);
    expect(find.textContaining('AIza'), findsNothing);
  });
}
