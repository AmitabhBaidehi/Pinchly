import 'package:noteloom/domain/entities/note.dart';
import 'package:noteloom/domain/interfaces/i_content_extractor.dart';

class ExtractorRegistry {
  ExtractorRegistry({
    required this.youTubeExtractor,
    required this.socialMediaExtractor,
    required this.webPageExtractor,
    required this.manualExtractor,
  });

  final IContentExtractor youTubeExtractor;
  final IContentExtractor socialMediaExtractor;
  final IContentExtractor webPageExtractor;
  final IContentExtractor manualExtractor;

  IContentExtractor getExtractor(SourcePlatform platform, Uri uri) {
    if (youTubeExtractor.canHandle(platform, uri)) {
      return youTubeExtractor;
    }
    if (socialMediaExtractor.canHandle(platform, uri)) {
      return socialMediaExtractor;
    }
    if (webPageExtractor.canHandle(platform, uri)) {
      return webPageExtractor;
    }
    return manualExtractor;
  }
}
