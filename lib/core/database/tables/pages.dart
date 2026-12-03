import 'package:drift/drift.dart';

import 'chapters.dart';

/// Dimension cache. Rows are written only after a chapter has been opened
/// (`docs/DATABASE.md` §3.5).
///
/// PRIMARY KEY (chapter_id, page_index).
@DataClassName('PageData')
class Pages extends Table {
  /// REFERENCES chapters(id) ON DELETE CASCADE
  TextColumn get chapterId => text()
      .references(Chapters, #id, onDelete: KeyAction.cascade)();

  IntColumn get pageIndex => integer()();

  TextColumn get url => text()();

  /// JSON; Referer etc.
  TextColumn get headers => text().withDefault(const Constant('{}'))();

  IntColumn get width => integer().nullable()();

  IntColumn get height => integer().nullable()();

  IntColumn get byteSize => integer().nullable()();

  IntColumn get fetchedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {chapterId, pageIndex};

  @override
  List<String> get customConstraints => [
    'CHECK (json_valid(headers))',
  ];
}
