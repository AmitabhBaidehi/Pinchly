import 'package:dio/dio.dart';
import 'package:noteloom/core/errors/error_messages.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/domain/entities/note_schema.dart';
import 'package:noteloom/domain/interfaces/i_note_generation_provider.dart';
import 'package:noteloom/features/settings/presentation/controllers/settings_controller.dart';

const int smartAutoLengthThreshold = 10000; // chars

class ProviderRouteDecision {
  final String providerName; // 'gemini' | 'groq'
  final bool isFallback;
  final String? fallbackReason;

  const ProviderRouteDecision({
    required this.providerName,
    this.isFallback = false,
    this.fallbackReason,
  });
}

class RouterExecutionResult {
  final Result<NoteSchema> result;
  final ProviderRouteDecision decision;

  const RouterExecutionResult({
    required this.result,
    required this.decision,
  });
}

class ProviderRouter {
  final INoteGenerationProvider geminiProvider;
  final INoteGenerationProvider groqProvider;
  final INoteGenerationProvider offlineProvider;

  const ProviderRouter({
    required this.geminiProvider,
    required this.groqProvider,
    required this.offlineProvider,
  });

  /// Decides which provider to execute first according to mode and text length.
  String pickPrimaryProvider({
    required AiProviderMode mode,
    required int contentLength,
  }) {
    switch (mode) {
      case AiProviderMode.gemini:
        return 'gemini';
      case AiProviderMode.groq:
        return 'groq';
      case AiProviderMode.smartAuto:
        return contentLength <= smartAutoLengthThreshold ? 'groq' : 'gemini';
      case AiProviderMode.offline:
        return 'offline';
    }
  }

  /// Calculates content length from extracted content fields.
  static int calculateSourceLength(GenerationRequest request) {
    var length = request.content.title.length;
    if (request.content.description != null) {
      length += request.content.description!.length;
    }
    if (request.content.transcriptText != null) {
      length += request.content.transcriptText!.length;
    } else if (request.content.bodyText != null) {
      length += request.content.bodyText!.length;
    }
    if (request.userNotes != null) {
      length += request.userNotes!.length;
    }
    return length;
  }

  /// Checks if a provider has both API key configured and consent granted.
  bool isProviderConfiguredAndConsented(String provider, SettingsState settings) {
    if (provider == 'gemini') {
      return settings.hasGeminiKey && settings.geminiConsentGranted;
    } else if (provider == 'groq') {
      return settings.hasGroqKey && settings.groqConsentGranted;
    }
    return false;
  }

  /// Executes generation using the router rules.
  /// If [onProviderSelected] is provided, it is invoked with the decided provider
  /// (and whether fallback happened) BEFORE executing against that provider.
  Future<RouterExecutionResult> execute({
    required GenerationRequest request,
    required SettingsState settings,
    required Future<bool> Function(String provider) onEnsureConsent,
    void Function(ProviderRouteDecision decision)? onProviderSelected,
    CancelToken? cancelToken,
  }) async {
    // 1. Offline Mode check
    if (settings.aiMode == AiProviderMode.offline) {
      final res = await offlineProvider.generate(request, cancelToken: cancelToken);
      const dec = ProviderRouteDecision(providerName: 'offline');
      return RouterExecutionResult(result: res, decision: dec);
    }

    final totalLength = calculateSourceLength(request);
    var primary = pickPrimaryProvider(mode: settings.aiMode, contentLength: totalLength);

    // In smartAuto mode, if preferred primary is not configured/consented, but secondary is, flip to secondary
    if (settings.aiMode == AiProviderMode.smartAuto) {
      if (!settings.hasGroqKey && settings.hasGeminiKey) {
        primary = 'gemini';
      } else if (!settings.hasGeminiKey && settings.hasGroqKey) {
        primary = 'groq';
      }
    }

    // Check key for primary
    final hasPrimaryKey = primary == 'gemini' ? settings.hasGeminiKey : settings.hasGroqKey;
    if (!hasPrimaryKey) {
      final missingMsg = primary == 'gemini' ? ErrorMessages.apiKeyMissing : ErrorMessages.groqApiKeyMissing;
      return RouterExecutionResult(
        result: Result.failure(missingMsg),
        decision: ProviderRouteDecision(providerName: primary),
      );
    }

    // Check consent for primary
    final primaryConsented = primary == 'gemini' ? settings.geminiConsentGranted : settings.groqConsentGranted;
    if (!primaryConsented) {
      final granted = await onEnsureConsent(primary);
      if (!granted) {
        return RouterExecutionResult(
          result: Result.failure(ErrorMessages.aiConsentRequired),
          decision: ProviderRouteDecision(providerName: primary),
        );
      }
    }

    final primaryDecision = ProviderRouteDecision(providerName: primary);
    onProviderSelected?.call(primaryDecision);

    final primaryReq = GenerationRequest(
      content: request.content,
      category: request.category,
      language: request.language,
      userNotes: request.userNotes,
      modelId: primary == 'gemini' ? settings.geminiModelId : settings.groqModelId,
    );

    final primaryProvider = primary == 'gemini' ? geminiProvider : groqProvider;
    final primaryResult = await primaryProvider.generate(primaryReq, cancelToken: cancelToken);

    if (primaryResult.isSuccess) {
      return RouterExecutionResult(result: primaryResult, decision: primaryDecision);
    }

    // If cancelled, stop immediately
    if (cancelToken?.isCancelled ?? false) {
      return RouterExecutionResult(result: primaryResult, decision: primaryDecision);
    }

    // Check whether fallback should be attempted:
    // Only in smartAuto mode, and ONLY fallback to the other provider if not already used.
    if (settings.aiMode != AiProviderMode.smartAuto) {
      // Single-provider modes NEVER fall back silently
      return RouterExecutionResult(result: primaryResult, decision: primaryDecision);
    }

    final secondary = primary == 'gemini' ? 'groq' : 'gemini';
    final hasSecondaryKey = secondary == 'gemini' ? settings.hasGeminiKey : settings.hasGroqKey;

    if (!hasSecondaryKey) {
      // Secondary not configured, return primary error
      return RouterExecutionResult(result: primaryResult, decision: primaryDecision);
    }

    // Require consent for secondary if not yet given
    final secondaryConsented = secondary == 'gemini' ? settings.geminiConsentGranted : settings.groqConsentGranted;
    if (!secondaryConsented) {
      final granted = await onEnsureConsent(secondary);
      if (!granted) {
        // User declined secondary consent -> return original primary error
        return RouterExecutionResult(result: primaryResult, decision: primaryDecision);
      }
    }

    final fallbackReason = primaryResult.error ?? 'Primary provider request failed';
    final fallbackDecision = ProviderRouteDecision(
      providerName: secondary,
      isFallback: true,
      fallbackReason: fallbackReason,
    );

    // Notify UI of fallback BEFORE making the call
    onProviderSelected?.call(fallbackDecision);

    final secondaryReq = GenerationRequest(
      content: request.content,
      category: request.category,
      language: request.language,
      userNotes: request.userNotes,
      modelId: secondary == 'gemini' ? settings.geminiModelId : settings.groqModelId,
    );

    final secondaryProvider = secondary == 'gemini' ? geminiProvider : groqProvider;
    final secondaryResult = await secondaryProvider.generate(secondaryReq, cancelToken: cancelToken);

    return RouterExecutionResult(
      result: secondaryResult,
      decision: fallbackDecision,
    );
  }
}
