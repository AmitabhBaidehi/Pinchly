import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/application/usecases/analyze_url_use_case.dart';
import 'package:noteloom/data/extractors/dio_client_provider.dart';
import 'package:noteloom/data/extractors/extractor_registry.dart';
import 'package:noteloom/data/extractors/manual_content_extractor.dart';
import 'package:noteloom/data/extractors/social_media_content_extractor.dart';
import 'package:noteloom/data/extractors/web_page_content_extractor.dart';
import 'package:noteloom/data/extractors/youtube/youtube_content_extractor.dart';
import 'package:noteloom/features/preview/presentation/screens/content_preview_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ContentPreviewScreen renders, runs extraction, and displays extracted data', (tester) async {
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

    final mockRegistry = ExtractorRegistry(
      youTubeExtractor: YouTubeContentExtractor(client: dio),
      socialMediaExtractor: SocialMediaContentExtractor(client: dio),
      webPageExtractor: WebPageContentExtractor(client: dio),
      manualExtractor: const ManualContentExtractor(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          extractorRegistryProvider.overrideWithValue(mockRegistry),
          analyzeUrlUseCaseProvider.overrideWithValue(AnalyzeUrlUseCase(registry: mockRegistry)),
        ],
        child: const MaterialApp(
          home: ContentPreviewScreen(
            initialUrl: 'https://www.youtube.com/watch?v=lHhRhPV--G0',
          ),
        ),
      ),
    );

    // Initial frame
    await tester.pump();
    expect(find.text('Content Preview'), findsOneWidget);
    expect(find.text('YouTube'), findsOneWidget);

    // Wait for async extraction and postFrameCallback to complete
    await tester.pumpAndSettle();

    // Verify extracted title and full extraction chip
    expect(find.text('Flutter in 100 Seconds'), findsOneWidget);
    expect(find.text('Full Extraction'), findsOneWidget);
    expect(find.text('Save Note'), findsOneWidget);
    expect(find.text('Paste Transcript / Text Manually'), findsOneWidget);
  });
}
