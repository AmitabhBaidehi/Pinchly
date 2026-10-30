import 'dart:convert';
import 'package:drift/drift.dart';
import '../../domain/entities/note.dart';
import 'app_database.dart';

@TableIndex(name: 'idx_notes_source_url', columns: {#sourceUrl})
@TableIndex(name: 'idx_notes_title', columns: {#title})
@TableIndex(name: 'idx_notes_updated_at', columns: {#updatedAt})
class NotesTable extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get category => text()();
  TextColumn get summary => text().withDefault(const Constant(''))();
  TextColumn get contentJson => text().withDefault(const Constant('{}'))();
  TextColumn get contentMarkdown => text().withDefault(const Constant(''))();
  TextColumn get sourceUrl => text().withDefault(const Constant(''))();
  TextColumn get sourcePlatform => text().withDefault(const Constant('Web'))();
  TextColumn get extractionStatus => text().withDefault(const Constant('completed'))();
  TextColumn get aiProvider => text().withDefault(const Constant('none'))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  BoolColumn get isFavourite => boolean().withDefault(const Constant(false))();
  TextColumn get tagsJson => text().withDefault(const Constant('[]'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SourceContentsTable extends Table {
  TextColumn get id => text()();
  TextColumn get noteId => text()();
  TextColumn get contentType => text()();
  TextColumn get contentText => text()();
  TextColumn get language => text().withDefault(const Constant('en'))();
  TextColumn get origin => text()(); // extracted, user_provided, ai_generated
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class TagsTable extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().unique()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class NoteTagsTable extends Table {
  TextColumn get noteId => text()();
  TextColumn get tagId => text()();

  @override
  Set<Column<Object>> get primaryKey => {noteId, tagId};
}

class SettingsTable extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

Note noteFromRow(NotesTableData row) {
  List<String> tags = <String>[];
  try {
    final dynamic decoded = jsonDecode(row.tagsJson);
    if (decoded is List) {
      tags = decoded.map((dynamic e) => e.toString()).toList();
    }
  } catch (_) {}

  return Note(
    id: row.id,
    title: row.title,
    category: row.category,
    summary: row.summary,
    contentJson: row.contentJson,
    contentMarkdown: row.contentMarkdown,
    sourceUrl: row.sourceUrl,
    sourcePlatform: row.sourcePlatform,
    extractionStatus: row.extractionStatus,
    aiProvider: row.aiProvider,
    createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt),
    updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAt),
    isFavourite: row.isFavourite,
    tags: tags,
  );
}
