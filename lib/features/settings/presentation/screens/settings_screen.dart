import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pinchly/data/ai/gemini_note_provider.dart';
import 'package:pinchly/data/ai/groq_note_provider.dart';
import 'package:pinchly/data/extractors/dio_client_provider.dart';
import 'package:pinchly/domain/entities/extracted_content.dart';
import 'package:pinchly/domain/entities/note.dart';
import 'package:pinchly/domain/entities/note_schema.dart';
import 'package:pinchly/domain/interfaces/i_note_generation_provider.dart';
import 'package:pinchly/features/settings/presentation/controllers/settings_controller.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _geminiKeyController = TextEditingController();
  final _geminiModelController = TextEditingController();
  bool _obscureGeminiKey = true;
  bool _isTestingGeminiKey = false;
  String? _geminiTestResult;

  final _groqKeyController = TextEditingController();
  final _groqModelController = TextEditingController();
  bool _obscureGroqKey = true;
  bool _isTestingGroqKey = false;
  String? _groqTestResult;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = ref.read(settingsProvider);
      _geminiModelController.text = s.geminiModelId;
      _groqModelController.text = s.groqModelId;
    });
  }

  @override
  void dispose() {
    _geminiKeyController.dispose();
    _geminiModelController.dispose();
    _groqKeyController.dispose();
    _groqModelController.dispose();
    super.dispose();
  }

  Future<void> _testGeminiConnection() async {
    setState(() {
      _isTestingGeminiKey = true;
      _geminiTestResult = null;
    });

    final dio = ref.read(dioClientProvider);
    final keyStore = ref.read(apiKeyStoreProvider);
    final settings = ref.read(settingsProvider);

    final provider = GeminiNoteProvider(
      client: dio,
      apiKeyStore: keyStore,
    );

    const testContent = ExtractedContent(
      sourceUrl: 'https://example.com/test',
      canonicalUrl: 'https://example.com/test',
      platform: SourcePlatform.other,
      title: 'Connection Test',
      status: ExtractionStatus.full,
      bodyText: 'Ping connection test.',
    );

    final geminiModel = _geminiModelController.text.trim().isNotEmpty
        ? _geminiModelController.text.trim()
        : (settings.geminiModelId.isNotEmpty ? settings.geminiModelId : defaultGeminiModel);

    final res = await provider.generate(
      GenerationRequest(
        content: testContent,
        category: NoteCategory.general,
        modelId: geminiModel,
      ),
    );

    if (!mounted) return;
    setState(() {
      _isTestingGeminiKey = false;
      _geminiTestResult = res.isSuccess ? 'Verified' : 'Error';
    });
  }

  Future<void> _testGroqConnection() async {
    setState(() {
      _isTestingGroqKey = true;
      _groqTestResult = null;
    });

    final dio = ref.read(dioClientProvider);
    final keyStore = ref.read(apiKeyStoreProvider);
    final settings = ref.read(settingsProvider);

    final provider = GroqNoteProvider(
      client: dio,
      apiKeyStore: keyStore,
    );

    const testContent = ExtractedContent(
      sourceUrl: 'https://example.com/test',
      canonicalUrl: 'https://example.com/test',
      platform: SourcePlatform.other,
      title: 'Connection Test',
      status: ExtractionStatus.full,
      bodyText: 'Ping connection test.',
    );

    final groqModel = _groqModelController.text.trim().isNotEmpty
        ? _groqModelController.text.trim()
        : (settings.groqModelId.isNotEmpty ? settings.groqModelId : defaultGroqModel);

    final res = await provider.generate(
      GenerationRequest(
        content: testContent,
        category: NoteCategory.general,
        modelId: groqModel,
      ),
    );

    if (!mounted) return;
    setState(() {
      _isTestingGroqKey = false;
      _groqTestResult = res.isSuccess ? 'Verified' : 'Error';
    });
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 18),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Color(0xFF8E8E93),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildGroupedCard({required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E5EA), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _buildDivider() {
    return const Padding(
      padding: EdgeInsets.only(left: 16),
      child: Divider(height: 1, thickness: 0.5, color: Color(0xFFE5E5EA)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7), // iOS System Grouped Background
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: false,
        backgroundColor: const Color(0xFFF2F2F7),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        children: <Widget>[
          // Section 1: AI Provider Mode
          _buildSectionHeader('AI Synthesis Mode'),
          _buildGroupedCard(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.auto_awesome, color: Color(0xFF007AFF), size: 18),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Provider Mode',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<AiProviderMode>(
                      initialValue: settings.aiMode,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        filled: true,
                        fillColor: const Color(0xFFF9F9FB),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFE5E5EA)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFE5E5EA)),
                        ),
                      ),
                      items: AiProviderMode.values.map((mode) {
                        return DropdownMenuItem(
                          value: mode,
                          child: Text(mode.displayName, style: const TextStyle(fontSize: 14)),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) notifier.setAiMode(val);
                      },
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Smart Auto uses Groq for fast posts & Gemini for long video transcripts.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF8E8E93)),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Section 2: Google Gemini Configuration
          _buildSectionHeader('Google Gemini API'),
          _buildGroupedCard(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.key_rounded, color: Colors.blue, size: 18),
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'Gemini 1.5 Flash',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: settings.hasGeminiKey
                                ? const Color(0xFFE4F9E8)
                                : const Color(0xFFFFEBEE),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            settings.hasGeminiKey ? 'Active' : 'Missing',
                            style: TextStyle(
                              color: settings.hasGeminiKey
                                  ? const Color(0xFF1E8E3E)
                                  : const Color(0xFFD93025),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Elegant Compact Inline Input + Action Icons
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _geminiKeyController,
                            obscureText: _obscureGeminiKey,
                            style: const TextStyle(fontSize: 14),
                            decoration: InputDecoration(
                              hintText: settings.hasGeminiKey ? '••••••••••••••••••••' : 'Paste API Key...',
                              hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF8E8E93)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                              filled: true,
                              fillColor: const Color(0xFFF9F9FB),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(color: Color(0xFFE5E5EA)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(color: Color(0xFFE5E5EA)),
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureGeminiKey ? Icons.visibility_off : Icons.visibility,
                                  size: 18,
                                  color: const Color(0xFF8E8E93),
                                ),
                                onPressed: () => setState(() => _obscureGeminiKey = !_obscureGeminiKey),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Save Icon Button (iOS Blue Rounded)
                        Material(
                          color: const Color(0xFF007AFF),
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              final key = _geminiKeyController.text.trim();
                              if (key.isNotEmpty) {
                                await notifier.saveGeminiApiKey(key);
                                _geminiKeyController.clear();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Gemini API Key saved!')),
                                  );
                                }
                              }
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(9),
                              child: Icon(Icons.check_rounded, color: Colors.white, size: 20),
                            ),
                          ),
                        ),
                        if (settings.hasGeminiKey) ...[
                          const SizedBox(width: 6),
                          // Delete Icon Button (iOS Red Rounded)
                          Material(
                            color: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: const BorderSide(color: Color(0xFFFF3B30), width: 1),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () async {
                                await notifier.deleteGeminiApiKey();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Gemini Key removed')),
                                  );
                                }
                              },
                              child: const Padding(
                                padding: EdgeInsets.all(9),
                                child: Icon(Icons.delete_outline_rounded, color: Color(0xFFFF3B30), size: 20),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Test Connection Button Row
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _isTestingGeminiKey ? null : _testGeminiConnection,
                          icon: _isTestingGeminiKey
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.cable_rounded, size: 16),
                          label: Text(_isTestingGeminiKey ? 'Testing...' : 'Test Connection'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF007AFF),
                            side: const BorderSide(color: Color(0xFF007AFF)),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            minimumSize: const Size(0, 36),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        if (_geminiTestResult != null) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  _geminiTestResult == 'Verified'
                                      ? Icons.check_circle_rounded
                                      : Icons.error_outline_rounded,
                                  size: 16,
                                  color: _geminiTestResult == 'Verified'
                                      ? const Color(0xFF1E8E3E)
                                      : const Color(0xFFFF3B30),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _geminiTestResult!,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _geminiTestResult == 'Verified'
                                          ? const Color(0xFF1E8E3E)
                                          : const Color(0xFFFF3B30),
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Section 3: Groq Cloud API Configuration
          _buildSectionHeader('Groq Cloud API'),
          _buildGroupedCard(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.deepOrange.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.speed_rounded, color: Colors.deepOrange, size: 18),
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'Groq Llama 3.1 (Instant)',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: settings.hasGroqKey
                                ? const Color(0xFFE4F9E8)
                                : const Color(0xFFFFEBEE),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            settings.hasGroqKey ? 'Active' : 'Missing',
                            style: TextStyle(
                              color: settings.hasGroqKey
                                  ? const Color(0xFF1E8E3E)
                                  : const Color(0xFFD93025),
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Elegant Compact Inline Input + Action Icons
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _groqKeyController,
                            obscureText: _obscureGroqKey,
                            style: const TextStyle(fontSize: 14),
                            decoration: InputDecoration(
                              hintText: settings.hasGroqKey ? '••••••••••••••••••••' : 'Paste API Key...',
                              hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF8E8E93)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                              filled: true,
                              fillColor: const Color(0xFFF9F9FB),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(color: Color(0xFFE5E5EA)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(color: Color(0xFFE5E5EA)),
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureGroqKey ? Icons.visibility_off : Icons.visibility,
                                  size: 18,
                                  color: const Color(0xFF8E8E93),
                                ),
                                onPressed: () => setState(() => _obscureGroqKey = !_obscureGroqKey),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Save Icon Button (iOS Blue Rounded)
                        Material(
                          color: const Color(0xFF007AFF),
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              final key = _groqKeyController.text.trim();
                              if (key.isNotEmpty) {
                                await notifier.saveGroqApiKey(key);
                                _groqKeyController.clear();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Groq API Key saved!')),
                                  );
                                }
                              }
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(9),
                              child: Icon(Icons.check_rounded, color: Colors.white, size: 20),
                            ),
                          ),
                        ),
                        if (settings.hasGroqKey) ...[
                          const SizedBox(width: 6),
                          // Delete Icon Button (iOS Red Rounded)
                          Material(
                            color: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: const BorderSide(color: Color(0xFFFF3B30), width: 1),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () async {
                                await notifier.deleteGroqApiKey();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Groq Key removed')),
                                  );
                                }
                              },
                              child: const Padding(
                                padding: EdgeInsets.all(9),
                                child: Icon(Icons.delete_outline_rounded, color: Color(0xFFFF3B30), size: 20),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Test Connection Button Row
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _isTestingGroqKey ? null : _testGroqConnection,
                          icon: _isTestingGroqKey
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.cable_rounded, size: 16),
                          label: Text(_isTestingGroqKey ? 'Testing...' : 'Test Connection'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF007AFF),
                            side: const BorderSide(color: Color(0xFF007AFF)),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            minimumSize: const Size(0, 36),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        if (_groqTestResult != null) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  _groqTestResult == 'Verified'
                                      ? Icons.check_circle_rounded
                                      : Icons.error_outline_rounded,
                                  size: 16,
                                  color: _groqTestResult == 'Verified'
                                      ? const Color(0xFF1E8E3E)
                                      : const Color(0xFFFF3B30),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _groqTestResult!,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _groqTestResult == 'Verified'
                                          ? const Color(0xFF1E8E3E)
                                          : const Color(0xFFFF3B30),
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Section 4: Privacy & AI Consent
          _buildSectionHeader('Privacy & AI Consent'),
          _buildGroupedCard(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Google Gemini API Consent', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                          SizedBox(height: 2),
                          Text('Allow sending web metadata for note synthesis', style: TextStyle(fontSize: 12, color: Color(0xFF8E8E93))),
                        ],
                      ),
                    ),
                    CupertinoSwitch(
                      value: settings.geminiConsentGranted,
                      activeTrackColor: const Color(0xFF34C759),
                      onChanged: (val) => notifier.setGeminiConsent(val),
                    ),
                  ],
                ),
              ),
              _buildDivider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Groq Cloud API Consent', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                          SizedBox(height: 2),
                          Text('Allow fast synthesis on Groq LPU', style: TextStyle(fontSize: 12, color: Color(0xFF8E8E93))),
                        ],
                      ),
                    ),
                    CupertinoSwitch(
                      value: settings.groqConsentGranted,
                      activeTrackColor: const Color(0xFF34C759),
                      onChanged: (val) => notifier.setGroqConsent(val),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Section 5: Language Preference
          _buildSectionHeader('Language'),
          _buildGroupedCard(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Default Note Language', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: settings.language,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        filled: true,
                        fillColor: const Color(0xFFF9F9FB),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFE5E5EA)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFE5E5EA)),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'en', child: Text('English', style: TextStyle(fontSize: 14))),
                        DropdownMenuItem(value: 'hi', child: Text('Hindi (हिन्दी)', style: TextStyle(fontSize: 14))),
                        DropdownMenuItem(value: 'hinglish', child: Text('Hinglish (Conversational)', style: TextStyle(fontSize: 14))),
                      ],
                      onChanged: (val) {
                        if (val != null) notifier.setLanguage(val);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 32),
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'Developed with ',
                  style: TextStyle(fontSize: 13, color: Color(0xFF8E8E93)),
                ),
                const Icon(
                  Icons.favorite,
                  size: 14,
                  color: Color(0xFFFF3B30),
                ),
                const Text(
                  ' by Amitabh Baidehi',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF8E8E93),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
