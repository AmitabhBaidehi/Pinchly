import 'package:dio/dio.dart';
import 'package:pinchly/core/result.dart';

abstract interface class ITranscriptProvider {
  Future<Result<String?>> fetchTranscript(String videoId, {CancelToken? cancelToken});
}
