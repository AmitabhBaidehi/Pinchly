import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/application/usecases/analyze_url_use_case.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/data/extractors/extractor_registry.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';
import 'package:noteloom/domain/entities/processing_state.dart';
import 'package:noteloom/domain/interfaces/i_content_extractor.dart';

class MockExtractor implements IContentExtractor {
  MockExtractor({this.delayMs = 0, this.shouldFail = false});

  final int delayMs;
  final bool shouldFail;

  @override
  bool canHandle(SourcePlatform platform, Uri uri) => true;

  @override
  Future<Result<ExtractedContent>> extract(Uri uri, {CancelToken? cancelToken}) async {
    if (delayMs > 0) {
      await Future<void>.delayed(Duration(milliseconds: delayMs));
    }
    if (cancelToken != null && cancelToken.isCancelled) {
      return Result.err('Cancelled');
    }
    if (shouldFail) {
      return Result.err('Extraction simulated failure');
    }
    return Result.ok(
      ExtractedContent(
        sourceUrl: uri.toString(),
        canonicalUrl: uri.toString(),
        platform: SourcePlatform.other,
        title: 'Mock Page Title',
        status: ExtractionStatus.full,
        bodyText: 'Extracted sample text',
      ),
    );
  }
}

void main() {
  group('AnalyzeUrlUseCase state machine transitions', () {
    test('transitions through received -> validatingUrl -> extractingMetadata -> completed on success', () async {
      final mock = MockExtractor();
      final registry = ExtractorRegistry(
        youTubeExtractor: mock,
        socialMediaExtractor: mock,
        webPageExtractor: mock,
        manualExtractor: mock,
      );
      final useCase = AnalyzeUrlUseCase(registry: registry);

      final states = <ProcessingState>[];
      final res = await useCase.execute(
        rawUrl: 'https://example.com/test-article',
        onStateChange: states.add,
      );

      expect(res.isOk, isTrue);
      expect(
        states,
        equals([
          ProcessingState.received,
          ProcessingState.validatingUrl,
          ProcessingState.extractingMetadata,
          ProcessingState.completed,
        ]),
      );
    });

    test('transitions to failed when URL is invalid', () async {
      final mock = MockExtractor();
      final registry = ExtractorRegistry(
        youTubeExtractor: mock,
        socialMediaExtractor: mock,
        webPageExtractor: mock,
        manualExtractor: mock,
      );
      final useCase = AnalyzeUrlUseCase(registry: registry);

      final states = <ProcessingState>[];
      final res = await useCase.execute(
        rawUrl: 'not a valid url',
        onStateChange: states.add,
      );

      expect(res.isOk, isFalse);
      expect(
        states,
        equals([
          ProcessingState.received,
          ProcessingState.validatingUrl,
          ProcessingState.failed,
        ]),
      );
    });

    test('supports cancellation via CancelToken', () async {
      final mock = MockExtractor(delayMs: 50);
      final registry = ExtractorRegistry(
        youTubeExtractor: mock,
        socialMediaExtractor: mock,
        webPageExtractor: mock,
        manualExtractor: mock,
      );
      final useCase = AnalyzeUrlUseCase(registry: registry);

      final cancelToken = CancelToken();
      final states = <ProcessingState>[];

      final future = useCase.execute(
        rawUrl: 'https://example.com/cancel-test',
        onStateChange: states.add,
        cancelToken: cancelToken,
      );

      // Cancel immediately
      cancelToken.cancel('User canceled extraction');
      final res = await future;

      expect(res.isOk, isFalse);
      expect(states.last, equals(ProcessingState.failed));
    });
  });
}
