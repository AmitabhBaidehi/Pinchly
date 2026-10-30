import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:noteloom/core/errors/app_error.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';
import 'package:noteloom/domain/interfaces/i_content_extractor.dart';

class SocialMediaContentExtractor implements IContentExtractor {
  SocialMediaContentExtractor({required this.client});

  final Dio client;

  @override
  bool canHandle(SourcePlatform platform, Uri uri) {
    return platform == SourcePlatform.instagram || platform == SourcePlatform.facebook;
  }

  @override
  Future<Result<ExtractedContent>> extract(Uri uri, {CancelToken? cancelToken}) async {
    try {
      final response = await client.get<String>(
        uri.toString(),
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.plain,
          validateStatus: (status) => true, // inspect all statuses politely
        ),
      );

      final statusCode = response.statusCode ?? 0;
      final finalUri = response.realUri.toString().toLowerCase();

      // Check if redirected to a login wall
      final isLoginRedirect = finalUri.contains('/login') ||
          finalUri.contains('accounts/login') ||
          finalUri.contains('/checkpoint') ||
          finalUri.contains('facebook.com/login');

      if (isLoginRedirect) {
        return Result.ok(
          ExtractedContent(
            sourceUrl: uri.toString(),
            canonicalUrl: uri.toString(),
            platform: _detectPlatform(uri),
            title: uri.host,
            status: ExtractionStatus.loginRequired,
            warnings: const [
              'Content requires login. Social media platforms restrict unauthenticated access.',
            ],
          ),
        );
      }

      if (statusCode >= 400) {
        return Result.ok(
          ExtractedContent(
            sourceUrl: uri.toString(),
            canonicalUrl: uri.toString(),
            platform: _detectPlatform(uri),
            title: uri.host,
            status: ExtractionStatus.unavailable,
            warnings: [
              'Content could not be accessed (HTTP $statusCode). It may be private or removed.',
            ],
          ),
        );
      }

      final body = response.data;
      if (body == null || body.trim().isEmpty) {
        return Result.ok(
          ExtractedContent(
            sourceUrl: uri.toString(),
            canonicalUrl: uri.toString(),
            platform: _detectPlatform(uri),
            title: uri.host,
            status: ExtractionStatus.unavailable,
            warnings: const ['Empty response received from social media server.'],
          ),
        );
      }

      // Check body for login prompts
      final lowerBody = body.toLowerCase();
      if (lowerBody.contains('log in') && (lowerBody.contains('see more') || lowerBody.contains('instagram') || lowerBody.contains('facebook'))) {
        if (!lowerBody.contains('og:title') && !lowerBody.contains('property="og:description"')) {
          return Result.ok(
            ExtractedContent(
              sourceUrl: uri.toString(),
              canonicalUrl: uri.toString(),
              platform: _detectPlatform(uri),
              title: uri.host,
              status: ExtractionStatus.loginRequired,
              warnings: const [
                'Social media platform blocked public preview behind a login wall.',
              ],
            ),
          );
        }
      }

      // Parse Open Graph meta tags
      final document = html_parser.parse(body);
      String? ogTitle;
      String? ogDesc;
      String? ogImage;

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
          }
        }
      }

      if (ogTitle == null && ogDesc == null) {
        return Result.ok(
          ExtractedContent(
            sourceUrl: uri.toString(),
            canonicalUrl: uri.toString(),
            platform: _detectPlatform(uri),
            title: uri.host,
            status: ExtractionStatus.unavailable,
            warnings: const [
              'No public Open Graph metadata found. Content is likely login-restricted or private.',
            ],
          ),
        );
      }

      return Result.ok(
        ExtractedContent(
          sourceUrl: uri.toString(),
          canonicalUrl: uri.toString(),
          platform: _detectPlatform(uri),
          title: ogTitle ?? uri.host,
          description: ogDesc,
          thumbnailUrl: ogImage,
          status: ExtractionStatus.metadataOnly,
          warnings: const [
            'Only public metadata could be extracted. Full video transcript is not accessible.',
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
          platform: _detectPlatform(uri),
          title: uri.host,
          status: ExtractionStatus.unavailable,
          warnings: ['Network error while contacting social media platform: ${e.message}'],
        ),
      );
    } catch (e) {
      return Result.err(ContentExtractionError('Social media extraction error: $e'));
    }
  }

  SourcePlatform _detectPlatform(Uri uri) {
    final host = uri.host.toLowerCase();
    if (host.contains('instagram.com')) return SourcePlatform.instagram;
    if (host.contains('facebook.com') || host.contains('fb.watch')) return SourcePlatform.facebook;
    return SourcePlatform.other;
  }
}
