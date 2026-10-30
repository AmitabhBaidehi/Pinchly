import 'package:dio/dio.dart';
import 'package:noteloom/core/errors/app_error.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/data/extractors/web_page_parser.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';
import 'package:noteloom/domain/interfaces/i_content_extractor.dart';

class WebPageContentExtractor implements IContentExtractor {
  WebPageContentExtractor({
    required this.client,
    this.parser = const WebPageParser(),
  });

  final Dio client;
  final WebPageParser parser;

  @override
  bool canHandle(SourcePlatform platform, Uri uri) => true;

  @override
  Future<Result<ExtractedContent>> extract(Uri uri, {CancelToken? cancelToken}) async {
    try {
      final response = await client.get<String>(
        uri.toString(),
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 400,
        ),
      );

      final html = response.data;
      if (html == null || html.trim().isEmpty) {
        return Result.err(const ContentUnavailableError('Received empty HTML from server.'));
      }

      final content = await parser.parseHtml(
        html: html,
        sourceUrl: uri.toString(),
      );

      return Result.ok(content);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        return Result.err(const TimeoutError());
      }
      if (e.message != null && e.message!.contains('2 MB')) {
        return Result.err(const ResponseTooLargeError());
      }
      return Result.err(ContentExtractionError(e.message ?? 'Failed to fetch webpage'));
    } catch (e) {
      return Result.err(ContentExtractionError('Web page extraction error: $e'));
    }
  }
}

typedef WebPageParser = WebPageContentExtractorHelper;
