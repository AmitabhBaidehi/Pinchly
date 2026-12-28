import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../../../../app/providers.dart';
import '../../../../application/usecases/analyze_url_use_case.dart';
import '../../../../application/usecases/generate_note_use_case.dart';
import '../../../../core/errors/error_messages.dart';
import '../../../../core/utils/url_utils.dart';
import '../../../../data/extractors/manual_content_extractor.dart';
import '../../../../domain/entities/content_classifier.dart';
import '../../../../domain/entities/extracted_content.dart';
import '../../../../domain/entities/note.dart';
import '../../../../domain/entities/note_markdown_renderer.dart';
import '../../../../domain/entities/note_schema.dart';
import '../../../../domain/entities/processing_state.dart';
import '../../../library/presentation/controllers/library_controller.dart';
import '../../../settings/presentation/controllers/settings_controller.dart';
import '../widgets/duplicate_url_dialog.dart';

class ContentPreviewScreen extends ConsumerStatefulWidget {
  final String initialUrl;
  final String? sharedDescription;

  const ContentPreviewScreen({
    required this.initialUrl,
    this.sharedDescription,
    super.key,
  });

  @override
  ConsumerState<ContentPreviewScreen> createState() => _ContentPreviewScreenState();
}

class _ContentPreviewScreenState extends ConsumerState<ContentPreviewScreen> {
  late TextEditingController _urlController;
  late String _currentUrl;
  late String _normalizedUrl;
  late String _detectedPlatform;

  ProcessingState _processingState = ProcessingState.received;
  ExtractedContent? _extractedContent;
  String? _extractionError;
  bool _isSaving = false;
  CancelToken? _cancelToken;

  // Phase 3: AI options & draft
  NoteCategory? _selectedCategory;
  NoteLanguage? _selectedLanguage;
  NoteSchema? _draftNote;
  String? _usedProvider;
  bool _isFallback = false;
  String? _fallbackReason;
  bool _isGenerating = false;
  String? _aiError;
  bool _consentGivenThisSession = false;

  @override
  void initState() {
    super.initState();
    _currentUrl = widget.initialUrl;
    _urlController = TextEditingController(text: _currentUrl);
    _recomputeUrlDetails(_currentUrl);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startExtraction();
    });
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    _urlController.dispose();
    super.dispose();
  }

  void _recomputeUrlDetails(String url) {
    _normalizedUrl = UrlUtils.normalizeUrl(url);
    _detectedPlatform = UrlUtils.detectPlatform(url);
  }

  Future<void> _startExtraction() async {
    _cancelToken?.cancel();
    _cancelToken = CancelToken();

    setState(() {
      _extractionError = null;
      _extractedContent = null;
      _draftNote = null;
      _aiError = null;
    });

    final useCase = ref.read(analyzeUrlUseCaseProvider);
    final result = await useCase.execute(
      rawUrl: _currentUrl,
      onStateChange: (state) {
        if (mounted) {
          setState(() => _processingState = state);
        }
      },
      cancelToken: _cancelToken,
    );

    if (!mounted) return;

    if (result.isOk) {
      var content = result.value;
      if (widget.sharedDescription != null && widget.sharedDescription!.isNotEmpty) {
        if (content.description == null || content.description!.isEmpty) {
          final origins = Map<String, ContentFieldOrigin>.from(content.fieldOrigins);
          origins['description'] = ContentFieldOrigin.userProvided;
          content = content.copyWith(
            description: widget.sharedDescription,
            fieldOrigins: origins,
          );
        }
      }
      setState(() {
        _extractedContent = content;
        // Auto-classify category suggestion
        const classifier = ContentClassifier();
        final classification = classifier.classifyHeuristic(
          title: content.title,
          description: content.description,
          bodyText: content.bodyText,
          transcriptText: content.transcriptText,
        );
        _selectedCategory ??= classification.category;
      });
    } else {
      setState(() {
        _extractionError = result.error;
      });
    }
  }

  bool get _hasExtractableText {
    final c = _extractedContent;
    if (c == null) return false;
    final hasTranscript = c.transcriptText != null && c.transcriptText!.trim().isNotEmpty;
    final hasBody = c.bodyText != null && c.bodyText!.trim().isNotEmpty;
    final hasDesc = c.description != null && c.description!.trim().isNotEmpty;
    return hasTranscript || hasBody || hasDesc;
  }

  Future<void> _handleGenerateNote() async {
    final content = _extractedContent;
    if (content == null || !_hasExtractableText) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No text content available to generate a note. Please paste text first.')),
      );
      return;
    }

    final settings = ref.read(settingsProvider);

    // If offline mode, report blocked
    if (settings.aiMode == AiProviderMode.offline) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(ErrorMessages.offlineModeBlocked)),
      );
      return;
    }

    // Check if at least one key is configured
    if (!settings.hasGeminiKey && !settings.hasGroqKey) {
      _showApiKeyMissingDialog();
      return;
    }

    setState(() {
      _isGenerating = true;
      _aiError = null;
      _draftNote = null;
      _usedProvider = null;
      _isFallback = false;
      _fallbackReason = null;
    });

    final useCase = ref.read(generateNoteUseCaseProvider);
    final params = GenerateNoteParams(
      content: content,
      categoryOverride: _selectedCategory,
      languageOverride: _selectedLanguage,
      consentGivenThisSession: _consentGivenThisSession,
    );

    final result = await useCase.execute(
      params: params,
      settings: ref.read(settingsProvider),
      onStateChange: (state) {
        if (mounted) setState(() => _processingState = state);
      },
      onEnsureConsent: (providerName) async {
        final action = await _showConsentDialog(providerName);
        if (action == null || action == 'cancel') {
          return false;
        }
        if (action == 'always') {
          if (providerName == 'groq') {
            await ref.read(settingsProvider.notifier).setGroqConsent(true);
          } else {
            await ref.read(settingsProvider.notifier).setGeminiConsent(true);
          }
        } else if (action == 'once') {
          _consentGivenThisSession = true;
        }
        return true;
      },
      onProviderSelected: (decision) {
        if (mounted) {
          setState(() {
            _usedProvider = decision.providerName;
            _isFallback = decision.isFallback;
            _fallbackReason = decision.fallbackReason;
          });
          if (decision.isFallback) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Falling back to ${decision.providerName.toUpperCase()}: ${decision.fallbackReason ?? "Primary provider error"}',
                ),
                duration: const Duration(seconds: 4),
              ),
            );
          }
        }
      },
      cancelToken: _cancelToken,
    );

    if (!mounted) return;
    setState(() => _isGenerating = false);

    if (result.isSuccess) {
      final genResult = result.data!;
      setState(() {
        _draftNote = genResult.schema;
        _usedProvider = genResult.usedProvider;
        _isFallback = genResult.isFallback;
        _fallbackReason = genResult.fallbackReason;
      });
    } else {
      setState(() {
        _aiError = result.error;
      });
    }
  }

  Future<String?> _showConsentDialog(String providerName) {
    final providerTitle = providerName == 'groq' ? 'Groq Cloud AI' : 'Google Gemini AI';
    final providerVendor = providerName == 'groq' ? "Groq's OpenAI-compatible API" : "Google's Gemini API";

    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.privacy_tip_outlined, color: Colors.indigo),
              const SizedBox(width: 8),
              Text('$providerTitle Consent'),
            ],
          ),
          content: Text(
            'Pinchly will send this resource\'s title, description, and transcript text to $providerVendor to generate structured notes.\n\nNo personal accounts, credentials, or tracking identifiers are transmitted.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('cancel'),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop('once'),
              child: const Text('Allow Once'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('always'),
              child: const Text('Always Allow'),
            ),
          ],
        );
      },
    );
  }

  void _showApiKeyMissingDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('API Key Required'),
        content: const Text('No active AI provider API key is configured. Please enter your Gemini or Groq API key in Settings.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              context.push('/settings');
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSaveNote({bool forceSourceBookmark = false}) async {
    if (!UrlUtils.isValidWebUrl(_currentUrl)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(ErrorMessages.invalidUrl)),
      );
      return;
    }

    setState(() => _isSaving = true);
    final repo = ref.read(noteRepositoryProvider);

    // Duplicate detection check
    final dupResult = await repo.findNoteBySourceUrl(_normalizedUrl);
    final existingNote = dupResult.data;

    if (existingNote != null && mounted) {
      setState(() => _isSaving = false);
      final action = await DuplicateUrlDialog.show(
        context,
        originalTitle: existingNote.title,
        normalizedUrl: _normalizedUrl,
      );

      if (!mounted) return;
      if (action == DuplicateDialogAction.openExisting) {
        context.go('/note/${existingNote.id}');
        return;
      } else if (action == DuplicateDialogAction.cancel || action == null) {
        return;
      }
      setState(() => _isSaving = true);
    }

    final now = DateTime.now();
    final content = forceSourceBookmark ? null : _extractedContent;
    final draft = forceSourceBookmark ? null : _draftNote;

    final String title;
    final String category;
    final String summary;
    final String contentJson;
    final String contentMarkdown;
    final String aiProvider;
    final String extractionStatus;

    if (draft != null) {
      title = draft.title;
      category = draft.category.displayName;
      summary = draft.summary;
      contentJson = jsonEncode(draft.toJson());
      const renderer = NoteMarkdownRenderer();
      contentMarkdown = renderer.render(draft);
      aiProvider = _usedProvider ?? draft.generationMetadata.provider;
      extractionStatus = content?.status.name ?? 'completed';
    } else {
      title = (content != null && content.title.isNotEmpty)
          ? content.title
          : UrlUtils.extractHostOrTitle(_currentUrl);
      category = _selectedCategory?.displayName ?? 'General';
      aiProvider = 'none';
      extractionStatus = forceSourceBookmark
          ? 'not_extracted'
          : (content?.status.name ?? 'not_extracted');

      final mdBuffer = StringBuffer();
      mdBuffer.writeln('# $title\n');
      mdBuffer.writeln('Source: $_currentUrl\n');
      if (!forceSourceBookmark) {
        if (content?.description != null && content!.description!.isNotEmpty) {
          final originTag = content.fieldOrigins['description'] == ContentFieldOrigin.userProvided
              ? ' (Added by you)'
              : '';
          mdBuffer.writeln('## Description$originTag\n${content.description}\n');
        }
        if (content?.transcriptText != null && content!.transcriptText!.isNotEmpty) {
          final originTag = content.fieldOrigins['transcriptText'] == ContentFieldOrigin.userProvided
              ? ' (Added by you)'
              : '';
          mdBuffer.writeln('## Transcript$originTag\n${content.transcriptText}\n');
        } else if (content?.bodyText != null && content!.bodyText!.isNotEmpty) {
          final originTag = content.fieldOrigins['bodyText'] == ContentFieldOrigin.userProvided
              ? ' (Added by you)'
              : '';
          mdBuffer.writeln('## Page Text$originTag\n${content.bodyText}\n');
        } else if (widget.sharedDescription != null && widget.sharedDescription!.isNotEmpty) {
          mdBuffer.writeln('## Shared Context (Added by you)\n${widget.sharedDescription}\n');
        }
      } else if (widget.sharedDescription != null && widget.sharedDescription!.isNotEmpty) {
        mdBuffer.writeln('## Shared Context\n${widget.sharedDescription}\n');
      }

      summary = content?.description ?? widget.sharedDescription ?? 'Source note from $_detectedPlatform';
      contentJson = '{}';
      contentMarkdown = mdBuffer.toString().trim();
    }

    final note = Note(
      id: const Uuid().v4(),
      title: title,
      category: category,
      summary: summary,
      contentJson: contentJson,
      contentMarkdown: contentMarkdown,
      sourceUrl: _normalizedUrl,
      sourcePlatform: _detectedPlatform,
      extractionStatus: extractionStatus,
      aiProvider: aiProvider,
      createdAt: now,
      updatedAt: now,
    );

    final saveResult = await repo.saveNote(
      note,
      extractedContent: content,
      generatedMarkdown: draft != null ? contentMarkdown : null,
      generatedJson: draft != null ? contentJson : null,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    saveResult.when(
      success: (_) {
        ref.read(libraryControllerProvider.notifier).loadNotes();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Note saved successfully!')),
        );
        context.go('/note/${note.id}');
      },
      failure: (err) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${ErrorMessages.saveFailed}: $err')),
        );
      },
    );
  }

  void _showPasteTextBottomSheet() {
    final titleController = TextEditingController(text: _extractedContent?.title ?? '');
    final textController = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (bottomSheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16.0,
            right: 16.0,
            top: 24.0,
            bottom: MediaQuery.of(bottomSheetContext).viewInsets.bottom + 24.0,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: [
                  const Icon(Icons.paste, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Paste Transcript / Manual Text (Added by you)',
                    style: Theme.of(bottomSheetContext).textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: textController,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Paste text or transcript here...',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  final text = textController.text.trim();
                  if (text.isEmpty) {
                    Navigator.of(bottomSheetContext).pop();
                    return;
                  }

                  const manualExtractor = ManualContentExtractor();
                  final manualContent = manualExtractor.createFromUserText(
                    title: titleController.text.trim().isNotEmpty
                        ? titleController.text.trim()
                        : (_extractedContent?.title ?? UrlUtils.extractHostOrTitle(_currentUrl)),
                    bodyText: text,
                    transcriptText: _detectedPlatform.toLowerCase() == 'youtube' ? text : null,
                    description: _extractedContent?.description,
                    sourceUrl: _normalizedUrl,
                  );

                  setState(() {
                    _extractedContent = manualContent;
                    _processingState = ProcessingState.completed;
                    _extractionError = null;
                  });

                  Navigator.of(bottomSheetContext).pop();
                },
                child: const Text('Add to Preview (Marked as User-Provided)'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickAndOcrScreenshot() async {
    try {
      final picker = ImagePicker();
      final image = await picker.pickImage(source: ImageSource.gallery);
      if (image == null) return;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reading text from screenshot with OCR...')),
      );

      final inputImage = InputImage.fromFilePath(image.path);
      final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final recognizedText = await textRecognizer.processImage(inputImage);
      await textRecognizer.close();

      final ocrResult = recognizedText.text.trim();
      if (ocrResult.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No readable text found in this screenshot.')),
        );
        return;
      }

      if (!mounted) return;
      final existingBody = _extractedContent?.bodyText ?? '';
      final updatedBody = existingBody.isNotEmpty
          ? '$existingBody\n\n[OCR Text from Video Screenshot]:\n$ocrResult'
          : '[OCR Text from Video Screenshot]:\n$ocrResult';

      const manualExtractor = ManualContentExtractor();
      final updatedContent = manualExtractor.createFromUserText(
        title: _extractedContent?.title ?? UrlUtils.extractHostOrTitle(_currentUrl),
        bodyText: updatedBody,
        description: _extractedContent?.description,
        sourceUrl: _normalizedUrl,
      );

      setState(() {
        _extractedContent = updatedContent;
        _processingState = ProcessingState.completed;
        _extractionError = null;

        // Auto-classify category if not set
        const classifier = ContentClassifier();
        final classification = classifier.classifyHeuristic(
          title: updatedContent.title,
          description: updatedContent.description,
          bodyText: updatedContent.bodyText,
          transcriptText: updatedContent.transcriptText,
        );
        _selectedCategory ??= classification.category;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Extracted ${ocrResult.split('\n').length} lines from screenshot!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('OCR failed: $e')),
      );
    }
  }

  void _showEditUrlDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final editController = TextEditingController(text: _currentUrl);
        return AlertDialog(
          title: const Text('Edit URL'),
          content: TextField(
            controller: editController,
            decoration: const InputDecoration(hintText: 'https://...'),
            autofocus: true,
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final newUrl = editController.text.trim();
                if (UrlUtils.isValidWebUrl(newUrl)) {
                  setState(() {
                    _currentUrl = newUrl;
                    _urlController.text = newUrl;
                    _recomputeUrlDetails(newUrl);
                  });
                  Navigator.of(dialogContext).pop();
                  _startExtraction();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text(ErrorMessages.invalidUrl)),
                  );
                }
              },
              child: const Text('Update & Re-analyze'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatusChip(ThemeData theme) {
    Color chipColor;
    Color textColor;
    String label;
    IconData icon;

    if (_processingState != ProcessingState.completed && _processingState != ProcessingState.failed) {
      chipColor = theme.colorScheme.primaryContainer;
      textColor = theme.colorScheme.onPrimaryContainer;
      label = _processingState.displayName;
      icon = Icons.hourglass_top;
    } else if (_extractedContent != null) {
      switch (_extractedContent!.status) {
        case ExtractionStatus.full:
          chipColor = Colors.green.shade100;
          textColor = Colors.green.shade900;
          label = 'Full Extraction';
          icon = Icons.check_circle;
          break;
        case ExtractionStatus.partial:
          chipColor = Colors.orange.shade100;
          textColor = Colors.orange.shade900;
          label = 'Partial (Metadata & Text)';
          icon = Icons.info;
          break;
        case ExtractionStatus.metadataOnly:
          chipColor = Colors.amber.shade100;
          textColor = Colors.amber.shade900;
          label = 'Metadata Only';
          icon = Icons.tag;
          break;
        case ExtractionStatus.loginRequired:
          chipColor = Colors.purple.shade100;
          textColor = Colors.purple.shade900;
          label = 'Login Required';
          icon = Icons.lock;
          break;
        case ExtractionStatus.unavailable:
          chipColor = Colors.grey.shade300;
          textColor = Colors.black87;
          label = 'Content Unavailable';
          icon = Icons.block;
          break;
        case ExtractionStatus.userProvided:
          chipColor = Colors.teal.shade100;
          textColor = Colors.teal.shade900;
          label = 'User Provided';
          icon = Icons.person;
          break;
        default:
          chipColor = Colors.red.shade100;
          textColor = Colors.red.shade900;
          label = 'Extraction Incomplete';
          icon = Icons.warning;
      }
    } else {
      chipColor = Colors.red.shade100;
      textColor = Colors.red.shade900;
      label = 'Failed';
      icon = Icons.error_outline;
    }

    return Chip(
      avatar: Icon(icon, size: 16, color: textColor),
      label: Text(label, style: TextStyle(color: textColor, fontWeight: FontWeight.bold)),
      backgroundColor: chipColor,
      side: BorderSide.none,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final settings = ref.watch(settingsProvider);

    final isExtracting = _processingState != ProcessingState.completed &&
        _processingState != ProcessingState.failed &&
        !_isGenerating;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Content Preview'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Retry extraction',
            onPressed: (isExtracting || _isGenerating) ? null : _startExtraction,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // 1. Source URL & detected platform Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _detectedPlatform,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildStatusChip(theme),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.edit, size: 20),
                            onPressed: _showEditUrlDialog,
                            tooltip: 'Edit URL',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('Source URL', style: theme.textTheme.labelMedium),
                    const SizedBox(height: 4),
                    Text(
                      _currentUrl,
                      style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.primary),
                    ),
                    if (_normalizedUrl != _currentUrl) ...[
                      const SizedBox(height: 8),
                      Text('Clean URL (tracking stripped)', style: theme.textTheme.labelMedium),
                      const SizedBox(height: 2),
                      Text(_normalizedUrl, style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
            ),

            if (isExtracting || _isGenerating) ...[
              const SizedBox(height: 16),
              Card(
                color: colorScheme.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Row(
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Stage: ${_processingState.displayName}',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _isGenerating
                                  ? 'Synthesizing verified structured note via Gemini AI...'
                                  : 'Retrieving accessible web content without remote servers...',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            if (_extractionError != null) ...[
              const SizedBox(height: 16),
              Card(
                color: theme.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: theme.colorScheme.onErrorContainer),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _extractionError!,
                          style: TextStyle(color: theme.colorScheme.onErrorContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            if (_aiError != null) ...[
              const SizedBox(height: 16),
              Card(
                color: theme.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.error_outline, color: theme.colorScheme.onErrorContainer),
                          const SizedBox(width: 8),
                          Text('AI Generation Failed', style: TextStyle(color: theme.colorScheme.onErrorContainer, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _aiError!,
                        style: TextStyle(color: theme.colorScheme.onErrorContainer),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          FilledButton.tonal(
                            onPressed: _handleGenerateNote,
                            child: const Text('Retry AI Generation'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () => context.push('/settings'),
                            child: const Text('Settings'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // 2. Extracted Content Review Card
            if (_extractedContent != null) ...[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (_extractedContent!.thumbnailUrl != null &&
                          _extractedContent!.thumbnailUrl!.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            _extractedContent!.thumbnailUrl!,
                            height: 180,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (ctx, err, stack) => Container(
                              height: 120,
                              color: colorScheme.surfaceContainerHighest,
                              alignment: Alignment.center,
                              child: Icon(Icons.image_not_supported, size: 40, color: colorScheme.outline),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Text(
                        _extractedContent!.title,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      if (_extractedContent!.author != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'By ${_extractedContent!.author}',
                          style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.secondary),
                        ),
                      ],
                      if (_extractedContent!.durationSeconds != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Duration: ${(_extractedContent!.durationSeconds! / 60).toStringAsFixed(1)} min',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                      if (_extractedContent!.links.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Discovered Links: ${_extractedContent!.links.length}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                      const Divider(height: 24),
                      if (_extractedContent!.description != null &&
                          _extractedContent!.description!.isNotEmpty) ...[
                        Text(
                          'Description',
                          style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _extractedContent!.description!,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_extractedContent!.transcriptText != null &&
                          _extractedContent!.transcriptText!.isNotEmpty) ...[
                        Row(
                          children: [
                            const Icon(Icons.subtitles, size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'Transcript Available (${_extractedContent!.transcriptText!.length} chars)',
                              style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _extractedContent!.transcriptText!,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ] else if (_extractedContent!.bodyText != null &&
                          _extractedContent!.bodyText!.isNotEmpty) ...[
                        Row(
                          children: [
                            const Icon(Icons.article, size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'Body Text Extracted (${_extractedContent!.bodyText!.length} chars)',
                              style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _extractedContent!.bodyText!,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                      if (_extractedContent!.warnings.isNotEmpty) ...[
                        const Divider(height: 24),
                        ..._extractedContent!.warnings.map(
                          (w) => Padding(
                            padding: const EdgeInsets.only(bottom: 6.0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.warning_amber, size: 16, color: Colors.orange),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    w,
                                    style: theme.textTheme.bodySmall?.copyWith(color: Colors.orange.shade800),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 16),
            if (!_hasExtractableText) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3CD),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFFEEBA)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded, color: Color(0xFF856404), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Social Media Caption Required',
                            style: TextStyle(
                              color: Color(0xFF856404),
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Instagram & Facebook restrict auto-crawlers. Tap below to paste the post caption so AI can generate recipes, ingredients, and travel tips.',
                            style: TextStyle(
                              color: Color(0xFF856404),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            FilledButton.icon(
              onPressed: _showPasteTextBottomSheet,
              style: !_hasExtractableText
                  ? FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF007AFF),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    )
                  : OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
              icon: const Icon(Icons.content_paste_rounded),
              label: Text(
                !_hasExtractableText
                    ? 'Paste Post Caption / Transcript'
                    : 'Edit / Paste Additional Text',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _pickAndOcrScreenshot,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                side: const BorderSide(color: Color(0xFF007AFF), width: 1.2),
              ),
              icon: const Icon(Icons.document_scanner_rounded, color: Color(0xFF007AFF)),
              label: const Text(
                'Scan Video Screenshot (OCR Text)',
                style: TextStyle(
                  color: Color(0xFF007AFF),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            // 3. AI Note Configuration & Generation
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.auto_awesome, color: Colors.indigo),
                            const SizedBox(width: 8),
                            Text('AI Generation Settings', style: theme.textTheme.titleMedium),
                          ],
                        ),
                        Chip(
                          label: Text(_usedProvider != null
                              ? 'USED: ${_usedProvider!.toUpperCase()}'
                              : 'MODE: ${settings.aiMode.code.toUpperCase()}'),
                          side: BorderSide.none,
                          backgroundColor: colorScheme.surfaceContainerHighest,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<NoteCategory>(
                      initialValue: _selectedCategory ?? NoteCategory.general,
                      decoration: const InputDecoration(
                        labelText: 'Note Type / Template',
                        border: OutlineInputBorder(),
                      ),
                      items: NoteCategory.values.map((cat) {
                        return DropdownMenuItem(
                          value: cat,
                          child: Text(cat.displayName),
                        );
                      }).toList(),
                      onChanged: (cat) => setState(() => _selectedCategory = cat),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<NoteLanguage>(
                      initialValue: _selectedLanguage ?? NoteLanguage.fromString(settings.language),
                      decoration: const InputDecoration(
                        labelText: 'Language Preference',
                        border: OutlineInputBorder(),
                      ),
                      items: NoteLanguage.values.map((lang) {
                        return DropdownMenuItem(
                          value: lang,
                          child: Text(lang.displayName),
                        );
                      }).toList(),
                      onChanged: (lang) => setState(() => _selectedLanguage = lang),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: (_isGenerating || !_hasExtractableText) ? null : _handleGenerateNote,
                      icon: _isGenerating
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.auto_awesome),
                      label: Text(_hasExtractableText ? 'Generate Note with AI' : 'Paste text first to Generate Note'),
                    ),
                  ],
                ),
              ),
            ),

            // 4. Draft Review Card (if generated)
            if (_draftNote != null) ...[
              const SizedBox(height: 24),
              Card(
                color: colorScheme.primaryContainer.withValues(alpha: 0.3),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.check_circle, color: Colors.green),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'AI Generated Draft Ready',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _draftNote = null),
                            child: const Text('Discard'),
                          ),
                        ],
                      ),
                      if (_isFallback) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade100,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.swap_horiz, size: 16, color: Colors.amber.shade900),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Fallback occurred: ${_fallbackReason ?? "Primary provider error, successfully used ${_usedProvider?.toUpperCase()}"}',
                                  style: TextStyle(fontSize: 12, color: Colors.amber.shade900, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const Divider(),
                      Text(_draftNote!.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(_draftNote!.summary, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 12),
                      Text('Sections: ${_draftNote!.sections.length} | Links: ${_draftNote!.links.length} | Uncertainties: ${_draftNote!.uncertainties.length}', style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _isSaving ? null : _handleSaveNote,
              icon: _isSaving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.bookmark_add),
              label: Text(_draftNote != null ? 'Save AI Note' : 'Save Note'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _isSaving ? null : () => _handleSaveNote(forceSourceBookmark: true),
              child: const Text('Save as Source-link Note'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                _cancelToken?.cancel();
                context.pop();
              },
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}
