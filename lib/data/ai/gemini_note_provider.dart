import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:noteloom/application/prompt/prompt_builder.dart';
import 'package:noteloom/core/errors/error_messages.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/data/ai/api_key_store.dart';
import 'package:noteloom/domain/entities/note_schema.dart';
import 'package:noteloom/domain/entities/note_schema_validator.dart';
import 'package:noteloom/domain/interfaces/i_note_generation_provider.dart';

const String defaultGeminiModel = 'gemini-1.5-flash';
const List<String> geminiFallbackModels = [
  'gemini-1.5-flash',
  'gemini-1.5-flash-8b',
  'gemini-1.5-pro',
  'gemini-2.0-flash',
];

class GeminiNoteProvider implements INoteGenerationProvider {
  GeminiNoteProvider({
    required this.client,
    required this.apiKeyStore,
    this.promptBuilder = const PromptBuilder(),
    this.validator = const NoteSchemaValidator(),
  });

  final Dio client;
  final ApiKeyStore apiKeyStore;
  final PromptBuilder promptBuilder;
  final NoteSchemaValidator validator;

  @override
  Future<Result<NoteSchema>> generate(
    GenerationRequest request, {
    CancelToken? cancelToken,
  }) async {
    final apiKey = await apiKeyStore.getGeminiApiKey();
    if (apiKey == null || apiKey.trim().isEmpty) {
      return Result.failure(ErrorMessages.apiKeyMissing);
    }

    final systemInstruction = promptBuilder.buildSystemInstruction(
      category: request.category,
      language: request.language,
    );
    final userPrompt = promptBuilder.buildUserPrompt(
      content: request.content,
      category: request.category,
      language: request.language,
      userNotes: request.userNotes,
    );

    // Build candidate model list with automatic fallbacks
    final candidateModels = <String>[];
    final requested = request.modelId.trim();
    if (requested.isNotEmpty) {
      candidateModels.add(requested);
    }
    for (final m in geminiFallbackModels) {
      if (!candidateModels.contains(m)) {
        candidateModels.add(m);
      }
    }

    Result<String>? lastAttempt1Result;
    String? workingModel;

    for (final candidate in candidateModels) {
      final res = await _callGeminiApi(
        apiKey: apiKey,
        modelId: candidate,
        systemInstruction: systemInstruction,
        promptText: userPrompt,
        cancelToken: cancelToken,
      );

      // If model not found (404/400), seamlessly try next candidate model
      if (!res.isSuccess && res.error == ErrorMessages.modelNotFound) {
        lastAttempt1Result = res;
        continue;
      }

      lastAttempt1Result = res;
      workingModel = candidate;
      break;
    }

    // Dynamic Discovery Fallback: If all known models failed with 404, query live active models from API
    if (workingModel == null && (lastAttempt1Result == null || lastAttempt1Result.error == ErrorMessages.modelNotFound)) {
      final discoveredModels = await _discoverAvailableModels(apiKey, cancelToken: cancelToken);
      for (final dynamicModel in discoveredModels) {
        if (candidateModels.contains(dynamicModel)) continue;
        final res = await _callGeminiApi(
          apiKey: apiKey,
          modelId: dynamicModel,
          systemInstruction: systemInstruction,
          promptText: userPrompt,
          cancelToken: cancelToken,
        );

        if (res.isSuccess) {
          lastAttempt1Result = res;
          workingModel = dynamicModel;
          break;
        }
      }
    }

    final attempt1Result = lastAttempt1Result;
    if (attempt1Result == null || !attempt1Result.isSuccess) {
      return Result.failure(attempt1Result?.error ?? 'Gemini request failed');
    }

    final activeModel = workingModel ?? defaultGeminiModel;
    final rawJsonText = attempt1Result.data!;
    final parsedAttempt1 = _tryParseAndValidate(rawJsonText, request);
    if (parsedAttempt1.isSuccess) {
      return parsedAttempt1;
    }

    // Exactly ONE controlled retry only for malformed/invalid-schema output
    final retryPrompt = '''
$userPrompt

CRITICAL CORRECTION REQUIRED:
Your previous output was invalid JSON or violated schema constraints:
${parsedAttempt1.error}

Ensure all fields are strictly valid JSON matching NoteSchema v1 without any markdown formatting.
''';

    final attempt2Result = await _callGeminiApi(
      apiKey: apiKey,
      modelId: activeModel,
      systemInstruction: systemInstruction,
      promptText: retryPrompt,
      cancelToken: cancelToken,
    );

    if (attempt2Result.isSuccess) {
      final parsedAttempt2 = _tryParseAndValidate(attempt2Result.data!, request);
      if (parsedAttempt2.isSuccess) {
        return parsedAttempt2;
      }
    }

    // Still invalid -> plain-text fallback note instead of failing
    return Result.success(_buildPlainTextFallback(request, rawJsonText));
  }

  Future<List<String>> _discoverAvailableModels(String apiKey, {CancelToken? cancelToken}) async {
    const listUrl = 'https://generativelanguage.googleapis.com/v1beta/models';
    try {
      final response = await client.get<Map<String, dynamic>>(
        listUrl,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'x-goog-api-key': apiKey,
          },
          responseType: ResponseType.json,
          validateStatus: (status) => true,
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final modelsList = response.data!['models'] as List<dynamic>?;
        if (modelsList != null) {
          final results = <String>[];
          for (final item in modelsList) {
            if (item is Map<String, dynamic>) {
              final rawName = item['name'] as String? ?? '';
              final methods = item['supportedGenerationMethods'] as List<dynamic>? ?? [];
              final supportsGenerate = methods.contains('generateContent');
              if (supportsGenerate) {
                final cleanId = rawName.replaceFirst('models/', '');
                // Prefer flash models, followed by pro
                if (cleanId.contains('flash')) {
                  results.insert(0, cleanId);
                } else {
                  results.add(cleanId);
                }
              }
            }
          }
          return results;
        }
      }
    } catch (_) {
      // Dynamic discovery best-effort
    }
    return const [];
  }

  Future<Result<String>> _callGeminiApi({
    required String apiKey,
    required String modelId,
    required String systemInstruction,
    required String promptText,
    CancelToken? cancelToken,
  }) async {
    final url = 'https://generativelanguage.googleapis.com/v1beta/models/$modelId:generateContent';

    final requestBody = {
      'systemInstruction': {
        'parts': [
          {'text': systemInstruction}
        ]
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': promptText}
          ]
        }
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': 0.2,
      },
    };

    try {
      final response = await client.post<Map<String, dynamic>>(
        url,
        data: requestBody,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'x-goog-api-key': apiKey,
            'Content-Type': 'application/json',
          },
          responseType: ResponseType.json,
          validateStatus: (status) => true, // inspect all statuses
        ),
      );

      final statusCode = response.statusCode ?? 0;

      if (statusCode == 200) {
        final data = response.data;
        if (data == null) {
          return Result.failure(ErrorMessages.emptyAiResponse);
        }

        final candidates = data['candidates'] as List<dynamic>?;
        if (candidates == null || candidates.isEmpty) {
          final promptFeedback = data['promptFeedback'] as Map<String, dynamic>?;
          final blockReason = promptFeedback?['blockReason'];
          if (blockReason != null) {
            return Result.failure('${ErrorMessages.safetyBlocked} Reason: $blockReason');
          }
          return Result.failure(ErrorMessages.emptyAiResponse);
        }

        final firstCandidate = candidates.first as Map<String, dynamic>;
        final finishReason = firstCandidate['finishReason'] as String?;
        if (finishReason == 'SAFETY') {
          return Result.failure(ErrorMessages.safetyBlocked);
        }

        final contentObj = firstCandidate['content'] as Map<String, dynamic>?;
        final parts = contentObj?['parts'] as List<dynamic>?;
        if (parts == null || parts.isEmpty) {
          return Result.failure(ErrorMessages.emptyAiResponse);
        }

        final text = parts.first['text'] as String?;
        if (text == null || text.trim().isEmpty) {
          return Result.failure(ErrorMessages.emptyAiResponse);
        }

        return Result.success(text.trim());
      } else if (statusCode == 400 || statusCode == 401 || statusCode == 403) {
        return Result.failure(ErrorMessages.invalidApiKey);
      } else if (statusCode == 404) {
        return Result.failure(ErrorMessages.modelNotFound);
      } else if (statusCode == 429) {
        final retryAfter = response.headers.value('retry-after');
        final suffix = retryAfter != null ? ' (Retry-After: ${retryAfter}s)' : '';
        return Result.failure('${ErrorMessages.quotaExceeded}$suffix');
      } else if (statusCode >= 500) {
        return Result.failure(ErrorMessages.serverError);
      } else {
        return Result.failure('Gemini API error (HTTP $statusCode)');
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        return Result.failure(ErrorMessages.timeout);
      }
      return Result.failure(ErrorMessages.networkUnavailable);
    } catch (e) {
      return Result.failure('Unexpected error communicating with AI: $e');
    }
  }

  Result<NoteSchema> _tryParseAndValidate(String jsonText, GenerationRequest request) {
    try {
      // Strip potential ```json fences if model outputted them despite prompt
      var clean = jsonText.trim();
      if (clean.startsWith('```json')) {
        clean = clean.substring(7);
      } else if (clean.startsWith('```')) {
        clean = clean.substring(3);
      }
      if (clean.endsWith('```')) {
        clean = clean.substring(0, clean.length - 3);
      }
      clean = clean.trim();

      final decoded = json.decode(clean);
      if (decoded is! Map<String, dynamic>) {
        return Result.failure('Model response root is not a JSON object');
      }

      final schema = NoteSchema.fromJson(decoded);
      return validator.validateAndSanitize(schema);
    } catch (e) {
      return Result.failure('JSON parse error: $e');
    }
  }

  NoteSchema _buildPlainTextFallback(GenerationRequest request, String rawText) {
    return NoteSchema(
      schemaVersion: 1,
      title: request.content.title.isNotEmpty ? request.content.title : 'Generated Note',
      category: request.category,
      language: request.language,
      summary: 'Raw AI generation result. AI output could not be formatted into structured schema.',
      sections: [
        TextSection(
          heading: 'Unstructured Content',
          text: rawText.length > 8000 ? rawText.substring(0, 8000) : rawText,
        ),
      ],
      uncertainties: const ['AI output could not be structured; raw output preserved.'],
      source: NoteSourceMeta(
        url: request.content.canonicalUrl.isNotEmpty
            ? request.content.canonicalUrl
            : request.content.sourceUrl,
        platform: request.content.platform.name,
        extractionStatus: request.content.status.name,
      ),
      generationMetadata: NoteGenerationMeta(
        provider: 'online',
        model: request.modelId,
        generatedAt: DateTime.now().toIso8601String(),
      ),
    );
  }
}
