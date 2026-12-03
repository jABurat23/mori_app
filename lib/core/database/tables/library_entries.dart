import 'package:drift/drift.dart';

import 'manga.dart';

/// One per manga, not per source. The library is a set of titles
/// (`docs/DATABASE.md` §3.6).
///
/// UNIQUE (manga_id) enforced by primary key.
@DataClassName('LibraryEntryData')
class LibraryEntries extends Table {
  /// REFERENCES manga(id) ON DELETE CASCADE
  TextColumn get mangaId => text()
      .references(Manga, #id, onDelete: KeyAction.cascade)();

  /// reading|completed|on_hold|plan_to_read|dropped
  TextColumn get status => text().withDefault(const Constant('plan_to_read'))();

  IntColumn get isFavorite => integer().withDefault(const Constant(0))();

  /// Manual ordering; null = auto.
  IntColumn get sortOrder => integer().nullable()();

  TextColumn get notes => text().nullable()();

  IntColumn get addedAt => integer()();

  IntColumn get lastReadAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {mangaId};
}
