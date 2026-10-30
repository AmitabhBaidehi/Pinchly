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
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) {
        await ref.read(libraryControllerProvider.notifier).loadNotes();
      }
    });
  }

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

  void _openLibraryCategory(String category) {
    ref.read(libraryControllerProvider.notifier).setCategory(category);
    context.go('/library');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final libraryState = ref.watch(libraryControllerProvider);

    final recipeCount = libraryState.notes
        .where((n) => n.category.toLowerCase() == 'recipe')
        .length;
    final tripsCount = libraryState.notes.where((n) {
      final cat = n.category.toLowerCase();
      return cat == 'travel' || cat == 'trip';
    }).length;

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
        title: const Text('Pinchly'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Pinch the good stuff from videos and web pages',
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
            const SizedBox(height: 24),
            // Two large category cards: Recipes (coral) and Trips (dusk purple) with frosted glass aesthetic
            Row(
              children: <Widget>[
                Expanded(
                  child: InkWell(
                    key: const Key('home_recipes_card'),
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => _openLibraryCategory('Recipes'),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: theme.brightness == Brightness.light
                              ? [
                                  const Color(0xFFFF6B4A).withValues(alpha: 0.16),
                                  const Color(0xFFFFB26B).withValues(alpha: 0.08),
                                ]
                              : [
                                  const Color(0xFFFF6B4A).withValues(alpha: 0.22),
                                  const Color(0xFF3B214C).withValues(alpha: 0.45),
                                ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: theme.brightness == Brightness.light
                              ? Colors.white
                              : const Color(0xFFFF6B4A).withValues(alpha: 0.4),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF6B4A).withValues(alpha: 0.12),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFF6B4A), Color(0xFFFF8E72)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFF6B4A).withValues(alpha: 0.35),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.restaurant_menu,
                              color: Color(0xFF231530),
                              size: 24,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Recipes',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$recipeCount saved',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: InkWell(
                    key: const Key('home_trips_card'),
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => _openLibraryCategory('Trips'),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: theme.brightness == Brightness.light
                              ? [
                                  const Color(0xFF7A5C99).withValues(alpha: 0.16),
                                  const Color(0xFFD5B6F0).withValues(alpha: 0.08),
                                ]
                              : [
                                  const Color(0xFFB79ADB).withValues(alpha: 0.22),
                                  const Color(0xFF2E2040).withValues(alpha: 0.5),
                                ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: theme.brightness == Brightness.light
                              ? Colors.white
                              : const Color(0xFFB79ADB).withValues(alpha: 0.4),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF7A5C99).withValues(alpha: 0.12),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: theme.brightness == Brightness.light
                                    ? [const Color(0xFF7A5C99), const Color(0xFF9678B5)]
                                    : [const Color(0xFFB79ADB), const Color(0xFFD5B6F0)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF7A5C99).withValues(alpha: 0.35),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.place,
                              color: theme.brightness == Brightness.light
                                  ? Colors.white
                                  : const Color(0xFF231530),
                              size: 24,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Trips',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$tripsCount saved',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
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
            const SizedBox(height: 32),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'Developed with ',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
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
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
