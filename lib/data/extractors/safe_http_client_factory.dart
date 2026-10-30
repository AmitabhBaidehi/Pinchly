import 'package:dio/dio.dart';

class SafeHttpClientFactory {
  static const int connectTimeoutSeconds = 15;
  static const int receiveTimeoutSeconds = 30;
  static const int maxRedirects = 5;
  static const int maxResponseSizeBytes = 2 * 1024 * 1024; // 2 MB
  static const String userAgent = 'NoteLoomApp/1.0';

  static Dio create({Dio? baseDio}) {
    final dio = baseDio ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: connectTimeoutSeconds),
            receiveTimeout: const Duration(seconds: receiveTimeoutSeconds),
            headers: {
              'User-Agent': userAgent,
              'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
              'Accept-Language': 'en-US,en;q=0.9,hi;q=0.8',
            },
            maxRedirects: maxRedirects,
            followRedirects: true,
            validateStatus: (status) => status != null && status < 400,
          ),
        );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final uri = options.uri;
          if (uri.scheme != 'http' && uri.scheme != 'https') {
            return handler.reject(
              DioException(
                requestOptions: options,
                error: 'Only HTTP and HTTPS requests are permitted: ${uri.scheme}',
                type: DioExceptionType.badCertificate,
              ),
            );
          }
          return handler.next(options);
        },
        onResponse: (response, handler) {
          final uri = response.realUri;
          if (uri.scheme != 'http' && uri.scheme != 'https') {
            return handler.reject(
              DioException(
                requestOptions: response.requestOptions,
                error: 'Redirect to non-HTTP/HTTPS protocol blocked: ${uri.scheme}',
                type: DioExceptionType.badCertificate,
              ),
            );
          }

          // Check Content-Length if present
          final contentLengthHeader = response.headers.value('content-length');
          if (contentLengthHeader != null) {
            final length = int.tryParse(contentLengthHeader);
            if (length != null && length > maxResponseSizeBytes) {
              return handler.reject(
                DioException(
                  requestOptions: response.requestOptions,
                  error: 'Response too large: $length bytes (cap $maxResponseSizeBytes bytes)',
                  type: DioExceptionType.badResponse,
                ),
              );
            }
          }

          // Check data length if string
          final data = response.data;
          if (data is String && data.length > maxResponseSizeBytes) {
            return handler.reject(
              DioException(
                requestOptions: response.requestOptions,
                error: 'Response body exceeds 2 MB cap',
                type: DioExceptionType.badResponse,
              ),
            );
          }

          return handler.next(response);
        },
      ),
    );

    return dio;
  }
}
