import 'package:drift/drift.dart';

import 'manga_sources.dart';

/// Keep both `number` and `number_display`. Sorting needs a number; display
/// needs the original (`docs/DATABASE.md` §3.4).
///
/// INDEXES:
///   idx_chapters_ms (manga_source_id, number, number_display) — per-source
///     chapter listing ordered by number.
///   idx_chapters_lang (manga_source_id, lang) — language filtering.
///
/// CONSTRAINTS:
///   UNIQUE (manga_source_id, source_chapter_key) — one row per source chapter.
///   fetched_at is required — set when the chapter is first fetched.
@DataClassName('ChapterData')
@TableIndex(
  name: 'idx_chapters_ms',
  columns: {#mangaSourceId, #number, #numberDisplay},
)
@TableIndex(name: 'idx_chapters_lang', columns: {#mangaSourceId, #lang})
class Chapters extends Table {
  TextColumn get id => text()();

  /// REFERENCES manga_sources(id) ON DELETE CASCADE
  TextColumn get mangaSourceId =>
      text().references(MangaSources, #id, onDelete: KeyAction.cascade)();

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

  /// Required — set when the chapter is first fetched.
  IntColumn get fetchedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {mangaSourceId, sourceChapterKey},
  ];
}
