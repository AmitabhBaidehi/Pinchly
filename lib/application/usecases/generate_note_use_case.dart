import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noteloom/application/ai/provider_router.dart';
import 'package:noteloom/core/errors/error_messages.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/data/ai/gemini_note_provider.dart';
import 'package:noteloom/data/ai/groq_note_provider.dart';
import 'package:noteloom/data/ai/offline_note_provider.dart';
import 'package:noteloom/data/extractors/dio_client_provider.dart';
import 'package:noteloom/domain/entities/content_classifier.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note_schema.dart';
import 'package:noteloom/domain/entities/processing_state.dart';
import 'package:noteloom/domain/interfaces/i_note_generation_provider.dart';
import 'package:noteloom/features/settings/presentation/controllers/settings_controller.dart';

class GenerateNoteParams {
  final ExtractedContent content;
  final NoteCategory? categoryOverride;
  final NoteLanguage? languageOverride;
  final String? userNotes;
  final bool consentGivenThisSession;

  const GenerateNoteParams({
    required this.content,
    this.categoryOverride,
    this.languageOverride,
    this.userNotes,
    this.consentGivenThisSession = false,
  });
}

class GenerateNoteResult {
  final NoteSchema schema;
  final String usedProvider; // 'gemini' | 'groq'
  final bool isFallback;
  final String? fallbackReason;

  const GenerateNoteResult({
    required this.schema,
    required this.usedProvider,
    this.isFallback = false,
    this.fallbackReason,
  });
}

class GenerateNoteUseCase {
  GenerateNoteUseCase({
    required this.router,
    required this.classifier,
  });

  final ProviderRouter router;
  final ContentClassifier classifier;

  Future<Result<GenerateNoteResult>> execute({
    required GenerateNoteParams params,
    required SettingsState settings,
    required void Function(ProcessingState state) onStateChange,
    required Future<bool> Function(String provider) onEnsureConsent,
    void Function(ProviderRouteDecision decision)? onProviderSelected,
    CancelToken? cancelToken,
  }) async {
    // 1. Check Offline Mode
    if (settings.aiMode == AiProviderMode.offline) {
      return Result.failure(ErrorMessages.offlineModeBlocked);
    }

    // 2. Classify Category (User override always wins)
    final NoteCategory category;
    if (params.categoryOverride != null) {
      category = params.categoryOverride!;
    } else {
      final classification = classifier.classifyHeuristic(
        title: params.content.title,
        description: params.content.description,
        bodyText: params.content.bodyText,
        transcriptText: params.content.transcriptText,
      );
      category = classification.category;
    }

    final language = params.languageOverride ?? NoteLanguage.fromString(settings.language);

    // 3. Update State to generatingNote
    onStateChange(ProcessingState.generatingNote);

    final request = GenerationRequest(
      content: params.content,
      category: category,
      language: language,
      userNotes: params.userNotes,
      modelId: '',
    );

    final routeResult = await router.execute(
      request: request,
      settings: settings,
      onEnsureConsent: (provider) async {
        if (params.consentGivenThisSession) return true;
        return onEnsureConsent(provider);
      },
      onProviderSelected: onProviderSelected,
      cancelToken: cancelToken,
    );

    if (routeResult.result.isSuccess) {
      onStateChange(ProcessingState.completed);
      return Result.success(
        GenerateNoteResult(
          schema: routeResult.result.data!,
          usedProvider: routeResult.decision.providerName,
          isFallback: routeResult.decision.isFallback,
          fallbackReason: routeResult.decision.fallbackReason,
        ),
      );
    } else {
      onStateChange(ProcessingState.failed);
      return Result.failure(routeResult.result.error ?? 'Generation failed');
    }
  }
}

final providerRouterProvider = Provider<ProviderRouter>((ref) {
  final dio = ref.watch(dioClientProvider);
  final keyStore = ref.watch(apiKeyStoreProvider);

  return ProviderRouter(
    geminiProvider: GeminiNoteProvider(client: dio, apiKeyStore: keyStore),
    groqProvider: GroqNoteProvider(client: dio, apiKeyStore: keyStore),
    offlineProvider: const OfflineNoteProvider(),
  );
});

final generateNoteUseCaseProvider = Provider<GenerateNoteUseCase>((ref) {
  final router = ref.watch(providerRouterProvider);

  return GenerateNoteUseCase(
    router: router,
    classifier: const ContentClassifier(),
  );
});
