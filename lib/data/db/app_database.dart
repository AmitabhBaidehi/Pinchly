import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'notes_table.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [
  NotesTable,
  SourceContentsTable,
  TagsTable,
  NoteTagsTable,
  SettingsTable,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 2) {
          await m.createTable(tagsTable);
          await m.createTable(noteTagsTable);
          await m.createTable(settingsTable);
          await m.createIndex(Index('idx_notes_source_url', 'CREATE INDEX IF NOT EXISTS idx_notes_source_url ON notes_table (source_url)'));
          await m.createIndex(Index('idx_notes_title', 'CREATE INDEX IF NOT EXISTS idx_notes_title ON notes_table (title)'));
          await m.createIndex(Index('idx_notes_updated_at', 'CREATE INDEX IF NOT EXISTS idx_notes_updated_at ON notes_table (updated_at)'));
        }
      },
    );
  }

  static QueryExecutor _openConnection() {
    return LazyDatabase(() async {
      final dbFolder = await getApplicationDocumentsDirectory();
      final file = File(p.join(dbFolder.path, 'noteloom.sqlite'));
      return NativeDatabase.createInBackground(file);
    });
  }
}
