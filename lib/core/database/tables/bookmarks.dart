import 'package:drift/drift.dart';

import 'chapters.dart';
import 'manga.dart';

@DataClassName('BookmarkData')
class Bookmarks extends Table {
  TextColumn get id => text()();

  /// REFERENCES manga(id) ON DELETE CASCADE
  TextColumn get mangaId => text().references(Manga, #id, onDelete: KeyAction.cascade)();

  /// REFERENCES chapters(id) ON DELETE CASCADE
  TextColumn get chapterId => text()
      .references(Chapters, #id, onDelete: KeyAction.cascade)();

  IntColumn get pageIndex => integer()();

  TextColumn get note => text().nullable()();

  /// Optional local thumb.
  TextColumn get thumbnailPath => text().nullable()();

  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}
