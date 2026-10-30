import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noteloom/data/extractors/extractor_registry.dart';
import 'package:noteloom/data/extractors/manual_content_extractor.dart';
import 'package:noteloom/data/extractors/safe_http_client_factory.dart';
import 'package:noteloom/data/extractors/social_media_content_extractor.dart';
import 'package:noteloom/data/extractors/web_page_content_extractor.dart';
import 'package:noteloom/data/extractors/youtube/youtube_content_extractor.dart';

final dioClientProvider = Provider<Dio>((ref) {
  return SafeHttpClientFactory.create();
});

final extractorRegistryProvider = Provider<ExtractorRegistry>((ref) {
  final dio = ref.watch(dioClientProvider);
  return ExtractorRegistry(
    youTubeExtractor: YouTubeContentExtractor(client: dio),
    socialMediaExtractor: SocialMediaContentExtractor(client: dio),
    webPageExtractor: WebPageContentExtractor(client: dio),
    manualExtractor: const ManualContentExtractor(),
  );
});
