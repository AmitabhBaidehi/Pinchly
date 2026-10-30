import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/core/utils/url_utils.dart';
import 'package:noteloom/data/extractors/extractor_registry.dart';
import 'package:noteloom/data/extractors/manual_content_extractor.dart';
import 'package:noteloom/data/extractors/safe_http_client_factory.dart';
import 'package:noteloom/data/extractors/social_media_content_extractor.dart';
import '../helpers/mock_adapter.dart';
import 'package:noteloom/data/extractors/web_page_content_extractor.dart';
import 'package:noteloom/data/extractors/youtube/youtube_content_extractor.dart';
import 'package:noteloom/data/extractors/youtube/youtube_watch_page_parser.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UrlUtils YouTube extraction', () {
    test('extracts video ID from various YouTube URL formats', () {
      expect(
        UrlUtils.extractYouTubeVideoId('https://www.youtube.com/watch?v=lHhRhPV--G0'),
        equals('lHhRhPV--G0'),
      );
      expect(
        UrlUtils.extractYouTubeVideoId('https://youtu.be/lHhRhPV--G0?si=123'),
        equals('lHhRhPV--G0'),
      );
      expect(
        UrlUtils.extractYouTubeVideoId('https://www.youtube.com/shorts/lHhRhPV--G0'),
        equals('lHhRhPV--G0'),
      );
      expect(
        UrlUtils.extractYouTubeVideoId('https://www.youtube.com/embed/lHhRhPV--G0'),
        equals('lHhRhPV--G0'),
      );
      expect(
        UrlUtils.extractYouTubeVideoId('https://example.com/not-youtube'),
        isNull,
      );
    });
  });

  group('WebPageContentExtractor with local fixture', () {
    test('parses blog article HTML properly', () async {
      final html = File('test/fixtures/blog_article.html').readAsStringSync();
      const parser = WebPageParser();
      final result = await parser.parseHtml(
        html: html,
        sourceUrl: 'https://example.com/article',
      );

      expect(result.title, equals('Understanding Flutter Architecture Guide'));
      expect(result.canonicalUrl, equals('https://example.com/flutter-architecture-guide'));
      expect(result.description, contains('guide to Flutter architecture'));
      expect(result.status, equals(ExtractionStatus.full));
      expect(result.headings, contains('Understanding Flutter Architecture Guide'));
      expect(result.headings, contains('Clean Architecture Layers'));
      expect(result.headings, contains('Repository Pattern'));
      expect(result.links, contains('https://flutter.dev/docs'));
      expect(result.links, contains('https://dart.dev'));
      expect(result.bodyText, contains('Clean Architecture separates presentation'));
      expect(result.bodyText, isNot(contains('<p>')));
      expect(result.bodyText, isNot(contains('<header>')));
    });

    test('marks JS-heavy empty SPA as partial with warning', () async {
      final html = File('test/fixtures/js_heavy_spa.html').readAsStringSync();
      const parser = WebPageParser();
      final result = await parser.parseHtml(
        html: html,
        sourceUrl: 'https://example.com/spa',
      );

      expect(result.title, equals('Single Page App'));
      expect(result.status, equals(ExtractionStatus.partial));
      expect(result.warnings.any((w) => w.contains('JavaScript')), isTrue);
    });
  });

  group('SocialMediaContentExtractor with local fixtures', () {
    test('detects login wall and returns loginRequired status', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final html = File('test/fixtures/instagram_login.html').readAsStringSync();
            final response = Response(
              requestOptions: options,
              data: html,
              statusCode: 200,
              redirects: [
                RedirectRecord(
                  302,
                  'GET',
                  Uri.parse('https://www.instagram.com/accounts/login/'),
                ),
              ],
            );
            return handler.resolve(response);
          },
        ),
      );

      final extractor = SocialMediaContentExtractor(client: dio);
      final res = await extractor.extract(Uri.parse('https://www.instagram.com/p/C12345/'));

      expect(res.isOk, isTrue);
      final content = res.value;
      expect(content.status, equals(ExtractionStatus.loginRequired));
      expect(content.warnings.first, contains('login'));
    });
  });

  group('YouTubeWatchPageParser with local fixtures', () {
    test('extracts title, description, duration, and caption tracks from watch page', () {
      final html = File('test/fixtures/youtube_watch_page.html').readAsStringSync();
      const parser = YouTubeWatchPageParser();
      final data = parser.parseHtml(html);

      expect(data.title, equals('Flutter in 100 Seconds'));
      expect(data.author, equals('Fireship'));
      expect(data.durationSeconds, equals(134));
      expect(data.captionTracks.length, equals(1));
      expect(data.captionTracks.first.languageCode, equals('en'));
    });
  });

  group('YouTubeContentExtractor with mock fixtures', () {
    test('extracts oEmbed metadata and captions correctly', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final url = options.uri.toString();
            if (url.contains('oembed')) {
              final jsonStr = File('test/fixtures/youtube_oembed.json').readAsStringSync();
              return handler.resolve(
                Response(
                  requestOptions: options,
                  data: json.decode(jsonStr),
                  statusCode: 200,
                ),
              );
            } else if (url.contains('timedtext')) {
              final xmlStr = File('test/fixtures/youtube_caption.xml').readAsStringSync();
              return handler.resolve(
                Response(
                  requestOptions: options,
                  data: xmlStr,
                  statusCode: 200,
                ),
              );
            } else if (url.contains('youtube.com/watch')) {
              final htmlStr = File('test/fixtures/youtube_watch_page.html').readAsStringSync();
              return handler.resolve(
                Response(
                  requestOptions: options,
                  data: htmlStr,
                  statusCode: 200,
                ),
              );
            }
            return handler.reject(
              DioException(requestOptions: options, error: 'Not found'),
            );
          },
        ),
      );

      final extractor = YouTubeContentExtractor(client: dio);
      final res = await extractor.extract(Uri.parse('https://www.youtube.com/watch?v=lHhRhPV--G0'));

      expect(res.isOk, isTrue);
      final content = res.value;
      expect(content.title, equals('Flutter in 100 Seconds'));
      expect(content.author, equals('Fireship'));
      expect(content.status, equals(ExtractionStatus.full));
      expect(content.transcriptText, contains('open-source UI software development kit'));
      expect(content.thumbnailUrl, contains('hqdefault.jpg'));
    });

    test('handles partial failure gracefully when oEmbed succeeds but watch page fails', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final url = options.uri.toString();
            if (url.contains('oembed')) {
              final jsonStr = File('test/fixtures/youtube_oembed.json').readAsStringSync();
              return handler.resolve(
                Response(
                  requestOptions: options,
                  data: json.decode(jsonStr),
                  statusCode: 200,
                ),
              );
            }
            return handler.reject(
              DioException(requestOptions: options, error: 'Watch page blocked'),
            );
          },
        ),
      );

      final extractor = YouTubeContentExtractor(client: dio);
      final res = await extractor.extract(Uri.parse('https://www.youtube.com/watch?v=lHhRhPV--G0'));

      expect(res.isOk, isTrue);
      final content = res.value;
      expect(content.title, equals('Flutter in 100 Seconds'));
      expect(content.author, equals('Fireship'));
      expect(content.status, equals(ExtractionStatus.metadataOnly));
      expect(content.transcriptText, isNull);
      expect(content.warnings.any((w) => w.contains('metadata')), isTrue);
    });
  });

  group('ManualContentExtractor and ExtractorRegistry', () {
    test('ManualContentExtractor returns userProvided status', () async {
      const extractor = ManualContentExtractor();
      final content = extractor.createFromUserText(
        title: 'Custom Title',
        bodyText: 'Custom Body Text',
      );
      expect(content.status, equals(ExtractionStatus.userProvided));
      expect(content.title, equals('Custom Title'));
      expect(content.fieldOrigins['bodyText'], equals(ContentFieldOrigin.userProvided));
    });

    test('ExtractorRegistry resolves matching extractor', () {
      final dio = Dio();
      final yt = YouTubeContentExtractor(client: dio);
      final sm = SocialMediaContentExtractor(client: dio);
      final wp = WebPageContentExtractor(client: dio);
      const mn = ManualContentExtractor();

      final registry = ExtractorRegistry(
        youTubeExtractor: yt,
        socialMediaExtractor: sm,
        webPageExtractor: wp,
        manualExtractor: mn,
      );

      expect(
        registry.getExtractor(SourcePlatform.youtube, Uri.parse('https://youtube.com/watch?v=123')),
        isA<YouTubeContentExtractor>(),
      );
      expect(
        registry.getExtractor(SourcePlatform.instagram, Uri.parse('https://instagram.com/p/123')),
        isA<SocialMediaContentExtractor>(),
      );
      expect(
        registry.getExtractor(SourcePlatform.other, Uri.parse('https://example.com/blog')),
        isA<WebPageContentExtractor>(),
      );
    });
  });

  group('SafeHttpClientFactory security boundaries', () {
    test('rejects non-http/https URL scheme', () async {
      final dio = SafeHttpClientFactory.create();
      expect(
        () => dio.get<dynamic>('ftp://example.com/file.txt'),
        throwsA(isA<DioException>()),
      );
    });

    test('aborts response when size exceeds 2 MB cap', () async {
      final dio = SafeHttpClientFactory.create();
      final bigData = 'A' * (2500 * 1024);
      dio.httpClientAdapter = MockAdapter(responseBody: bigData);

      expect(
        dio.get<String>('https://example.com/large-file'),
        throwsA(isA<DioException>()),
      );
    });
  });
}
