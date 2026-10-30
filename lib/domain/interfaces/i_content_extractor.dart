import 'package:dio/dio.dart';
import 'package:pinchly/core/result.dart';
import 'package:pinchly/domain/entities/extracted_content.dart';
import 'package:pinchly/domain/entities/note.dart';

abstract interface class IContentExtractor {
  bool canHandle(SourcePlatform platform, Uri uri);
  Future<Result<ExtractedContent>> extract(Uri uri, {CancelToken? cancelToken});
}
