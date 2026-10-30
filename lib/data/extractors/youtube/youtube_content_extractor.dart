import 'package:dio/dio.dart';
import 'package:noteloom/core/errors/app_error.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/core/utils/url_utils.dart';
import 'package:noteloom/data/extractors/youtube/youtube_transcript_provider.dart';
import 'package:noteloom/data/extractors/youtube/youtube_watch_page_parser.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';
import 'package:noteloom/domain/interfaces/i_content_extractor.dart';
import 'package:noteloom/domain/interfaces/i_transcript_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt_exp;

class YouTubeContentExtractor implements IContentExtractor {
  YouTubeContentExtractor({
    required Dio client,
    ITranscriptProvider? transcriptProvider,
    this.watchPageParser = const YouTubeWatchPageParser(),
  })  : _client = client,
        _transcriptProvider = transcriptProvider ?? YouTubeTranscriptProvider(client: client);

  final Dio _client;
  final ITranscriptProvider _transcriptProvider;
  final YouTubeWatchPageParser watchPageParser;

  @override
  bool canHandle(SourcePlatform platform, Uri uri) {
    return platform == SourcePlatform.youtube ||
        uri.host.contains('youtube.com') ||
        uri.host.contains('youtu.be');
  }

  @override
  Future<Result<ExtractedContent>> extract(Uri uri, {CancelToken? cancelToken}) async {
    final videoId = UrlUtils.extractYouTubeVideoId(uri.toString());
    if (videoId == null || videoId.isEmpty) {
      return Result.err(const InvalidUrlError('Could not extract YouTube video ID from URL.'));
    }

    String title = 'YouTube Video';
    String? author;
    String? thumbnailUrl = 'https://img.youtube.com/vi/$videoId/hqdefault.jpg';
    String? description;
    int? durationSeconds;
    String? transcriptText;
    final warnings = <String>[];

    // Step 1: Rich video details via youtube_explode_dart
    try {
      final yt = yt_exp.YoutubeExplode();
      try {
        final video = await yt.videos.get(videoId);
        title = video.title;
        author = video.author;
        description = video.description;
        durationSeconds = video.duration?.inSeconds;
        thumbnailUrl = video.thumbnails.highResUrl.isNotEmpty
            ? video.thumbnails.highResUrl
            : thumbnailUrl;
      } finally {
        yt.close();
      }
    } catch (_) {
      // Fallback to oEmbed + watch page fetch if youtube_explode fails
    }

    // Step 2: Fallback oEmbed endpoint if title is still default
    if (title == 'YouTube Video' || author == null) {
      try {
        final oEmbedUrl = 'https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v=$videoId&format=json';
        final oEmbedRes = await _client.get<dynamic>(
          oEmbedUrl,
          cancelToken: cancelToken,
        );

        if (oEmbedRes.data is Map) {
          final data = oEmbedRes.data as Map<String, dynamic>;
          title = data['title'] as String? ?? title;
          author = data['author_name'] as String? ?? author;
          thumbnailUrl = data['thumbnail_url'] as String? ?? thumbnailUrl;
        }
      } catch (_) {
        // oEmbed might fail if video is unlisted or age restricted
      }
    }

    // Step 3: Best-effort watch page fetch if description or duration still missing
    if (description == null || description.isEmpty) {
      try {
        final watchUrl = 'https://www.youtube.com/watch?v=$videoId';
        final watchRes = await _client.get<String>(
          watchUrl,
          cancelToken: cancelToken,
          options: Options(
            responseType: ResponseType.plain,
            validateStatus: (status) => status != null && status < 400,
          ),
        );

        final html = watchRes.data;
        if (html != null && html.isNotEmpty) {
          final parsed = watchPageParser.parseHtml(html);
          if (title == 'YouTube Video' && parsed.title != null) {
            title = parsed.title!;
          }
          author ??= parsed.author;
          description = parsed.description;
          durationSeconds ??= parsed.durationSeconds;
        }
      } catch (_) {
        // Best-effort
      }
    }

    // Step 4: Transcript provider (YouTube captions & auto-captions)
    try {
      final transcriptResult = await _transcriptProvider.fetchTranscript(
        videoId,
        cancelToken: cancelToken,
      );
      if (transcriptResult.isOk) {
        transcriptText = transcriptResult.value;
      }
    } catch (_) {
      // Transcript is optional/best-effort
    }

    // Determine status
    ExtractionStatus status;
    if (transcriptText != null && transcriptText.isNotEmpty) {
      status = ExtractionStatus.full;
    } else if (description != null && description.isNotEmpty) {
      status = ExtractionStatus.partial;
      warnings.add('Transcript unavailable. Extracted title and description only.');
    } else {
      status = ExtractionStatus.metadataOnly;
      warnings.add('Transcript and description unavailable. Only video metadata was extracted.');
    }

    return Result.ok(
      ExtractedContent(
        sourceUrl: uri.toString(),
        canonicalUrl: 'https://www.youtube.com/watch?v=$videoId',
        platform: SourcePlatform.youtube,
        title: title,
        status: status,
        author: author,
        description: description,
        transcriptText: transcriptText,
        durationSeconds: durationSeconds,
        thumbnailUrl: thumbnailUrl,
        warnings: warnings,
        fieldOrigins: {
          'title': ContentFieldOrigin.extracted,
          if (description != null) 'description': ContentFieldOrigin.extracted,
          if (transcriptText != null) 'transcriptText': ContentFieldOrigin.extracted,
        },
      ),
    );
  }
}
