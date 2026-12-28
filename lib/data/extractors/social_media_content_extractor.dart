import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:pinchly/core/errors/app_error.dart';
import 'package:pinchly/core/result.dart';
import 'package:pinchly/domain/entities/extracted_content.dart';
import 'package:pinchly/domain/entities/note.dart';
import 'package:pinchly/domain/interfaces/i_content_extractor.dart';

class SocialMediaContentExtractor implements IContentExtractor {
  SocialMediaContentExtractor({required this.client});

  final Dio client;

  @override
  bool canHandle(SourcePlatform platform, Uri uri) {
    return platform == SourcePlatform.instagram || platform == SourcePlatform.facebook;
  }

  @override
  Future<Result<ExtractedContent>> extract(Uri uri, {CancelToken? cancelToken}) async {
    final platform = _detectPlatform(uri);
    try {
      // 1. Choose optimal User-Agent based on platform
      // Facebook allows full OG metadata access exclusively to facebookexternalhit
      final userAgent = platform == SourcePlatform.facebook
          ? 'facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)'
          : 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36';

      var response = await client.get<String>(
        uri.toString(),
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.plain,
          validateStatus: (status) => true,
          headers: {
            'User-Agent': userAgent,
            'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8',
            'Accept-Language': 'en-US,en;q=0.9',
          },
        ),
      );

      final initialUri = response.realUri.toString().toLowerCase();
      final isLoginRedirect = initialUri.contains('/login') ||
          initialUri.contains('accounts/login') ||
          initialUri.contains('/checkpoint') ||
          initialUri.contains('facebook.com/login');

      String? body = response.data;

      // 2. If Facebook failed with 400/blocked, try alternate bot UA (WhatsApp / Twitterbot)
      final initialStatusCode = response.statusCode ?? 0;
      if (platform == SourcePlatform.facebook && (initialStatusCode >= 400 || body == null || !body.contains('og:'))) {
        try {
          final altResp = await client.get<String>(
            uri.toString(),
            cancelToken: cancelToken,
            options: Options(
              responseType: ResponseType.plain,
              validateStatus: (status) => true,
              headers: {
                'User-Agent': 'facebookexternalhit/1.1',
                'Accept': '*/*',
              },
            ),
          );
          if (altResp.data != null && (altResp.data!.contains('og:title') || altResp.data!.contains('og:description'))) {
            response = altResp;
            body = altResp.data;
          }
        } catch (_) {}
      }

      // 3. Fallback for Instagram: Try embed endpoint if blocked or login redirect
      if ((isLoginRedirect || response.statusCode == 401 || response.statusCode == 403 || _isInstagramBlocked(body)) &&
          platform == SourcePlatform.instagram) {
        final embedUrl = _getInstagramEmbedUrl(uri);
        if (embedUrl != null) {
          try {
            final embedResp = await client.get<String>(
              embedUrl,
              cancelToken: cancelToken,
              options: Options(
                responseType: ResponseType.plain,
                validateStatus: (status) => true,
                headers: {
                  'User-Agent':
                      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
                  'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
                },
              ),
            );
            if (embedResp.statusCode == 200 && embedResp.data != null && embedResp.data!.trim().isNotEmpty) {
              body = embedResp.data;
            }
          } catch (_) {
            // Ignore embed fallback errors and continue with main response
          }
        }
      }

      // Check if redirected to a login wall
      final finalUri = response.realUri.toString().toLowerCase();
      final stillLoginRedirect = finalUri.contains('/login') ||
          finalUri.contains('accounts/login') ||
          finalUri.contains('/checkpoint') ||
          finalUri.contains('facebook.com/login');

      if (stillLoginRedirect && (body == null || _isLoginOnly(body))) {
        return Result.ok(
          ExtractedContent(
            sourceUrl: uri.toString(),
            canonicalUrl: uri.toString(),
            platform: platform,
            title: uri.host,
            status: ExtractionStatus.loginRequired,
            warnings: const [
              'Content requires login. Social media platforms restrict unauthenticated access.',
            ],
          ),
        );
      }

      final statusCode = response.statusCode ?? 0;
      if (statusCode >= 400 && (body == null || body.trim().isEmpty || !body.contains('og:'))) {
        return Result.ok(
          ExtractedContent(
            sourceUrl: uri.toString(),
            canonicalUrl: uri.toString(),
            platform: platform,
            title: uri.host,
            status: ExtractionStatus.unavailable,
            warnings: [
              'Content could not be accessed (HTTP $statusCode). It may be private or removed.',
            ],
          ),
        );
      }

      if (body == null || body.trim().isEmpty) {
        return Result.ok(
          ExtractedContent(
            sourceUrl: uri.toString(),
            canonicalUrl: uri.toString(),
            platform: platform,
            title: uri.host,
            status: ExtractionStatus.unavailable,
            warnings: const ['Empty response received from social media server.'],
          ),
        );
      }

      // Parse Open Graph & Embed tags
      final document = html_parser.parse(body);
      String? ogTitle;
      String? ogDesc;
      String? ogImage;
      String? author;

      for (final meta in document.querySelectorAll('meta')) {
        final prop = meta.attributes['property']?.toLowerCase() ??
            meta.attributes['name']?.toLowerCase();
        final content = meta.attributes['content'];

        if (content != null && content.isNotEmpty) {
          if (prop == 'og:title') {
            ogTitle = content;
          } else if (prop == 'og:description' || prop == 'description') {
            ogDesc ??= content;
          } else if (prop == 'og:image') {
            ogImage ??= content;
          } else if (prop == 'og:site_name' || prop == 'author') {
            author ??= content;
          }
        }
      }

      // Instagram embed caption elements
      if (ogDesc == null || ogDesc.isEmpty) {
        final captionEl = document.querySelector('.Caption') ??
            document.querySelector('.CaptionComments') ??
            document.querySelector('div[data-testid="post-comment-root"]');
        if (captionEl != null && captionEl.text.trim().isNotEmpty) {
          ogDesc = captionEl.text.trim();
        }
      }

      // Fallback: title tag
      if (ogTitle == null || ogTitle.isEmpty) {
        final titleEl = document.querySelector('title');
        if (titleEl != null && titleEl.text.trim().isNotEmpty) {
          ogTitle = titleEl.text.trim();
        }
      }

      // Filter out useless generic titles like "Instagram" or "Facebook"
      final cleanTitle = (ogTitle != null &&
              ogTitle.toLowerCase() != 'instagram' &&
              ogTitle.toLowerCase() != 'facebook' &&
              ogTitle.trim().isNotEmpty)
          ? ogTitle
          : null;

      if (cleanTitle == null && (ogDesc == null || ogDesc.isEmpty)) {
        // Platform returned page but no post metadata accessible without auth
        return Result.ok(
          ExtractedContent(
            sourceUrl: uri.toString(),
            canonicalUrl: uri.toString(),
            platform: platform,
            title: uri.host,
            status: ExtractionStatus.loginRequired,
            warnings: const [
              'Meta login restriction prevented automatic text extraction. Paste the post caption to generate note.',
            ],
          ),
        );
      }

      return Result.ok(
        ExtractedContent(
          sourceUrl: uri.toString(),
          canonicalUrl: uri.toString(),
          platform: platform,
          title: cleanTitle ?? (ogDesc != null && ogDesc.length > 50 ? '${ogDesc.substring(0, 50)}...' : uri.host),
          description: ogDesc,
          thumbnailUrl: ogImage,
          author: author,
          status: ExtractionStatus.metadataOnly,
          warnings: const [
            'Public post metadata extracted. Verify caption before AI note generation.',
          ],
        ),
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        return Result.err(const TimeoutError());
      }
      return Result.ok(
        ExtractedContent(
          sourceUrl: uri.toString(),
          canonicalUrl: uri.toString(),
          platform: platform,
          title: uri.host,
          status: ExtractionStatus.unavailable,
          warnings: ['Network error while contacting social media platform: ${e.message}'],
        ),
      );
    } catch (e) {
      return Result.err(ContentExtractionError('Social media extraction error: $e'));
    }
  }

  bool _isInstagramBlocked(String? body) {
    if (body == null) return true;
    final lower = body.toLowerCase();
    return lower.contains('accounts/login') ||
        (lower.contains('log in') && lower.contains('instagram')) ||
        (!lower.contains('og:description') && !lower.contains('property="og:title"'));
  }

  bool _isLoginOnly(String body) {
    final lower = body.toLowerCase();
    return lower.contains('log in') && !lower.contains('og:description');
  }

  String? _getInstagramEmbedUrl(Uri uri) {
    final path = uri.path;
    final match = RegExp(r'/(?:p|reel|reels)/([A-Za-z0-9_-]+)').firstMatch(path);
    if (match != null) {
      final code = match.group(1);
      return 'https://www.instagram.com/p/$code/embed/captioned/';
    }
    return null;
  }

  SourcePlatform _detectPlatform(Uri uri) {
    final host = uri.host.toLowerCase();
    if (host.contains('instagram.com')) return SourcePlatform.instagram;
    if (host.contains('facebook.com') || host.contains('fb.watch')) return SourcePlatform.facebook;
    return SourcePlatform.other;
  }
}
