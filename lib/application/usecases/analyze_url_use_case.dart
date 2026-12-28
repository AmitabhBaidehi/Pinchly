import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pinchly/core/errors/error_messages.dart';
import 'package:pinchly/core/result.dart';
import 'package:pinchly/core/utils/url_utils.dart';
import 'package:pinchly/data/extractors/dio_client_provider.dart';
import 'package:pinchly/data/extractors/extractor_registry.dart';
import 'package:pinchly/data/services/thumbnail_ocr_service.dart';
import 'package:pinchly/domain/entities/extracted_content.dart';
import 'package:pinchly/domain/entities/note.dart';
import 'package:pinchly/domain/entities/processing_state.dart';

final thumbnailOcrServiceProvider = Provider<ThumbnailOcrService>((ref) {
  final client = ref.watch(dioClientProvider);
  return ThumbnailOcrService(client: client);
});

class AnalyzeUrlUseCase {
  AnalyzeUrlUseCase({
    required this.registry,
    required this.ocrService,
  });

  final ExtractorRegistry registry;
  final ThumbnailOcrService ocrService;

  Future<Result<ExtractedContent>> execute({
    required String rawUrl,
    required void Function(ProcessingState state) onStateChange,
    CancelToken? cancelToken,
  }) async {
    // 1. Received & Validating
    onStateChange(ProcessingState.received);
    onStateChange(ProcessingState.validatingUrl);

    final cleanUrl = rawUrl.trim();
    if (!UrlUtils.isValidWebUrl(cleanUrl)) {
      onStateChange(ProcessingState.failed);
      return Result.err(ErrorMessages.invalidUrl);
    }

    final normalized = UrlUtils.normalizeUrl(cleanUrl);
    final uri = Uri.parse(normalized);
    final platform = _parsePlatform(normalized);

    // 2. Extracting metadata
    onStateChange(ProcessingState.extractingMetadata);
    if (platform == SourcePlatform.youtube) {
      onStateChange(ProcessingState.retrievingTranscript);
    }

    final extractor = registry.getExtractor(platform, uri);
    final result = await extractor.extract(uri, cancelToken: cancelToken);

    if (result.isOk) {
      var content = result.value;

      // 3. ZERO-CLICK AUTOMATED THUMBNAIL OCR:
      // If the content has a thumbnail (video poster/cover), automatically run OCR in background
      // to extract on-screen recipe ingredients, tips, or steps without requiring user clicks!
      if (content.thumbnailUrl != null && content.thumbnailUrl!.isNotEmpty) {
        try {
          final ocrText = await ocrService.extractTextFromImageUrl(
            content.thumbnailUrl!,
            cancelToken: cancelToken,
          );
          if (ocrText != null && ocrText.isNotEmpty) {
            final existingBody = content.bodyText ?? '';
            final combinedBody = existingBody.isNotEmpty
                ? '$existingBody\n\n[Visual Text on Video Cover]:\n$ocrText'
                : '[Visual Text on Video Cover]:\n$ocrText';

            final updatedOrigins = Map<String, ContentFieldOrigin>.from(content.fieldOrigins);
            updatedOrigins['bodyText'] = ContentFieldOrigin.extracted;

            content = content.copyWith(
              bodyText: combinedBody,
              fieldOrigins: updatedOrigins,
            );
          }
        } catch (_) {
          // Non-blocking: continue if thumbnail OCR fails
        }
      }

      onStateChange(ProcessingState.completed);
      return Result.ok(content);
    } else {
      onStateChange(ProcessingState.failed);
      return Result.err(result.error ?? 'Extraction failed');
    }
  }

  static SourcePlatform _parsePlatform(String url) {
    final str = UrlUtils.detectPlatform(url);
    switch (str.toLowerCase()) {
      case 'youtube':
        return SourcePlatform.youtube;
      case 'instagram':
        return SourcePlatform.instagram;
      case 'facebook':
        return SourcePlatform.facebook;
      default:
        return SourcePlatform.other;
    }
  }
}

final analyzeUrlUseCaseProvider = Provider<AnalyzeUrlUseCase>((ref) {
  final registry = ref.watch(extractorRegistryProvider);
  final ocr = ref.watch(thumbnailOcrServiceProvider);
  return AnalyzeUrlUseCase(registry: registry, ocrService: ocr);
});
