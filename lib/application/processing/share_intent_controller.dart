import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import '../../core/utils/url_utils.dart';

class ShareIntentState {
  final String? sharedUrl;
  final String? normalizedUrl;
  final String? rawSharedText;

  const ShareIntentState({
    this.sharedUrl,
    this.normalizedUrl,
    this.rawSharedText,
  });

  ShareIntentState copyWith({
    String? sharedUrl,
    String? normalizedUrl,
    String? rawSharedText,
  }) {
    return ShareIntentState(
      sharedUrl: sharedUrl ?? this.sharedUrl,
      normalizedUrl: normalizedUrl ?? this.normalizedUrl,
      rawSharedText: rawSharedText ?? this.rawSharedText,
    );
  }
}

class ShareIntentController extends Notifier<ShareIntentState> {
  StreamSubscription<List<SharedMediaFile>>? _intentSub;

  @override
  ShareIntentState build() {
    ref.onDispose(() {
      _intentSub?.cancel();
    });

    _initShareIntentListener();
    return const ShareIntentState();
  }

  void _initShareIntentListener() {
    // For sharing while app is running in memory
    _intentSub = ReceiveSharingIntent.instance.getMediaStream().listen(
      (List<SharedMediaFile> value) {
        if (value.isNotEmpty) {
          _handleSharedFile(value.first);
        }
      },
      onError: (_) {},
    );

    // For sharing when app was closed
    ReceiveSharingIntent.instance.getInitialMedia().then((List<SharedMediaFile> value) {
      if (value.isNotEmpty) {
        _handleSharedFile(value.first);
        ReceiveSharingIntent.instance.reset();
      }
    });
  }

  void _handleSharedFile(SharedMediaFile file) {
    final text = file.path;
    final extractedUrl = UrlUtils.extractFirstUrl(text);

    if (extractedUrl != null && UrlUtils.isValidWebUrl(extractedUrl)) {
      final normalized = UrlUtils.normalizeUrl(extractedUrl);
      final accompanyingCaption = UrlUtils.extractAccompanyingText(text, extractedUrl);
      state = state.copyWith(
        sharedUrl: extractedUrl,
        normalizedUrl: normalized,
        rawSharedText: accompanyingCaption ?? (text != extractedUrl ? text : null),
      );
    } else {
      state = state.copyWith(
        rawSharedText: text,
      );
    }
  }

  void clearSharedContent() {
    state = const ShareIntentState();
  }
}

final shareIntentProvider =
    NotifierProvider<ShareIntentController, ShareIntentState>(
  ShareIntentController.new,
);
