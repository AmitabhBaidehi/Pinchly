import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:noteloom/application/prompt/prompt_builder.dart';
import 'package:noteloom/core/errors/error_messages.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/data/ai/api_key_store.dart';
import 'package:noteloom/domain/entities/note_schema.dart';
import 'package:noteloom/domain/entities/note_schema_validator.dart';
import 'package:noteloom/domain/interfaces/i_note_generation_provider.dart';

const String defaultGroqModel = 'llama-3.1-8b-instant';
const List<String> groqFallbackModels = [
  'llama-3.1-8b-instant',
  'llama-3.3-70b-versatile',
  'llama3-70b-8192',
  'llama3-8b-8192',
  'mixtral-8x7b-32768',
];
const int groqMaxSourceChars = 12000;

class GroqNoteProvider implements INoteGenerationProvider {
  GroqNoteProvider({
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
    final apiKey = await apiKeyStore.getGroqApiKey();
    if (apiKey == null || apiKey.trim().isEmpty) {
      return Result.failure(ErrorMessages.groqApiKeyMissing);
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
      maxSourceChars: groqMaxSourceChars,
      providerName: 'groq',
      modelId: request.modelId.isNotEmpty ? request.modelId : defaultGroqModel,
    );

    // Build candidate model list with automatic fallbacks
    final candidateModels = <String>[];
    final requested = request.modelId.trim();
    if (requested.isNotEmpty) {
      candidateModels.add(requested);
    }
    for (final m in groqFallbackModels) {
      if (!candidateModels.contains(m)) {
        candidateModels.add(m);
      }
    }

    Result<String>? lastAttempt1Result;
    String? workingModel;

    for (final candidate in candidateModels) {
      final res = await _callGroqApi(
        apiKey: apiKey,
        modelId: candidate,
        systemInstruction: systemInstruction,
        promptText: userPrompt,
        cancelToken: cancelToken,
      );

      // If model not found (404/400), seamlessly try next candidate model
      if (!res.isSuccess && res.error == ErrorMessages.groqModelNotFound) {
        lastAttempt1Result = res;
        continue;
      }

      lastAttempt1Result = res;
      workingModel = candidate;
      break;
    }

    // Dynamic Discovery Fallback: If all known models failed with 404, query live active models from Groq API
    if (workingModel == null && (lastAttempt1Result == null || lastAttempt1Result.error == ErrorMessages.groqModelNotFound)) {
      final discoveredModels = await _discoverAvailableModels(apiKey, cancelToken: cancelToken);
      for (final dynamicModel in discoveredModels) {
        if (candidateModels.contains(dynamicModel)) continue;
        final res = await _callGroqApi(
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
      return Result.failure(attempt1Result?.error ?? 'Groq request failed');
    }

    final activeModel = workingModel ?? defaultGroqModel;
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

    final attempt2Result = await _callGroqApi(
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
    const listUrl = 'https://api.groq.com/openai/v1/models';
    try {
      final response = await client.get<Map<String, dynamic>>(
        listUrl,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'Authorization': 'Bearer $apiKey',
          },
          responseType: ResponseType.json,
          validateStatus: (status) => true,
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final dataList = response.data!['data'] as List<dynamic>?;
        if (dataList != null) {
          final results = <String>[];
          for (final item in dataList) {
            if (item is Map<String, dynamic>) {
              final id = item['id'] as String? ?? '';
              final active = item['active'] as bool? ?? true;
              if (active && id.isNotEmpty) {
                // Prefer 8b or versatile models
                if (id.contains('8b') || id.contains('versatile')) {
                  results.insert(0, id);
                } else {
                  results.add(id);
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

  Future<Result<String>> _callGroqApi({
    required String apiKey,
    required String modelId,
    required String systemInstruction,
    required String promptText,
    CancelToken? cancelToken,
  }) async {
    const url = 'https://api.groq.com/openai/v1/chat/completions';

    final requestBody = {
      'model': modelId,
      'messages': [
        {
          'role': 'system',
          'content': systemInstruction,
        },
        {
          'role': 'user',
          'content': promptText,
        },
      ],
      'response_format': {
        'type': 'json_object',
      },
      'temperature': 0.2,
    };

    try {
      final response = await client.post<Map<String, dynamic>>(
        url,
        data: requestBody,
        cancelToken: cancelToken,
        options: Options(
          headers: {
            'Authorization': 'Bearer $apiKey',
            'Content-Type': 'application/json',
          },
          responseType: ResponseType.json,
          validateStatus: (status) => true,
        ),
      );

      final statusCode = response.statusCode ?? 0;

      if (statusCode == 200) {
        final data = response.data;
        if (data == null) {
          return Result.failure(ErrorMessages.emptyAiResponse);
        }

        final choices = data['choices'] as List<dynamic>?;
        if (choices == null || choices.isEmpty) {
          return Result.failure(ErrorMessages.emptyAiResponse);
        }

        final firstChoice = choices.first as Map<String, dynamic>;
        final message = firstChoice['message'] as Map<String, dynamic>?;
        final content = message?['content'] as String?;

        if (content == null || content.trim().isEmpty) {
          return Result.failure(ErrorMessages.emptyAiResponse);
        }

        return Result.success(content.trim());
      } else if (statusCode == 401 || statusCode == 403) {
        return Result.failure(ErrorMessages.groqInvalidApiKey);
      } else if (statusCode == 404 || statusCode == 400) {
        return Result.failure(ErrorMessages.groqModelNotFound);
      } else if (statusCode == 413) {
        return Result.failure(ErrorMessages.groqContentTooLarge);
      } else if (statusCode == 429) {
        final retryAfter = response.headers.value('retry-after');
        final suffix = retryAfter != null ? ' (Retry-After: ${retryAfter}s)' : '';
        return Result.failure('${ErrorMessages.groqQuotaExceeded}$suffix');
      } else if (statusCode >= 500) {
        return Result.failure(ErrorMessages.groqServerError);
      } else {
        return Result.failure('Groq API error (HTTP $statusCode)');
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        return Result.failure(ErrorMessages.timeout);
      }
      return Result.failure(ErrorMessages.networkUnavailable);
    } catch (e) {
      return Result.failure('Unexpected error communicating with Groq: $e');
    }
  }

  Result<NoteSchema> _tryParseAndValidate(String jsonText, GenerationRequest request) {
    try {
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
        provider: 'groq',
        model: request.modelId.isNotEmpty ? request.modelId : defaultGroqModel,
        generatedAt: DateTime.now().toIso8601String(),
      ),
    );
  }
}
