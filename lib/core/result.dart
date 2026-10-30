class Result<T> {
  final T? data;
  final String? error;
  final bool isSuccess;

  const Result._({this.data, this.error, required this.isSuccess});

  factory Result.success(T data) => Result._(data: data, isSuccess: true);

  factory Result.failure(String error) => Result._(error: error, isSuccess: false);

  factory Result.ok(T data) => Result._(data: data, isSuccess: true);

  factory Result.err(dynamic error) => Result._(
        error: error is String ? error : error.toString(),
        isSuccess: false,
      );

  bool get isOk => isSuccess;

  T get value {
    if (!isSuccess) {
      throw StateError('Cannot get value from failed Result: $error');
    }
    return data as T;
  }

  R when<R>({
    required R Function(T data) success,
    required R Function(String error) failure,
  }) {
    if (isSuccess) {
      return success(data as T);
    } else {
      return failure(error ?? 'Unknown error');
    }
  }
}
