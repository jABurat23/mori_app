import 'package:drift/drift.dart';

import 'manga_sources.dart';

/// Keep both `number` and `number_display`. Sorting needs a number; display
/// needs the original (`docs/DATABASE.md` §3.4).
///
/// Index on manga_source_id supports listing chapters for a source without
/// table scans. Index on (manga_source_id, lang) supports language filtering.
@TableIndex(name: 'idx_chapters_ms', columns: {#mangaSourceId})
@TableIndex(name: 'idx_chapters_lang', columns: {#mangaSourceId, #lang})
@DataClassName('ChapterData')
class Chapters extends Table {
  TextColumn get id => text()();

  /// REFERENCES manga_sources(id) ON DELETE CASCADE
  TextColumn get mangaSourceId => text()
      .references(MangaSources, #id, onDelete: KeyAction.cascade)();

  /// Source's chapter key.
  TextColumn get sourceChapterKey => text()();

  /// Parsed; null if unparseable.
  RealColumn get number => real().nullable()();

  /// '12.5', 'Oneshot', 'Extra 1'
  TextColumn get numberDisplay => text()();

  TextColumn get title => text().nullable()();

  TextColumn get volume => text().nullable()();

  TextColumn get lang => text().nullable()();

  IntColumn get pageCount => integer().nullable()();

  IntColumn get publishedAt => integer().nullable()();

  IntColumn get fetchedAt => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {mangaSourceId, sourceChapterKey},
  ];
}
