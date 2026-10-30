import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/application/ai/provider_router.dart';
import 'package:noteloom/application/usecases/analyze_url_use_case.dart';
import 'package:noteloom/application/usecases/generate_note_use_case.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/data/ai/offline_note_provider.dart';
import 'package:noteloom/data/extractors/dio_client_provider.dart';
import 'package:noteloom/data/extractors/extractor_registry.dart';
import 'package:noteloom/data/extractors/manual_content_extractor.dart';
import 'package:noteloom/domain/entities/content_classifier.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';
import 'package:noteloom/domain/entities/note_schema.dart';
import 'package:noteloom/domain/interfaces/i_content_extractor.dart';
import 'package:noteloom/domain/interfaces/i_note_generation_provider.dart';
import 'package:noteloom/features/preview/presentation/screens/content_preview_screen.dart';
import 'package:noteloom/features/settings/presentation/controllers/settings_controller.dart';

class MockNoteGenerationProvider implements INoteGenerationProvider {
  bool wasCalled = false;
  NoteSchema? returnSchema;
  Result<NoteSchema>? overrideResult;

  @override
  Future<Result<NoteSchema>> generate(
    GenerationRequest request, {
    CancelToken? cancelToken,
  }) async {
    wasCalled = true;
    if (overrideResult != null) return overrideResult!;
    return Result.success(returnSchema ??
        const NoteSchema(
          schemaVersion: 1,
          title: 'Generated Note Title',
          category: NoteCategory.general,
          summary: 'Generated summary from AI.',
          sections: [],
          source: NoteSourceMeta(
            url: 'https://example.com/article',
            platform: 'other',
            extractionStatus: 'full',
          ),
          generationMetadata: NoteGenerationMeta(
            provider: 'online',
            model: 'gemini-2.5-flash',
            generatedAt: '2026-03-30T10:00:00Z',
          ),
        ));
  }
}

class StaticContentExtractor implements IContentExtractor {
  final ExtractedContent resultToReturn;

  const StaticContentExtractor(this.resultToReturn);

  @override
  bool canHandle(SourcePlatform platform, Uri uri) => true;

  @override
  Future<Result<ExtractedContent>> extract(Uri uri, {CancelToken? cancelToken}) async {
    return Result.success(resultToReturn);
  }
}

class _FakeSettingsNotifier extends SettingsNotifier {
  final SettingsState _initial;
  _FakeSettingsNotifier(this._initial);

  @override
  SettingsState build() => _initial;
}

void main() {
  testWidgets('Preview screen disables Generate Notes when no text available', (tester) async {
    const emptyContent = ExtractedContent(
      sourceUrl: 'https://example.com/empty',
      canonicalUrl: 'https://example.com/empty',
      platform: SourcePlatform.other,
      title: 'Empty Page',
      status: ExtractionStatus.metadataOnly,
    );

    final mockRegistry = ExtractorRegistry(
      youTubeExtractor: const StaticContentExtractor(emptyContent),
      socialMediaExtractor: const StaticContentExtractor(emptyContent),
      webPageExtractor: const StaticContentExtractor(emptyContent),
      manualExtractor: const ManualContentExtractor(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          extractorRegistryProvider.overrideWithValue(mockRegistry),
          analyzeUrlUseCaseProvider.overrideWithValue(AnalyzeUrlUseCase(registry: mockRegistry)),
          settingsProvider.overrideWith(() => _FakeSettingsNotifier(
                const SettingsState(
                  hasGeminiKey: true,
                  geminiConsentGranted: true,
                ),
              )),
        ],
        child: const MaterialApp(
          home: ContentPreviewScreen(
            initialUrl: 'https://example.com/empty',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final generateButtonFinder = find.widgetWithText(FilledButton, 'Paste text first to Generate Note');
    expect(generateButtonFinder, findsOneWidget);

    final button = tester.widget<FilledButton>(generateButtonFinder);
    expect(button.onPressed, isNull);
  });

  testWidgets('Generate button enables when content is present and shows consent dialog if consent not given', (tester) async {
    final mockProvider = MockNoteGenerationProvider();
    const contentWithBody = ExtractedContent(
      sourceUrl: 'https://example.com/article',
      canonicalUrl: 'https://example.com/article',
      platform: SourcePlatform.other,
      title: 'Article With Content',
      bodyText: 'This is body text ready for summarization.',
      status: ExtractionStatus.full,
    );

    final mockRegistry = ExtractorRegistry(
      youTubeExtractor: const StaticContentExtractor(contentWithBody),
      socialMediaExtractor: const StaticContentExtractor(contentWithBody),
      webPageExtractor: const StaticContentExtractor(contentWithBody),
      manualExtractor: const ManualContentExtractor(),
    );

    final router = ProviderRouter(
      geminiProvider: mockProvider,
      groqProvider: mockProvider,
      offlineProvider: const OfflineNoteProvider(),
    );

    final generateUseCase = GenerateNoteUseCase(
      router: router,
      classifier: const ContentClassifier(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          extractorRegistryProvider.overrideWithValue(mockRegistry),
          analyzeUrlUseCaseProvider.overrideWithValue(AnalyzeUrlUseCase(registry: mockRegistry)),
          generateNoteUseCaseProvider.overrideWithValue(generateUseCase),
          settingsProvider.overrideWith(() => _FakeSettingsNotifier(
                const SettingsState(
                  hasGeminiKey: true,
                  hasGroqKey: true,
                  geminiConsentGranted: false, // Consent not given
                  groqConsentGranted: false,
                ),
              )),
        ],
        child: const MaterialApp(
          home: ContentPreviewScreen(
            initialUrl: 'https://example.com/article',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Generate button should be enabled
    final generateButtonFinder = find.widgetWithText(FilledButton, 'Generate Note with AI');
    expect(generateButtonFinder, findsOneWidget);

    final button = tester.widget<FilledButton>(generateButtonFinder);
    expect(button.onPressed, isNotNull);

    // Scroll down to ensure button is visible and tap
    await tester.ensureVisible(generateButtonFinder);
    await tester.pumpAndSettle();
    await tester.tap(generateButtonFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Consent dialog should appear naming the provider
    expect(find.textContaining('Consent'), findsWidgets);
    expect(find.text('Allow Once'), findsOneWidget);
    expect(find.text('Always Allow'), findsOneWidget);

    // Tap Cancel in the dialog (it's inside an AlertDialog)
    final cancelInDialog = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(TextButton, 'Cancel'),
    );
    expect(cancelInDialog, findsOneWidget);
    await tester.tap(cancelInDialog);
    await tester.pumpAndSettle();

    // Verify mock provider was NOT called
    expect(mockProvider.wasCalled, isFalse);
  });

  testWidgets('Preview screen shows used-provider label and fallback notice when fallback occurs', (tester) async {
    final failingGroq = MockNoteGenerationProvider()..overrideResult = Result.failure('Groq quota 429');
    final successGemini = MockNoteGenerationProvider();

    const contentWithBody = ExtractedContent(
      sourceUrl: 'https://example.com/article',
      canonicalUrl: 'https://example.com/article',
      platform: SourcePlatform.other,
      title: 'Article With Content',
      bodyText: 'Short text for Groq.',
      status: ExtractionStatus.full,
    );

    final mockRegistry = ExtractorRegistry(
      youTubeExtractor: const StaticContentExtractor(contentWithBody),
      socialMediaExtractor: const StaticContentExtractor(contentWithBody),
      webPageExtractor: const StaticContentExtractor(contentWithBody),
      manualExtractor: const ManualContentExtractor(),
    );

    final router = ProviderRouter(
      geminiProvider: successGemini,
      groqProvider: failingGroq,
      offlineProvider: const OfflineNoteProvider(),
    );

    final generateUseCase = GenerateNoteUseCase(
      router: router,
      classifier: const ContentClassifier(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          extractorRegistryProvider.overrideWithValue(mockRegistry),
          analyzeUrlUseCaseProvider.overrideWithValue(AnalyzeUrlUseCase(registry: mockRegistry)),
          generateNoteUseCaseProvider.overrideWithValue(generateUseCase),
          settingsProvider.overrideWith(() => _FakeSettingsNotifier(
                const SettingsState(
                  aiMode: AiProviderMode.smartAuto,
                  hasGeminiKey: true,
                  hasGroqKey: true,
                  geminiConsentGranted: true,
                  groqConsentGranted: true,
                ),
              )),
        ],
        child: const MaterialApp(
          home: ContentPreviewScreen(
            initialUrl: 'https://example.com/article',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final generateButtonFinder = find.widgetWithText(FilledButton, 'Generate Note with AI');
    await tester.ensureVisible(generateButtonFinder);
    await tester.pumpAndSettle();
    await tester.tap(generateButtonFinder);
    await tester.pumpAndSettle();

    // Verify draft generated and fallback notice rendered
    expect(find.text('AI Generated Draft Ready'), findsOneWidget);
    expect(find.textContaining('Fallback occurred:'), findsOneWidget);
    expect(find.textContaining('USED: GEMINI'), findsOneWidget);
  });
}
