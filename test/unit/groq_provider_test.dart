import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/core/errors/error_messages.dart';
import 'package:noteloom/data/ai/api_key_store.dart';
import 'package:noteloom/data/ai/groq_note_provider.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';
import 'package:noteloom/domain/entities/note_schema.dart';
import 'package:noteloom/domain/interfaces/i_note_generation_provider.dart';

class InMemoryApiKeyStore extends ApiKeyStore {
  String? _geminiKey;
  String? _groqKey;

  InMemoryApiKeyStore({String? geminiKey, String? groqKey}) {
    _geminiKey = geminiKey;
    _groqKey = groqKey;
  }

  @override
  Future<String?> getGeminiApiKey() async => _geminiKey;

  @override
  Future<void> setGeminiApiKey(String key) async => _geminiKey = key;

  @override
  Future<void> deleteGeminiApiKey() async => _geminiKey = null;

  @override
  Future<bool> hasGeminiApiKey() async => _geminiKey != null && _geminiKey!.isNotEmpty;

  @override
  Future<String?> getGroqApiKey() async => _groqKey;

  @override
  Future<void> setGroqApiKey(String key) async => _groqKey = key;

  @override
  Future<void> deleteGroqApiKey() async => _groqKey = null;

  @override
  Future<bool> hasGroqApiKey() async => _groqKey != null && _groqKey!.isNotEmpty;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testContent = ExtractedContent(
    sourceUrl: 'https://example.com/groq-test',
    canonicalUrl: 'https://example.com/groq-test',
    platform: SourcePlatform.other,
    title: 'Groq Test Article',
    status: ExtractionStatus.full,
    bodyText: 'Fast AI inference test with Groq.',
  );

  group('GroqNoteProvider with mocked responses', () {
    test('successfully parses valid JSON response from Groq API and validates Authorization header', () async {
      final dio = Dio();
      String? sentAuthHeader;
      String? sentUrl;

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            sentAuthHeader = options.headers['Authorization'] as String?;
            sentUrl = options.uri.toString();

            return handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'choices': [
                    {
                      'message': {
                        'content': jsonEncode({
                          'schemaVersion': 1,
                          'title': 'Groq Summarized Note',
                          'category': 'general',
                          'language': 'en',
                          'summary': 'Concise note processed via Groq OpenAI endpoint.',
                          'sections': [
                            {'type': 'text', 'text': 'Fast section text.'}
                          ],
                          'entities': <String>['GroqLPU'],
                          'links': <String>['https://groq.com'],
                          'actionItems': <String>['Test fast speed'],
                          'uncertainties': <String>[],
                          'source': {
                            'url': 'https://example.com/groq-test',
                            'platform': 'other',
                            'extractionStatus': 'full'
                          },
                          'generationMetadata': {
                            'provider': 'groq',
                            'model': 'llama-3.3-70b-versatile',
                            'generatedAt': '2026-03-30T10:00:00Z'
                          }
                        }),
                      }
                    }
                  ]
                },
              ),
            );
          },
        ),
      );

      final keyStore = InMemoryApiKeyStore(groqKey: 'secret-groq-key');
      final provider = GroqNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(
          content: testContent,
          category: NoteCategory.general,
          modelId: 'llama-3.3-70b-versatile',
        ),
      );

      expect(result.isSuccess, isTrue);
      final note = result.data!;
      expect(note.title, equals('Groq Summarized Note'));
      expect(sentAuthHeader, equals('Bearer secret-groq-key'));
      expect(sentUrl, isNot(contains('secret-groq-key'))); // Key never in URL
    });

    test('retries once on malformed JSON and succeeds if retry returns valid schema', () async {
      final dio = Dio();
      var callCount = 0;

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            callCount++;
            if (callCount == 1) {
              return handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  data: {
                    'choices': [
                      {
                        'message': {'content': 'Invalid JSON string without brackets'}
                      }
                    ]
                  },
                  statusCode: 200,
                ),
              );
            } else {
              return handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  data: {
                    'choices': [
                      {
                        'message': {
                          'content': jsonEncode({
                            'schemaVersion': 1,
                            'title': 'Groq Retry Note',
                            'category': 'general',
                            'summary': 'Retry succeeded with clean JSON.',
                            'sections': <Map<String, dynamic>>[],
                            'source': {
                              'url': 'https://example.com',
                              'platform': 'other',
                              'extractionStatus': 'full'
                            },
                            'generationMetadata': {
                              'provider': 'groq',
                              'model': 'llama-3.3-70b-versatile',
                              'generatedAt': ''
                            }
                          }),
                        }
                      }
                    ]
                  },
                  statusCode: 200,
                ),
              );
            }
          },
        ),
      );

      final keyStore = InMemoryApiKeyStore(groqKey: 'groq-key');
      final provider = GroqNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(callCount, equals(2));
      expect(result.isSuccess, isTrue);
      expect(result.data!.title, equals('Groq Retry Note'));
    });

    test('falls back to plain-text note when retry still produces invalid JSON', () async {
      final dio = Dio();
      var callCount = 0;

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            callCount++;
            return handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                data: {
                  'choices': [
                    {
                      'message': {'content': 'Persistent non-JSON string $callCount'}
                    }
                  ]
                },
                statusCode: 200,
              ),
            );
          },
        ),
      );

      final keyStore = InMemoryApiKeyStore(groqKey: 'key');
      final provider = GroqNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(callCount, equals(2)); // exactly 1 retry
      expect(result.isSuccess, isTrue);
      final note = result.data!;
      expect(note.summary, contains('AI output could not be formatted into structured schema'));
      expect(note.generationMetadata.provider, equals('groq'));
    });

    test('handles 401 Unauthorized with friendly error', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) =>
              handler.resolve(Response<dynamic>(requestOptions: options, statusCode: 401)),
        ),
      );

      final keyStore = InMemoryApiKeyStore(groqKey: 'bad-key');
      final provider = GroqNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(result.isSuccess, isFalse);
      expect(result.error, equals(ErrorMessages.groqInvalidApiKey));
    });

    test('handles 429 quota error and does NOT perform automatic retry', () async {
      final dio = Dio();
      var callCount = 0;

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            callCount++;
            return handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 429,
                headers: Headers.fromMap({'retry-after': ['60']}),
              ),
            );
          },
        ),
      );

      final keyStore = InMemoryApiKeyStore(groqKey: 'key');
      final provider = GroqNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(callCount, equals(1)); // NO second request
      expect(result.isSuccess, isFalse);
      expect(result.error, contains(ErrorMessages.groqQuotaExceeded));
      expect(result.error, contains('Retry-After: 60s'));
    });

    test('handles 413 Payload Too Large error', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) =>
              handler.resolve(Response<dynamic>(requestOptions: options, statusCode: 413)),
        ),
      );

      final keyStore = InMemoryApiKeyStore(groqKey: 'key');
      final provider = GroqNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(result.isSuccess, isFalse);
      expect(result.error, equals(ErrorMessages.groqContentTooLarge));
    });

    test('handles network timeout gracefully', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.receiveTimeout,
            ),
          ),
        ),
      );

      final keyStore = InMemoryApiKeyStore(groqKey: 'key');
      final provider = GroqNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(result.isSuccess, isFalse);
      expect(result.error, equals(ErrorMessages.timeout));
    });

    test('handles empty response gracefully', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {'choices': <Map<String, dynamic>>[]},
            ),
          ),
        ),
      );

      final keyStore = InMemoryApiKeyStore(groqKey: 'key');
      final provider = GroqNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(result.isSuccess, isFalse);
      expect(result.error, equals(ErrorMessages.emptyAiResponse));
    });

    test('per-provider key isolation between Gemini and Groq', () async {
      final keyStore = InMemoryApiKeyStore(geminiKey: 'gemini-only-key', groqKey: 'groq-only-key');

      expect(await keyStore.getGeminiApiKey(), equals('gemini-only-key'));
      expect(await keyStore.getGroqApiKey(), equals('groq-only-key'));

      await keyStore.deleteGeminiApiKey();
      expect(await keyStore.hasGeminiApiKey(), isFalse);
      expect(await keyStore.hasGroqApiKey(), isTrue);
      expect(await keyStore.getGroqApiKey(), equals('groq-only-key'));
    });
  });
}
