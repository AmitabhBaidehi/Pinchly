import 'package:dio/dio.dart';
import 'package:noteloom/core/result.dart';

abstract interface class ITranscriptProvider {
  Future<Result<String?>> fetchTranscript(String videoId, {CancelToken? cancelToken});
}
