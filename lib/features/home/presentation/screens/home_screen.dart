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
  String? _sharedCaptionFromClipboard;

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
      final extractedUrl = UrlUtils.extractFirstUrl(text);
      if (extractedUrl != null && UrlUtils.isValidWebUrl(extractedUrl)) {
        _urlController.text = extractedUrl;
        _onUrlChanged(extractedUrl);
        final extraText = UrlUtils.extractAccompanyingText(text, extractedUrl);
        if (extraText != null && extraText.isNotEmpty) {
          _sharedCaptionFromClipboard = extraText;
        }
      } else {
        _urlController.text = text.trim();
        _onUrlChanged(text.trim());
      }
    }
  }

  void _onAnalyze() {
    if (!_isValidUrl) return;
    final url = _urlController.text.trim();
    context.push(
      '/preview',
      extra: <String, dynamic>{
        'initialUrl': url,
        'sharedDescription': _sharedCaptionFromClipboard,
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
    final isDark = theme.brightness == Brightness.dark;
    final libraryState = ref.watch(libraryControllerProvider);

    // Dynamic category counts
    final recipeCount = libraryState.notes
        .where((n) => n.category.toLowerCase() == 'recipe')
        .length;
    final tripsCount = libraryState.notes.where((n) {
      final cat = n.category.toLowerCase();
      return cat == 'travel' || cat == 'trip';
    }).length;
    final techCount = libraryState.notes.where((n) {
      final cat = n.category.toLowerCase();
      return cat == 'directory' || cat.contains('tech') || cat.contains('tool');
    }).length;
    final productivityCount = libraryState.notes
        .where((n) => n.category.toLowerCase() == 'productivity')
        .length;
    final tutorialCount = libraryState.notes.where((n) {
      final cat = n.category.toLowerCase();
      return cat == 'tutorial' || cat == 'educational';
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
      backgroundColor: isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SizedBox(height: 4),
              // BRANDING HEADER & LOGO
              _buildBrandHeader(context, isDark),
              const SizedBox(height: 20),

              // URL INPUT & ANALYZE ACTION CARD
              _buildUrlInputSection(context, isDark),
              const SizedBox(height: 24),

              // CATEGORIES HEADER
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Explore Collections',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _openLibraryCategory('All'),
                    child: const Text(
                      'See All',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF007AFF),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // HORIZONTAL CATEGORIES
              SizedBox(
                height: 116,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  clipBehavior: Clip.none,
                  children: [
                    _buildCategoryCard(
                      title: 'Recipes',
                      count: recipeCount,
                      icon: Icons.restaurant_rounded,
                      accentColor: const Color(0xFFFF9500),
                      isDark: isDark,
                      onTap: () => _openLibraryCategory('Recipes'),
                    ),
                    const SizedBox(width: 12),
                    _buildCategoryCard(
                      title: 'Trips',
                      count: tripsCount,
                      icon: Icons.flight_takeoff_rounded,
                      accentColor: const Color(0xFF007AFF),
                      isDark: isDark,
                      onTap: () => _openLibraryCategory('Trips'),
                    ),
                    const SizedBox(width: 12),
                    _buildCategoryCard(
                      title: 'Tech & Tools',
                      count: techCount,
                      icon: Icons.code_rounded,
                      accentColor: const Color(0xFF5856D6),
                      isDark: isDark,
                      onTap: () => _openLibraryCategory('Tech & Tools'),
                    ),
                    const SizedBox(width: 12),
                    _buildCategoryCard(
                      title: 'Productivity',
                      count: productivityCount,
                      icon: Icons.bolt_rounded,
                      accentColor: const Color(0xFF34C759),
                      isDark: isDark,
                      onTap: () => _openLibraryCategory('Productivity'),
                    ),
                    const SizedBox(width: 12),
                    _buildCategoryCard(
                      title: 'Tutorials',
                      count: tutorialCount,
                      icon: Icons.school_rounded,
                      accentColor: const Color(0xFFAF52DE),
                      isDark: isDark,
                      onTap: () => _openLibraryCategory('Tutorials'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // RECENT NOTES HEADER
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'Recent Notes',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                    ),
                  ),
                  if (libraryState.notes.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${libraryState.notes.length} saved',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? const Color(0xFF8E8E93) : const Color(0xFF636366),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // RECENT NOTES LIST
              RecentNotesList(
                notes: libraryState.notes.take(6).toList(),
                onNoteTap: (note) async {
                  await context.push('/note/${note.id}');
                  await ref.read(libraryControllerProvider.notifier).loadNotes();
                },
              ),
              const SizedBox(height: 32),

              // BRAND FOOTER
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'Pinchly • Made with ',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? const Color(0xFF8E8E93) : const Color(0xFFA2A2A7),
                      ),
                    ),
                    const Icon(
                      Icons.favorite_rounded,
                      size: 13,
                      color: Color(0xFFFF3B30),
                    ),
                    Text(
                      ' by Amitabh Baidehi',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFF8E8E93) : const Color(0xFFA2A2A7),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // --- BRAND LOGO & HEADER COMPONENT ---
  Widget _buildBrandHeader(BuildContext context, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Pinchly Logo App Mark
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF007AFF),
                Color(0xFF5856D6),
                Color(0xFFAF52DE),
              ],
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF5856D6).withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Center(
            child: Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 26,
            ),
          ),
        ),
        const SizedBox(width: 14),
        // Brand Title & Tagline
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Pinchly',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF007AFF).withValues(alpha: isDark ? 0.25 : 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'AI BRAIN',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: Color(0xFF007AFF),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Extract actionable notes from video & web',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: isDark ? const Color(0xFF8E8E93) : const Color(0xFF636366),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- URL INPUT & ACTION COMPONENT ---
  Widget _buildUrlInputSection(BuildContext context, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA),
          width: 1.0,
        ),
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Inner text field container
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFF2F2F7),
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Row(
              children: [
                const Icon(
                  Icons.link_rounded,
                  color: Color(0xFF007AFF),
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _urlController,
                    style: TextStyle(
                      fontSize: 15,
                      color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                    ),
                    decoration: InputDecoration(
                      hintText: 'Paste video or webpage link...',
                      hintStyle: TextStyle(
                        fontSize: 14,
                        color: isDark ? const Color(0xFF8E8E93) : const Color(0xFF98989D),
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onChanged: _onUrlChanged,
                  ),
                ),
                if (_urlController.text.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _urlController.clear();
                      _onUrlChanged('');
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.cancel_rounded,
                        size: 18,
                        color: isDark ? const Color(0xFF8E8E93) : const Color(0xFFA2A2A7),
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                // Quick Paste Pill
                GestureDetector(
                  onTap: _pasteFromClipboard,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF3A3A3C) : Colors.white,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: isDark
                          ? []
                          : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.content_paste_rounded,
                          size: 14,
                          color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Paste',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_detectedPlatform != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const SizedBox(width: 4),
                const Icon(
                  Icons.check_circle_rounded,
                  size: 14,
                  color: Color(0xFF34C759),
                ),
                const SizedBox(width: 6),
                Text(
                  'Detected source: ',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? const Color(0xFF8E8E93) : const Color(0xFF636366),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF34C759).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _detectedPlatform!.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF34C759),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          // Analyze Button with Apple style elevation & gradient
          Container(
            height: 48,
            decoration: BoxDecoration(
              gradient: _isValidUrl
                  ? const LinearGradient(
                      colors: [Color(0xFF007AFF), Color(0xFF5856D6)],
                    )
                  : null,
              color: _isValidUrl
                  ? null
                  : (isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA)),
              borderRadius: BorderRadius.circular(14),
              boxShadow: _isValidUrl
                  ? [
                      BoxShadow(
                        color: const Color(0xFF007AFF).withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : [],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _isValidUrl ? _onAnalyze : null,
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 19,
                        color: _isValidUrl
                            ? Colors.white
                            : (isDark ? const Color(0xFF636366) : const Color(0xFF8E8E93)),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Analyze Content',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _isValidUrl
                              ? Colors.white
                              : (isDark ? const Color(0xFF636366) : const Color(0xFF8E8E93)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- SLEEK APPLE STYLE CATEGORY CARD ---
  Widget _buildCategoryCard({
    required String title,
    required int count,
    required IconData icon,
    required Color accentColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Container(
      width: 120,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA),
          width: 1.0,
        ),
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: isDark ? 0.22 : 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        icon,
                        color: accentColor,
                        size: 20,
                      ),
                    ),
                    Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      count == 1 ? '1 item' : '$count items',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? const Color(0xFF8E8E93) : const Color(0xFF8E8E93),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
