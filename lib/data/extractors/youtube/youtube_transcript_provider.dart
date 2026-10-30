import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:noteloom/core/errors/app_error.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/data/extractors/youtube/youtube_watch_page_parser.dart';
import 'package:noteloom/domain/interfaces/i_transcript_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt_exp;

class YouTubeTranscriptProvider implements ITranscriptProvider {
  YouTubeTranscriptProvider({
    required this.client,
    this.watchPageParser = const YouTubeWatchPageParser(),
  });

  final Dio client;
  final YouTubeWatchPageParser watchPageParser;

  @override
  Future<Result<String?>> fetchTranscript(String videoId, {CancelToken? cancelToken}) async {
    // 1. Primary Strategy: youtube_explode_dart (Handles both desktop & Shorts, auto & manual captions)
    try {
      final yt = yt_exp.YoutubeExplode();
      try {
        final manifest = await yt.videos.closedCaptions.getManifest(videoId);
        if (manifest.tracks.isNotEmpty) {
          // Priority: Hindi (hi), then English (en), then any track
          yt_exp.ClosedCaptionTrackInfo? selectedTrack;
          for (final track in manifest.tracks) {
            if (track.language.code.startsWith('hi')) {
              selectedTrack = track;
              break;
            }
          }
          if (selectedTrack == null) {
            for (final track in manifest.tracks) {
              if (track.language.code.startsWith('en')) {
                selectedTrack = track;
                break;
              }
            }
          }
          selectedTrack ??= manifest.tracks.first;

          final captionTrack = await yt.videos.closedCaptions.get(selectedTrack);
          final buffer = StringBuffer();
          for (final caption in captionTrack.captions) {
            final text = caption.text.trim();
            if (text.isNotEmpty) {
              buffer.write('$text ');
            }
          }
          final transcript = buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
          if (transcript.isNotEmpty) {
            return Result.ok(transcript);
          }
        }
      } finally {
        yt.close();
      }
    } catch (_) {
      // Fall through to watch page scraping strategy
    }

    // 2. Fallback Strategy: Web scraping watch page HTML
    try {
      final watchUrl = 'https://www.youtube.com/watch?v=$videoId';
      final response = await client.get<String>(
        watchUrl,
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 400,
        ),
      );

      final html = response.data;
      if (html == null || html.isEmpty) {
        return Result.ok(null);
      }

      final pageData = watchPageParser.parseHtml(html);
      if (pageData.captionTracks.isEmpty) {
        return Result.ok(null);
      }

      // Preference: hi or en, then whatever track is first
      YouTubeCaptionTrack? selectedTrack;
      for (final track in pageData.captionTracks) {
        if (track.languageCode.startsWith('hi')) {
          selectedTrack = track;
          break;
        }
      }
      if (selectedTrack == null) {
        for (final track in pageData.captionTracks) {
          if (track.languageCode.startsWith('en')) {
            selectedTrack = track;
            break;
          }
        }
      }
      selectedTrack ??= pageData.captionTracks.first;

      // Fetch captions XML / json from baseUrl
      final captionRes = await client.get<String>(
        selectedTrack.baseUrl,
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 400,
        ),
      );

      final captionBody = captionRes.data;
      if (captionBody == null || captionBody.isEmpty) {
        return Result.ok(null);
      }

      final parsedTranscript = _parseCaptionXml(captionBody);
      return Result.ok(parsedTranscript);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        return Result.err(const TimeoutError());
      }
      return Result.ok(null);
    } catch (_) {
      return Result.ok(null);
    }
  }

  String _parseCaptionXml(String xml) {
    final doc = html_parser.parse(xml);
    final texts = doc.querySelectorAll('text');
    if (texts.isNotEmpty) {
      final buffer = StringBuffer();
      for (final el in texts) {
        final line = el.text.trim();
        if (line.isNotEmpty) {
          buffer.write('$line ');
        }
      }
      return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    }
    // Fallback regex if text tags not matched
    final regex = RegExp(r'<text[^>]*>(.*?)</text>');
    final matches = regex.allMatches(xml);
    final buffer = StringBuffer();
    for (final m in matches) {
      final text = m.group(1);
      if (text != null && text.isNotEmpty) {
        buffer.write('${text.trim()} ');
      }
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
