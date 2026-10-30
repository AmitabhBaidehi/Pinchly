import 'package:dio/dio.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note_schema.dart';

class GenerationRequest {
  final ExtractedContent content;
  final NoteCategory category;
  final NoteLanguage language;
  final String? userNotes;
  final String modelId;

  const GenerationRequest({
    required this.content,
    required this.category,
    this.language = NoteLanguage.en,
    this.userNotes,
    this.modelId = 'gemini-2.5-flash',
  });
}

abstract interface class INoteGenerationProvider {
  Future<Result<NoteSchema>> generate(
    GenerationRequest request, {
    CancelToken? cancelToken,
  });
}
