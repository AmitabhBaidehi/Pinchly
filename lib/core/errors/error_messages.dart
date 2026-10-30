class ErrorMessages {
  ErrorMessages._();

  static const String invalidUrl = 'Please enter a valid HTTP or HTTPS web address.';
  static const String unsupportedPlatform = 'This source platform is currently unsupported for automatic extraction.';
  static const String transcriptUnavailable = 'No captions or transcript could be found for this video.';
  static const String networkUnavailable = 'Cannot connect to the internet. Saved notes remain accessible offline.';
  static const String quotaExceeded = 'Gemini free-tier quota reached. You can switch to manual notes or retry later.';
  static const String noteNotFound = 'Requested note was not found.';
  static const String saveFailed = 'Failed to save note to local database.';
  static const String loginRequired = 'This content requires an account or login. NoteLoom does not collect credentials or bypass login walls.';
  static const String contentUnavailable = 'The content is inaccessible, deleted, or blocked.';
  static const String responseTooLarge = 'The page exceeds the 2 MB download safety cap.';
  static const String timeout = 'Connection timed out. Please check your internet connection.';

  // Gemini AI Error Messages
  static const String invalidApiKey = 'Invalid or unauthorized Gemini API key. Please check your key in Settings.';
  static const String modelNotFound = 'The specified Gemini model was not found or is deprecated. Please check the model ID in Settings.';
  static const String safetyBlocked = 'The AI response was blocked by safety filters.';
  static const String emptyAiResponse = 'The AI provider returned an empty response. Please retry.';
  static const String serverError = 'Gemini service encountered an internal error. Please try again later.';
  static const String aiConsentRequired = 'Online AI generation requires your consent to send content to the Gemini API.';
  static const String offlineModeBlocked = 'Offline AI mode is active, but on-device models are not yet installed.';
  static const String apiKeyMissing = 'Gemini API key is not configured. Please enter your API key in Settings.';

  // Groq AI Error Messages
  static const String groqInvalidApiKey = 'Invalid or unauthorized Groq API key. Please check your key in Settings.';
  static const String groqModelNotFound = 'The specified Groq model was not found. Please check the model ID in Settings.';
  static const String groqContentTooLarge = 'The source content exceeds Groq model context limits.';
  static const String groqQuotaExceeded = 'Groq rate limit / quota reached. You can switch to Gemini or retry later.';
  static const String groqServerError = 'Groq service encountered an internal error. Please try again later.';
  static const String groqApiKeyMissing = 'Groq API key is not configured. Please enter your API key in Settings.';
}
