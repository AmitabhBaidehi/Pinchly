import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/application/ai/provider_router.dart';
import 'package:noteloom/application/usecases/generate_note_use_case.dart';
import 'package:noteloom/core/errors/error_messages.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/data/ai/offline_note_provider.dart';
import 'package:noteloom/domain/entities/content_classifier.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';
import 'package:noteloom/domain/entities/note_schema.dart';
import 'package:noteloom/domain/entities/processing_state.dart';
import 'package:noteloom/domain/interfaces/i_note_generation_provider.dart';
import 'package:noteloom/features/settings/presentation/controllers/settings_controller.dart';

class MockGenerationProvider implements INoteGenerationProvider {
  final bool shouldFail;
  final NoteSchema? schemaToReturn;

  MockGenerationProvider({this.shouldFail = false, this.schemaToReturn});

  @override
  Future<Result<NoteSchema>> generate(GenerationRequest request, {cancelToken}) async {
    if (shouldFail) {
      return Result.failure('Simulated generation error');
    }
    return Result.success(
      schemaToReturn ??
          NoteSchema(
            title: 'Mock Note',
            category: request.category,
            language: request.language,
            summary: 'Mock summary',
            source: NoteSourceMeta(
              url: request.content.sourceUrl,
              platform: 'Web',
              extractionStatus: 'full',
            ),
            generationMetadata: const NoteGenerationMeta(
              provider: 'online',
              model: 'gemini-2.5-flash',
              generatedAt: '2026-03-30',
            ),
          ),
    );
  }
}

void main() {
  const sampleContent = ExtractedContent(
    sourceUrl: 'https://example.com/flutter',
    canonicalUrl: 'https://example.com/flutter',
    platform: SourcePlatform.other,
    title: 'Flutter Tutorial Guide',
    status: ExtractionStatus.full,
    bodyText: 'Code tutorial about Flutter and Dart programming.',
  );

  group('GenerateNoteUseCase Gating and Execution', () {
    test('blocks generation if offline mode is active', () async {
      final mockProvider = MockGenerationProvider();
      final router = ProviderRouter(
        geminiProvider: mockProvider,
        groqProvider: mockProvider,
        offlineProvider: const OfflineNoteProvider(),
      );
      final useCase = GenerateNoteUseCase(
        router: router,
        classifier: const ContentClassifier(),
      );

      final res = await useCase.execute(
        params: const GenerateNoteParams(content: sampleContent),
        settings: const SettingsState(aiMode: AiProviderMode.offline),
        onStateChange: (_) {},
        onEnsureConsent: (_) async => true,
      );

      expect(res.isSuccess, isFalse);
      expect(res.error, equals(ErrorMessages.offlineModeBlocked));
    });

    test('blocks generation if consent is not granted', () async {
      final mockProvider = MockGenerationProvider();
      final router = ProviderRouter(
        geminiProvider: mockProvider,
        groqProvider: mockProvider,
        offlineProvider: const OfflineNoteProvider(),
      );
      final useCase = GenerateNoteUseCase(
        router: router,
        classifier: const ContentClassifier(),
      );

      final res = await useCase.execute(
        params: const GenerateNoteParams(content: sampleContent),
        settings: const SettingsState(
          aiMode: AiProviderMode.smartAuto,
          hasGeminiKey: true,
          hasGroqKey: true,
          geminiConsentGranted: false,
          groqConsentGranted: false,
        ),
        onStateChange: (_) {},
        onEnsureConsent: (_) async => false, // Consent declined
      );

      expect(res.isSuccess, isFalse);
      expect(res.error, equals(ErrorMessages.aiConsentRequired));
    });

    test('blocks generation if API key is not configured', () async {
      final mockProvider = MockGenerationProvider();
      final router = ProviderRouter(
        geminiProvider: mockProvider,
        groqProvider: mockProvider,
        offlineProvider: const OfflineNoteProvider(),
      );
      final useCase = GenerateNoteUseCase(
        router: router,
        classifier: const ContentClassifier(),
      );

      final res = await useCase.execute(
        params: const GenerateNoteParams(content: sampleContent),
        settings: const SettingsState(
          aiMode: AiProviderMode.gemini,
          hasGeminiKey: false,
          geminiConsentGranted: true,
        ),
        onStateChange: (_) {},
        onEnsureConsent: (_) async => true,
      );

      expect(res.isSuccess, isFalse);
      expect(res.error, equals(ErrorMessages.apiKeyMissing));
    });

    test('generates note successfully and classifies category', () async {
      final mockProvider = MockGenerationProvider();
      final router = ProviderRouter(
        geminiProvider: mockProvider,
        groqProvider: mockProvider,
        offlineProvider: const OfflineNoteProvider(),
      );
      final useCase = GenerateNoteUseCase(
        router: router,
        classifier: const ContentClassifier(),
      );

      final states = <ProcessingState>[];
      final res = await useCase.execute(
        params: const GenerateNoteParams(content: sampleContent),
        settings: const SettingsState(
          aiMode: AiProviderMode.smartAuto,
          hasGeminiKey: true,
          hasGroqKey: true,
          geminiConsentGranted: true,
          groqConsentGranted: true,
        ),
        onStateChange: states.add,
        onEnsureConsent: (_) async => true,
      );

      expect(res.isSuccess, isTrue);
      expect(states, contains(ProcessingState.generatingNote));
      expect(states, contains(ProcessingState.completed));
      expect(res.data!.usedProvider, isNotEmpty);
    });

    test('user category override always wins over heuristic classifier', () async {
      final mockProvider = MockGenerationProvider();
      final router = ProviderRouter(
        geminiProvider: mockProvider,
        groqProvider: mockProvider,
        offlineProvider: const OfflineNoteProvider(),
      );
      final useCase = GenerateNoteUseCase(
        router: router,
        classifier: const ContentClassifier(),
      );

      final res = await useCase.execute(
        params: const GenerateNoteParams(
          content: sampleContent,
          categoryOverride: NoteCategory.recipe,
        ),
        settings: const SettingsState(
          aiMode: AiProviderMode.smartAuto,
          hasGeminiKey: true,
          hasGroqKey: true,
          geminiConsentGranted: true,
          groqConsentGranted: true,
        ),
        onStateChange: (_) {},
        onEnsureConsent: (_) async => true,
      );

      expect(res.isSuccess, isTrue);
      expect(res.data!.schema.category, equals(NoteCategory.recipe));
    });
  });
}
