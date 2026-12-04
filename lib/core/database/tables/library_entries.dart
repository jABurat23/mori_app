import 'package:drift/drift.dart';

import 'manga.dart';

/// One per manga, not per source. The library is a set of titles
/// (`docs/DATABASE.md` §3.6).
///
/// Indexes:
///   idx_library_status (status, last_read_at) — listing by status ordered by
///     most recently read.
///   idx_library_added (added_at DESC) — newest additions first.
///
/// CONSTRAINTS:
///   CHECK (status IN (...)) — enum values only.
///   CHECK (is_favorite IN (0, 1)) — boolean stored as INTEGER.
///
/// The library is a set of titles, not source entries. One series followed on
/// two sources has one library card.
@DataClassName('LibraryEntryData')
@TableIndex(name: 'idx_library_status', columns: {#status, #lastReadAt})
@TableIndex(name: 'idx_library_added', columns: {#addedAt})
class LibraryEntries extends Table {
  /// REFERENCES manga(id) ON DELETE CASCADE
  TextColumn get mangaId =>
      text().references(Manga, #id, onDelete: KeyAction.cascade)();

  /// reading|completed|on_hold|plan_to_read|dropped
  TextColumn get status => text().withDefault(const Constant('plan_to_read'))();

  /// Favorited flag. Stored as INTEGER 0/1.
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();

  /// Manual ordering; null = auto.
  IntColumn get sortOrder => integer().nullable()();

  TextColumn get notes => text().nullable()();

  IntColumn get addedAt => integer()();

  IntColumn get lastReadAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {mangaId};

  @override
  List<String> get customConstraints => [
    "CHECK (status IN ('reading', 'completed', 'on_hold', 'plan_to_read', 'dropped'))",
    'CHECK (is_favorite IN (0, 1))',
  ];
}
