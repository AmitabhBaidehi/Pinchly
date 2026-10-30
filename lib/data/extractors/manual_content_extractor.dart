import 'package:dio/dio.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';
import 'package:noteloom/domain/interfaces/i_content_extractor.dart';

class ManualContentExtractor implements IContentExtractor {
  const ManualContentExtractor();

  @override
  bool canHandle(SourcePlatform platform, Uri uri) => true;

  @override
  Future<Result<ExtractedContent>> extract(Uri uri, {CancelToken? cancelToken}) async {
    return Result.ok(
      ExtractedContent(
        sourceUrl: uri.toString(),
        canonicalUrl: uri.toString(),
        platform: SourcePlatform.other,
        title: uri.host.isNotEmpty ? uri.host : 'Manual Note',
        status: ExtractionStatus.userProvided,
        fieldOrigins: const {
          'title': ContentFieldOrigin.userProvided,
          'bodyText': ContentFieldOrigin.userProvided,
        },
      ),
    );
  }

  ExtractedContent createFromUserText({
    required String title,
    String? bodyText,
    String? transcriptText,
    String? description,
    String sourceUrl = '',
    SourcePlatform platform = SourcePlatform.other,
  }) {
    final origins = <String, ContentFieldOrigin>{
      'title': ContentFieldOrigin.userProvided,
    };
    if (bodyText != null && bodyText.isNotEmpty) {
      origins['bodyText'] = ContentFieldOrigin.userProvided;
    }
    if (transcriptText != null && transcriptText.isNotEmpty) {
      origins['transcriptText'] = ContentFieldOrigin.userProvided;
    }
    if (description != null && description.isNotEmpty) {
      origins['description'] = ContentFieldOrigin.userProvided;
    }

    return ExtractedContent(
      sourceUrl: sourceUrl,
      canonicalUrl: sourceUrl,
      platform: platform,
      title: title.isNotEmpty ? title : 'Manual Note',
      status: ExtractionStatus.userProvided,
      description: description,
      bodyText: bodyText,
      transcriptText: transcriptText,
      fieldOrigins: origins,
    );
  }
}
