import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noteloom/core/errors/error_messages.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/core/utils/url_utils.dart';
import 'package:noteloom/data/extractors/dio_client_provider.dart';
import 'package:noteloom/data/extractors/extractor_registry.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';
import 'package:noteloom/domain/entities/processing_state.dart';

class AnalyzeUrlState {
  const AnalyzeUrlState({
    this.processingState = ProcessingState.received,
    this.extractedContent,
    this.errorMessage,
    this.url = '',
    this.normalizedUrl = '',
    this.platform = SourcePlatform.other,
  });

  final ProcessingState processingState;
  final ExtractedContent? extractedContent;
  final String? errorMessage;
  final String url;
  final String normalizedUrl;
  final SourcePlatform platform;

  AnalyzeUrlState copyWith({
    ProcessingState? processingState,
    ExtractedContent? extractedContent,
    String? errorMessage,
    String? url,
    String? normalizedUrl,
    SourcePlatform? platform,
  }) {
    return AnalyzeUrlState(
      processingState: processingState ?? this.processingState,
      extractedContent: extractedContent ?? this.extractedContent,
      errorMessage: errorMessage,
      url: url ?? this.url,
      normalizedUrl: normalizedUrl ?? this.normalizedUrl,
      platform: platform ?? this.platform,
    );
  }
}

class AnalyzeUrlUseCase {
  AnalyzeUrlUseCase({required this.registry});

  final ExtractorRegistry registry;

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
      onStateChange(ProcessingState.completed);
      return Result.ok(result.value);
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
  return AnalyzeUrlUseCase(registry: registry);
});
