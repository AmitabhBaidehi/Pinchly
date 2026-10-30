import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/db/app_database.dart';
import '../data/repositories/note_repository.dart';
import '../domain/interfaces/i_note_repository.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final noteRepositoryProvider = Provider<INoteRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return NoteRepository(db);
});
