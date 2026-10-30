import 'package:dio/dio.dart';
import 'package:noteloom/core/errors/error_messages.dart';
import 'package:noteloom/core/result.dart';
import 'package:noteloom/domain/entities/note_schema.dart';
import 'package:noteloom/domain/interfaces/i_note_generation_provider.dart';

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
