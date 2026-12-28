import 'dart:io';
import 'package:dio/dio.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';

class ThumbnailOcrService {
  ThumbnailOcrService({required this.client});

  final Dio client;

  /// Downloads image from [imageUrl], runs on-device Google ML Kit OCR, and returns recognized text.
  Future<String?> extractTextFromImageUrl(String imageUrl, {CancelToken? cancelToken}) async {
    if (imageUrl.trim().isEmpty) return null;
    File? tempFile;
    TextRecognizer? textRecognizer;
    try {
      final tempDir = await getTemporaryDirectory();
      final tempPath = '${tempDir.path}/thumb_ocr_${DateTime.now().millisecondsSinceEpoch}.jpg';
      tempFile = File(tempPath);

      // Download thumbnail
      final response = await client.download(
        imageUrl,
        tempPath,
        cancelToken: cancelToken,
        options: Options(
          receiveTimeout: const Duration(seconds: 10),
          headers: {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
          },
        ),
      );

      if (response.statusCode != 200 || !await tempFile.exists()) {
        return null;
      }

      final inputImage = InputImage.fromFilePath(tempPath);
      textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final recognizedText = await textRecognizer.processImage(inputImage);

      final rawText = recognizedText.text.trim();
      if (rawText.isEmpty) return null;

      // Filter out single character noises
      final cleanedLines = rawText
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.length > 2)
          .toList();

      if (cleanedLines.isEmpty) return null;
      return cleanedLines.join('\n');
    } catch (_) {
      // Graceful fallback: return null if image download or OCR fails
      return null;
    } finally {
      await textRecognizer?.close();
      if (tempFile != null && await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
    }
  }
}
