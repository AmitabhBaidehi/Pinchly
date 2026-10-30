sealed class AppError {
  final String message;
  const AppError(this.message);
}

class InvalidUrlError extends AppError {
  const InvalidUrlError([super.message = 'The provided URL is invalid or malformed.']);
}

class UnsupportedPlatformError extends AppError {
  const UnsupportedPlatformError([super.message = 'The platform or scheme is not supported.']);
}

class TranscriptUnavailableError extends AppError {
  const TranscriptUnavailableError([super.message = 'Transcript or captions are unavailable for this content.']);
}

class NetworkUnavailableError extends AppError {
  const NetworkUnavailableError([super.message = 'Network is unavailable. Please check your connection.']);
}

class QuotaExceededError extends AppError {
  const QuotaExceededError([super.message = 'AI provider quota exceeded. Please retry later or use offline mode.']);
}

class DatabaseError extends AppError {
  const DatabaseError(super.message);
}

class ContentExtractionError extends AppError {
  const ContentExtractionError(super.message);
}

class LoginRequiredError extends AppError {
  const LoginRequiredError([super.message = 'This content requires logging in, which NoteLoom cannot bypass.']);
}

class ContentUnavailableError extends AppError {
  const ContentUnavailableError([super.message = 'The requested content is private, removed, or unavailable.']);
}

class ResponseTooLargeError extends AppError {
  const ResponseTooLargeError([super.message = 'The webpage exceeded the 2 MB download size limit.']);
}

class TimeoutError extends AppError {
  const TimeoutError([super.message = 'The request timed out. Please check your connection and try again.']);
}
