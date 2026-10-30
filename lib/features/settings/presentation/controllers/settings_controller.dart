import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noteloom/app/providers.dart';
import 'package:noteloom/data/ai/api_key_store.dart';
import 'package:noteloom/data/ai/gemini_note_provider.dart';
import 'package:noteloom/data/ai/groq_note_provider.dart';
import 'package:noteloom/data/db/app_database.dart';

enum AiProviderMode {
  smartAuto('smartAuto', 'Smart Auto (Recommended)'),
  gemini('gemini', 'Google Gemini'),
  groq('groq', 'Groq (Fast)'),
  offline('offline', 'Offline (Coming Soon)');

  const AiProviderMode(this.code, this.displayName);
  final String code;
  final String displayName;

  static AiProviderMode fromString(String? value) {
    if (value == null) return AiProviderMode.smartAuto;
    final lower = value.toLowerCase().trim();
    if (lower == 'gemini') return AiProviderMode.gemini;
    if (lower == 'groq') return AiProviderMode.groq;
    if (lower == 'offline') return AiProviderMode.offline;
    // Migrate legacy 'online', 'auto', etc. safely to smartAuto
    return AiProviderMode.smartAuto;
  }
}

class SettingsState {
  final AiProviderMode aiMode;
  final String geminiModelId;
  final String groqModelId;
  final String language; // 'en', 'hi', 'hinglish'
  final bool hasGeminiKey;
  final bool hasGroqKey;
  final bool geminiConsentGranted;
  final bool groqConsentGranted;

  const SettingsState({
    this.aiMode = AiProviderMode.smartAuto,
    this.geminiModelId = defaultGeminiModel,
    this.groqModelId = defaultGroqModel,
    this.language = 'en',
    this.hasGeminiKey = false,
    this.hasGroqKey = false,
    this.geminiConsentGranted = false,
    this.groqConsentGranted = false,
  });

  // Backward compatibility getters
  bool get hasApiKey => hasGeminiKey || hasGroqKey;
  bool get aiConsentGranted => geminiConsentGranted || groqConsentGranted;
  String get modelId => geminiModelId;

  SettingsState copyWith({
    AiProviderMode? aiMode,
    String? geminiModelId,
    String? groqModelId,
    String? language,
    bool? hasGeminiKey,
    bool? hasGroqKey,
    bool? geminiConsentGranted,
    bool? groqConsentGranted,
  }) {
    return SettingsState(
      aiMode: aiMode ?? this.aiMode,
      geminiModelId: geminiModelId ?? this.geminiModelId,
      groqModelId: groqModelId ?? this.groqModelId,
      language: language ?? this.language,
      hasGeminiKey: hasGeminiKey ?? this.hasGeminiKey,
      hasGroqKey: hasGroqKey ?? this.hasGroqKey,
      geminiConsentGranted: geminiConsentGranted ?? this.geminiConsentGranted,
      groqConsentGranted: groqConsentGranted ?? this.groqConsentGranted,
    );
  }
}

class SettingsNotifier extends Notifier<SettingsState> {
  late final AppDatabase _db;
  late final ApiKeyStore _apiKeyStore;

  @override
  SettingsState build() {
    _db = ref.watch(databaseProvider);
    _apiKeyStore = const ApiKeyStore();
    _loadSettings();
    return const SettingsState();
  }

  Future<void> _loadSettings() async {
    final rows = await _db.select(_db.settingsTable).get();
    final map = {for (final r in rows) r.key: r.value};

    final hasGemini = await _apiKeyStore.hasGeminiApiKey();
    final hasGroq = await _apiKeyStore.hasGroqApiKey();

    // Migrate old ai_consent_granted to geminiConsentGranted if present
    final legacyConsent = map['ai_consent_granted'] == 'true';
    final geminiConsent = map['gemini_consent_granted'] != null
        ? map['gemini_consent_granted'] == 'true'
        : legacyConsent;
    final groqConsent = map['groq_consent_granted'] == 'true';

    state = SettingsState(
      aiMode: AiProviderMode.fromString(map['ai_mode']),
      geminiModelId: map['gemini_model_id'] ?? map['model_id'] ?? defaultGeminiModel,
      groqModelId: map['groq_model_id'] ?? defaultGroqModel,
      language: map['language'] ?? 'en',
      hasGeminiKey: hasGemini,
      hasGroqKey: hasGroq,
      geminiConsentGranted: geminiConsent,
      groqConsentGranted: groqConsent,
    );
  }

  Future<void> setAiMode(AiProviderMode mode) async {
    await _db.into(_db.settingsTable).insertOnConflictUpdate(
          SettingsTableCompanion(
            key: const Value('ai_mode'),
            value: Value(mode.code),
          ),
        );
    state = state.copyWith(aiMode: mode);
  }

  Future<void> setGeminiModelId(String modelId) async {
    final clean = modelId.trim();
    await _db.into(_db.settingsTable).insertOnConflictUpdate(
          SettingsTableCompanion(
            key: const Value('gemini_model_id'),
            value: Value(clean),
          ),
        );
    state = state.copyWith(geminiModelId: clean);
  }

  Future<void> setGroqModelId(String modelId) async {
    final clean = modelId.trim();
    await _db.into(_db.settingsTable).insertOnConflictUpdate(
          SettingsTableCompanion(
            key: const Value('groq_model_id'),
            value: Value(clean),
          ),
        );
    state = state.copyWith(groqModelId: clean);
  }

  Future<void> setLanguage(String lang) async {
    await _db.into(_db.settingsTable).insertOnConflictUpdate(
          SettingsTableCompanion(
            key: const Value('language'),
            value: Value(lang),
          ),
        );
    state = state.copyWith(language: lang);
  }

  Future<void> setGeminiConsent(bool granted) async {
    await _db.into(_db.settingsTable).insertOnConflictUpdate(
          SettingsTableCompanion(
            key: const Value('gemini_consent_granted'),
            value: Value(granted.toString()),
          ),
        );
    state = state.copyWith(geminiConsentGranted: granted);
  }

  Future<void> setGroqConsent(bool granted) async {
    await _db.into(_db.settingsTable).insertOnConflictUpdate(
          SettingsTableCompanion(
            key: const Value('groq_consent_granted'),
            value: Value(granted.toString()),
          ),
        );
    state = state.copyWith(groqConsentGranted: granted);
  }

  Future<void> saveGeminiApiKey(String key) async {
    await _apiKeyStore.setGeminiApiKey(key);
    state = state.copyWith(hasGeminiKey: key.trim().isNotEmpty);
  }

  Future<void> deleteGeminiApiKey() async {
    await _apiKeyStore.deleteGeminiApiKey();
    state = state.copyWith(hasGeminiKey: false);
  }

  Future<void> saveGroqApiKey(String key) async {
    await _apiKeyStore.setGroqApiKey(key);
    state = state.copyWith(hasGroqKey: key.trim().isNotEmpty);
  }

  Future<void> deleteGroqApiKey() async {
    await _apiKeyStore.deleteGroqApiKey();
    state = state.copyWith(hasGroqKey: false);
  }

  // Backward compatibility methods
  Future<void> saveApiKey(String key) => saveGeminiApiKey(key);
  Future<void> deleteApiKey() => deleteGeminiApiKey();
  Future<void> setModelId(String model) => setGeminiModelId(model);
  Future<void> setAiConsent(bool granted) => setGeminiConsent(granted);
}

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsState>(() {
  return SettingsNotifier();
});

final apiKeyStoreProvider = Provider<ApiKeyStore>((ref) {
  return const ApiKeyStore();
});
