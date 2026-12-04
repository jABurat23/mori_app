import 'package:drift/drift.dart';

import 'chapters.dart';

/// Progress and read status. One row per chapter, created on first open
/// (`docs/DATABASE.md` §3.7).
///
/// Index on updated_at supports history queries ordered by read_at DESC.
///
/// `is_read` is a boolean stored as INTEGER (0/1) with a CHECK constraint.
/// `is_completed` is intentionally not stored — read state is binary.
/// `progress_fraction` is relative (0.0–1.0), never a pixel offset.
@TableIndex(name: 'idx_chapter_state_upd', columns: {#updatedAt})
@DataClassName('ChapterStateData')
class ChapterState extends Table {
  /// REFERENCES chapters(id) ON DELETE CASCADE, PRIMARY KEY
  TextColumn get chapterId =>
      text().references(Chapters, #id, onDelete: KeyAction.cascade)();

  /// Set to true when the reader reaches the last page or the user marks
  /// the chapter read. Stored as INTEGER 0/1.
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();

  IntColumn get lastPageIndex => integer().nullable()();

  /// 0.0–1.0 within the chapter
  RealColumn get progressFraction => real().nullable()();

  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {chapterId};

  @override
  List<String> get customConstraints => [
    'CHECK (progress_fraction IS NULL OR (progress_fraction >= 0.0 AND progress_fraction <= 1.0))',
  ];
}
