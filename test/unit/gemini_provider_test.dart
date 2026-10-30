import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/core/errors/error_messages.dart';
import 'package:noteloom/data/ai/api_key_store.dart';
import 'package:noteloom/data/ai/gemini_note_provider.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';
import 'package:noteloom/domain/entities/note_schema.dart';
import 'package:noteloom/domain/interfaces/i_note_generation_provider.dart';

class InMemoryApiKeyStore extends ApiKeyStore {
  String? _key;
  InMemoryApiKeyStore([this._key]);

  @override
  Future<String?> getGeminiApiKey() async => _key;

  @override
  Future<void> setGeminiApiKey(String key) async => _key = key;

  @override
  Future<void> deleteGeminiApiKey() async => _key = null;

  @override
  Future<bool> hasGeminiApiKey() async => _key != null && _key!.isNotEmpty;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testContent = ExtractedContent(
    sourceUrl: 'https://example.com/test',
    canonicalUrl: 'https://example.com/test',
    platform: SourcePlatform.other,
    title: 'Test Article',
    status: ExtractionStatus.full,
    bodyText: 'Sample content to summarize.',
  );

  group('GeminiNoteProvider with mocked responses', () {
    test('successfully parses valid JSON response from Gemini API', () async {
      final dio = Dio();
      String? sentHeaderKey;
      String? sentUrl;

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            sentHeaderKey = options.headers['x-goog-api-key'] as String?;
            sentUrl = options.uri.toString();

            final responsePayload = {
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'schemaVersion': 1,
                          'title': 'Summarized Test Note',
                          'category': 'general',
                          'language': 'en',
                          'summary': 'Short factual summary of the article.',
                          'sections': [
                            {'type': 'text', 'text': 'Detailed text content.'}
                          ],
                          'entities': <String>['TestEntity'],
                          'links': <String>['https://example.com/ref'],
                          'actionItems': <String>['Read more'],
                          'uncertainties': <String>[],
                          'source': {
                            'url': 'https://example.com/test',
                            'platform': 'Web',
                            'extractionStatus': 'full'
                          },
                          'generationMetadata': {
                            'provider': 'online',
                            'model': 'gemini-2.5-flash',
                            'generatedAt': '2026-03-30T10:00:00Z'
                          }
                        }),
                      }
                    ]
                  }
                }
              ]
            };

            return handler.resolve(
              Response(
                requestOptions: options,
                data: responsePayload,
                statusCode: 200,
              ),
            );
          },
        ),
      );

      final keyStore = InMemoryApiKeyStore('secret-test-key');
      final provider = GeminiNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(result.isSuccess, isTrue);
      final note = result.data!;
      expect(note.title, equals('Summarized Test Note'));
      expect(sentHeaderKey, equals('secret-test-key'));
      expect(sentUrl, isNot(contains('secret-test-key'))); // Never in URL
    });

    test('retries once on malformed JSON and succeeds if retry returns valid schema', () async {
      final dio = Dio();
      var callCount = 0;

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            callCount++;
            if (callCount == 1) {
              // Attempt 1: malformed JSON
              return handler.resolve(
                Response(
                  requestOptions: options,
                  data: {
                    'candidates': [
                      {
                        'content': {
                          'parts': [
                            {'text': 'Not a valid JSON structure'}
                          ]
                        }
                      }
                    ]
                  },
                  statusCode: 200,
                ),
              );
            } else {
              // Attempt 2: valid JSON
              return handler.resolve(
                Response(
                  requestOptions: options,
                  data: {
                    'candidates': [
                      {
                        'content': {
                          'parts': [
                            {
                              'text': jsonEncode({
                                'schemaVersion': 1,
                                'title': 'Retry Success Note',
                                'category': 'general',
                                'summary': 'Clean valid summary on retry.',
                                'sections': <Map<String, dynamic>>[],
                                'source': {
                                  'url': 'https://example.com',
                                  'platform': 'Web',
                                  'extractionStatus': 'full'
                                },
                                'generationMetadata': {
                                  'provider': 'online',
                                  'model': 'gemini-2.5-flash',
                                  'generatedAt': ''
                                }
                              }),
                            }
                          ]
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

      final keyStore = InMemoryApiKeyStore('key');
      final provider = GeminiNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(callCount, equals(2));
      expect(result.isSuccess, isTrue);
      expect(result.data!.title, equals('Retry Success Note'));
    });

    test('falls back to plain-text note when retry still produces invalid JSON', () async {
      final dio = Dio();
      var callCount = 0;

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            callCount++;
            return handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'candidates': [
                    {
                      'content': {
                        'parts': [
                          {'text': 'Persistent invalid non-JSON output $callCount'}
                        ]
                      }
                    }
                  ]
                },
                statusCode: 200,
              ),
            );
          },
        ),
      );

      final keyStore = InMemoryApiKeyStore('key');
      final provider = GeminiNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(callCount, equals(2)); // exactly 1 retry
      expect(result.isSuccess, isTrue);
      final note = result.data!;
      expect(note.summary, contains('AI output could not be formatted into structured schema'));
      expect(note.uncertainties.first, contains('AI output could not be structured'));
    });

    test('handles 401 Unauthorized with friendly error', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            return handler.resolve(
              Response(requestOptions: options, statusCode: 401),
            );
          },
        ),
      );

      final keyStore = InMemoryApiKeyStore('bad-key');
      final provider = GeminiNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(result.isSuccess, isFalse);
      expect(result.error, equals(ErrorMessages.invalidApiKey));
    });

    test('handles 429 quota error and does NOT perform automatic retry', () async {
      final dio = Dio();
      var callCount = 0;

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            callCount++;
            final resp = Response<dynamic>(
              requestOptions: options,
              statusCode: 429,
              headers: Headers.fromMap({'retry-after': ['30']}),
            );
            return handler.resolve(resp);
          },
        ),
      );

      final keyStore = InMemoryApiKeyStore('key');
      final provider = GeminiNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(callCount, equals(1)); // NO second request on 429
      expect(result.isSuccess, isFalse);
      expect(result.error, contains(ErrorMessages.quotaExceeded));
      expect(result.error, contains('Retry-After: 30s'));
    });

    test('handles 404 model not found error', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.resolve(Response(requestOptions: options, statusCode: 404)),
        ),
      );

      final keyStore = InMemoryApiKeyStore('key');
      final provider = GeminiNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general, modelId: 'non-existent-model'),
      );

      expect(result.isSuccess, isFalse);
      expect(result.error, equals(ErrorMessages.modelNotFound));
    });

    test('handles safety blocked response', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            return handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'candidates': [
                    {'finishReason': 'SAFETY'}
                  ]
                },
              ),
            );
          },
        ),
      );

      final keyStore = InMemoryApiKeyStore('key');
      final provider = GeminiNoteProvider(client: dio, apiKeyStore: keyStore);

      final result = await provider.generate(
        const GenerationRequest(content: testContent, category: NoteCategory.general),
      );

      expect(result.isSuccess, isFalse);
      expect(result.error, equals(ErrorMessages.safetyBlocked));
    });
  });
}
