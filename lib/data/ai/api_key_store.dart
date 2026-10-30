import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiKeyStore {
  static const String _geminiApiKeyKey = 'noteloom_gemini_api_key';
  static const String _groqApiKeyKey = 'noteloom_groq_api_key';

  const ApiKeyStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  // Gemini Key
  Future<String?> getGeminiApiKey() async {
    try {
      return await _storage.read(key: _geminiApiKeyKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> setGeminiApiKey(String key) async {
    await _storage.write(key: _geminiApiKeyKey, value: key.trim());
  }

  Future<void> deleteGeminiApiKey() async {
    await _storage.delete(key: _geminiApiKeyKey);
  }

  Future<bool> hasGeminiApiKey() async {
    final key = await getGeminiApiKey();
    return key != null && key.isNotEmpty;
  }

  // Groq Key
  Future<String?> getGroqApiKey() async {
    try {
      return await _storage.read(key: _groqApiKeyKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> setGroqApiKey(String key) async {
    await _storage.write(key: _groqApiKeyKey, value: key.trim());
  }

  Future<void> deleteGroqApiKey() async {
    await _storage.delete(key: _groqApiKeyKey);
  }

  Future<bool> hasGroqApiKey() async {
    final key = await getGroqApiKey();
    return key != null && key.isNotEmpty;
  }

  // Generic lookup by provider name ('gemini' | 'groq')
  Future<String?> getKeyForProvider(String provider) async {
    if (provider.toLowerCase() == 'groq') {
      return getGroqApiKey();
    }
    return getGeminiApiKey();
  }

  Future<bool> hasKeyForProvider(String provider) async {
    if (provider.toLowerCase() == 'groq') {
      return hasGroqApiKey();
    }
    return hasGeminiApiKey();
  }
}
