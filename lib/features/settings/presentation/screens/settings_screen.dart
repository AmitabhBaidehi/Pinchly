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
      _geminiTestResult = res.isSuccess ? 'Success: Gemini API connection verified!' : 'Error: ${res.error}';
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
      _groqTestResult = res.isSuccess ? 'Success: Groq API connection verified!' : 'Error: ${res.error}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: <Widget>[
          // 1. AI Generation Mode (Gemini / Groq / Smart Auto / Offline)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.psychology_outlined),
                      const SizedBox(width: 8),
                      Text('AI Provider Mode', style: theme.textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<AiProviderMode>(
                    initialValue: settings.aiMode,
                    decoration: const InputDecoration(border: OutlineInputBorder()),
                    items: AiProviderMode.values.map((mode) {
                      return DropdownMenuItem(
                        value: mode,
                        child: Text(mode.displayName),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) notifier.setAiMode(val);
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Smart Auto: short text -> Groq (fast), long transcript -> Gemini, falls back once if one fails.',
                    style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                  if (settings.aiMode == AiProviderMode.offline) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Local model is not installed. Offline mode will block remote calls.',
                      style: theme.textTheme.bodySmall?.copyWith(color: Colors.orange.shade800),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 2. Google Gemini API Configuration
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.key_outlined, color: Colors.blue),
                      const SizedBox(width: 8),
                      Text('Google Gemini API', style: theme.textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text('Key status: ', style: theme.textTheme.bodyMedium),
                      Chip(
                        label: Text(settings.hasGeminiKey ? 'Configured' : 'Not Configured'),
                        backgroundColor: settings.hasGeminiKey ? Colors.green.shade100 : Colors.red.shade100,
                        labelStyle: TextStyle(
                          color: settings.hasGeminiKey ? Colors.green.shade900 : Colors.red.shade900,
                          fontWeight: FontWeight.bold,
                        ),
                        side: BorderSide.none,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _geminiKeyController,
                    obscureText: _obscureGeminiKey,
                    decoration: InputDecoration(
                      labelText: 'Enter Gemini API Key',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(_obscureGeminiKey ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _obscureGeminiKey = !_obscureGeminiKey),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      FilledButton(
                        onPressed: () async {
                          final key = _geminiKeyController.text.trim();
                          if (key.isNotEmpty) {
                            await notifier.saveGeminiApiKey(key);
                            _geminiKeyController.clear();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Gemini API Key securely saved!')),
                              );
                            }
                          }
                        },
                        child: const Text('Save Key'),
                      ),
                      const SizedBox(width: 8),
                      if (settings.hasGeminiKey)
                        OutlinedButton(
                          onPressed: () async {
                            await notifier.deleteGeminiApiKey();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Gemini API Key deleted')),
                              );
                            }
                          },
                          child: const Text('Delete Key'),
                        ),
                    ],
                  ),
                  const Divider(height: 24),
                  TextField(
                    controller: _geminiModelController,
                    decoration: const InputDecoration(
                      labelText: 'Gemini Model ID',
                      hintText: defaultGeminiModel,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) => notifier.setGeminiModelId(val),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _isTestingGeminiKey ? null : _testGeminiConnection,
                    icon: _isTestingGeminiKey
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.network_check),
                    label: const Text('Test Connection'),
                  ),
                  if (_geminiTestResult != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _geminiTestResult!,
                      style: TextStyle(
                        color: _geminiTestResult!.startsWith('Success') ? Colors.green.shade800 : colorScheme.error,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 3. Groq API Configuration
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.flash_on, color: Colors.deepOrange),
                      const SizedBox(width: 8),
                      Text('Groq API Configuration', style: theme.textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text('Key status: ', style: theme.textTheme.bodyMedium),
                      Chip(
                        label: Text(settings.hasGroqKey ? 'Configured' : 'Not Configured'),
                        backgroundColor: settings.hasGroqKey ? Colors.green.shade100 : Colors.red.shade100,
                        labelStyle: TextStyle(
                          color: settings.hasGroqKey ? Colors.green.shade900 : Colors.red.shade900,
                          fontWeight: FontWeight.bold,
                        ),
                        side: BorderSide.none,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _groqKeyController,
                    obscureText: _obscureGroqKey,
                    decoration: InputDecoration(
                      labelText: 'Enter Groq API Key',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(_obscureGroqKey ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _obscureGroqKey = !_obscureGroqKey),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      FilledButton(
                        onPressed: () async {
                          final key = _groqKeyController.text.trim();
                          if (key.isNotEmpty) {
                            await notifier.saveGroqApiKey(key);
                            _groqKeyController.clear();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Groq API Key securely saved!')),
                              );
                            }
                          }
                        },
                        child: const Text('Save Key'),
                      ),
                      const SizedBox(width: 8),
                      if (settings.hasGroqKey)
                        OutlinedButton(
                          onPressed: () async {
                            await notifier.deleteGroqApiKey();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Groq API Key deleted')),
                              );
                            }
                          },
                          child: const Text('Delete Key'),
                        ),
                    ],
                  ),
                  const Divider(height: 24),
                  TextField(
                    controller: _groqModelController,
                    decoration: const InputDecoration(
                      labelText: 'Groq Model ID',
                      hintText: defaultGroqModel,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) => notifier.setGroqModelId(val),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _isTestingGroqKey ? null : _testGroqConnection,
                    icon: _isTestingGroqKey
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.network_check),
                    label: const Text('Test Connection'),
                  ),
                  if (_groqTestResult != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _groqTestResult!,
                      style: TextStyle(
                        color: _groqTestResult!.startsWith('Success') ? Colors.green.shade800 : colorScheme.error,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 4. Privacy & Per-Provider AI Consent
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.privacy_tip_outlined),
                      const SizedBox(width: 8),
                      Text('Privacy & Cloud AI Consent', style: theme.textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    title: const Text('Always allow sending content to Google Gemini API'),
                    subtitle: const Text('Sends title, description, and transcripts to Google for synthesis.'),
                    value: settings.geminiConsentGranted,
                    onChanged: (val) => notifier.setGeminiConsent(val),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text('Always allow sending content to Groq API'),
                    subtitle: const Text('Sends title, description, and transcripts to Groq Cloud for fast synthesis.'),
                    value: settings.groqConsentGranted,
                    onChanged: (val) => notifier.setGroqConsent(val),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 5. Default Output Language
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.language_outlined),
                      const SizedBox(width: 8),
                      Text('Default Language', style: theme.textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: settings.language,
                    decoration: const InputDecoration(border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'en', child: Text('English')),
                      DropdownMenuItem(value: 'hi', child: Text('Hindi (Devanagari)')),
                      DropdownMenuItem(value: 'hinglish', child: Text('Hinglish (Hindi in Latin script)')),
                    ],
                    onChanged: (val) {
                      if (val != null) notifier.setLanguage(val);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Developed with ',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                  ),
                ),
                const Icon(
                  Icons.favorite,
                  size: 14,
                  color: Color(0xFFFF6B4A),
                ),
                Text(
                  ' by Amitabh Baidehi',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurfaceVariant,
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
