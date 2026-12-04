import 'package:drift/drift.dart';

import 'chapters.dart';

/// A bookmark records a specific page within a chapter for a given title.
/// manga_id is intentionally not stored — it is derived by joining chapters ->
/// manga_sources when needed. This prevents denormalization inconsistency.
///
/// INDEXES:
///   idx_bookmarks_chapter (chapter_id, created_at) — lookup bookmarks per chapter
///     ordered by creation time.
///
/// CONSTRAINTS:
///   CHECK (page_index >= 0) — page index cannot be negative.
@DataClassName('BookmarkData')
@TableIndex(name: 'idx_bookmarks_chapter', columns: {#chapterId, #createdAt})
class Bookmarks extends Table {
  TextColumn get id => text()();

  /// REFERENCES chapters(id) ON DELETE CASCADE
  TextColumn get chapterId =>
      text().references(Chapters, #id, onDelete: KeyAction.cascade)();

  IntColumn get pageIndex => integer()();

  TextColumn get note => text().nullable()();

  /// Optional local thumb.
  TextColumn get thumbnailPath => text().nullable()();

  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => ['CHECK (page_index >= 0)'];
}
