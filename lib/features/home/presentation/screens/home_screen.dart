import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../application/processing/share_intent_controller.dart';
import '../../../../core/utils/url_utils.dart';
import '../../../library/presentation/controllers/library_controller.dart';
import '../widgets/recent_notes_list.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final TextEditingController _urlController = TextEditingController();
  String? _detectedPlatform;
  bool _isValidUrl = false;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  void _onUrlChanged(String value) {
    final valid = UrlUtils.isValidWebUrl(value);
    setState(() {
      _isValidUrl = valid;
      _detectedPlatform = valid ? UrlUtils.detectPlatform(value) : null;
    });
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text != null && text.trim().isNotEmpty) {
      _urlController.text = text.trim();
      _onUrlChanged(text.trim());
    }
  }

  void _onAnalyze() {
    if (!_isValidUrl) return;
    final url = _urlController.text.trim();
    context.push(
      '/preview',
      extra: <String, dynamic>{
        'initialUrl': url,
        'sharedDescription': null,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final libraryState = ref.watch(libraryControllerProvider);

    // Listen for incoming share intents and navigate to preview
    ref.listen<ShareIntentState>(shareIntentProvider, (_, next) {
      if (next.sharedUrl != null && mounted) {
        final url = next.sharedUrl!;
        final rawText = next.rawSharedText;
        ref.read(shareIntentProvider.notifier).clearSharedContent();
        context.push(
          '/preview',
          extra: <String, dynamic>{
            'initialUrl': url,
            'sharedDescription': rawText != url ? rawText : null,
          },
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('NoteLoom'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Capture and transform video content into structured notes',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _urlController,
              decoration: InputDecoration(
                hintText: 'Paste video or webpage URL (e.g. YouTube)',
                prefixIcon: const Icon(Icons.link),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.content_paste),
                  onPressed: _pasteFromClipboard,
                  tooltip: 'Paste from clipboard',
                ),
              ),
              onChanged: _onUrlChanged,
            ),
            if (_detectedPlatform != null) ...[
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Icon(
                    Icons.check_circle_outline,
                    size: 16,
                    color: colorScheme.secondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Detected Platform: $_detectedPlatform',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _isValidUrl ? _onAnalyze : null,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Analyze URL'),
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Recent notes',
                  style: theme.textTheme.titleLarge,
                ),
                if (libraryState.notes.isNotEmpty)
                  Text(
                    '${libraryState.notes.length} saved',
                    style: theme.textTheme.labelMedium,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            RecentNotesList(
              notes: libraryState.notes.take(5).toList(),
              onNoteTap: (note) async {
                await context.push('/note/${note.id}');
                await ref.read(libraryControllerProvider.notifier).loadNotes();
              },
            ),
          ],
        ),
      ),
    );
  }
}
