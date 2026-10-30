import 'package:dio/dio.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';

abstract interface class IContentExtractor {
  bool canHandle(SourcePlatform platform, Uri uri);
  Future<Result<ExtractedContent>> extract(Uri uri, {CancelToken? cancelToken});
}
