import 'package:dio/dio.dart';
import 'package:pinchly/core/errors/error_messages.dart';
import 'package:pinchly/core/result.dart';
import 'package:pinchly/domain/entities/note_schema.dart';
import 'package:pinchly/domain/interfaces/i_note_generation_provider.dart';

class OfflineNoteProvider implements INoteGenerationProvider {
  const OfflineNoteProvider();

  @override
  Future<Result<NoteSchema>> generate(
    GenerationRequest request, {
    CancelToken? cancelToken,
  }) async {
    return Result.failure(ErrorMessages.offlineModeBlocked);
  }
}
