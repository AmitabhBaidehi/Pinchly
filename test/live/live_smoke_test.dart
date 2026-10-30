@Tags(['live'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/core/utils/url_utils.dart';
import 'package:noteloom/data/extractors/extractor_registry.dart';
import 'package:noteloom/data/extractors/manual_content_extractor.dart';
import 'package:noteloom/data/extractors/safe_http_client_factory.dart';
import 'package:noteloom/data/extractors/social_media_content_extractor.dart';
import 'package:noteloom/data/extractors/web_page_content_extractor.dart';
import 'package:noteloom/data/extractors/youtube/youtube_content_extractor.dart';
import 'package:noteloom/domain/entities/note.dart';

void main() {
  test('Live Smoke Extraction Test', () async {
    final dio = SafeHttpClientFactory.create();
    final registry = ExtractorRegistry(
      youTubeExtractor: YouTubeContentExtractor(client: dio),
      socialMediaExtractor: SocialMediaContentExtractor(client: dio),
      webPageExtractor: WebPageContentExtractor(client: dio),
      manualExtractor: const ManualContentExtractor(),
    );

    final testUrls = [
      'https://en.wikipedia.org/wiki/Flutter_(software)',
      'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      'https://www.instagram.com/',
    ];

    for (final rawUrl in testUrls) {
      final uri = Uri.parse(rawUrl);
      final platformStr = UrlUtils.detectPlatform(rawUrl);
      final SourcePlatform platform;
      switch (platformStr.toLowerCase()) {
        case 'youtube':
          platform = SourcePlatform.youtube;
          break;
        case 'instagram':
          platform = SourcePlatform.instagram;
          break;
        case 'facebook':
          platform = SourcePlatform.facebook;
          break;
        default:
          platform = SourcePlatform.other;
      }

      final extractor = registry.getExtractor(platform, uri);
      final result = await extractor.extract(uri);

      if (result.isOk) {
        final content = result.value;
        // PRINT exactly as required: detected platform, status, title, author, description length, body length, transcript length, links count, warnings.
        // ignore: avoid_print
        print(
          'SMOKE: platform=$platformStr | status=${content.status.name} | '
          'title=${content.title.isNotEmpty ? "Found" : "None"} ("${content.title}") | '
          'author=${content.author ?? "None"} | '
          'desc_len=${content.description?.length ?? 0} | '
          'body_len=${content.bodyText?.length ?? 0} | '
          'transcript_len=${content.transcriptText?.length ?? 0} | '
          'links_count=${content.links.length} | '
          'warnings=${content.warnings.join(", ")}',
        );
      } else {
        // ignore: avoid_print
        print('SMOKE: platform=$platformStr | status=failed | error=${result.error}');
      }
    }
  });
}
