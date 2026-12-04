import 'package:drift/drift.dart';

import 'chapters.dart';

/// Dimension cache. Rows are written only after a chapter has been opened
/// (`docs/DATABASE.md` §3.5).
///
/// PRIMARY KEY (chapter_id, page_index).
///
/// CONSTRAINTS:
///   CHECK (page_index >= 0) — page index cannot be negative.
///   CHECK (json_valid(headers)) — headers must be valid JSON if present.
///   NOTE: `pages.url` may be short-lived (sources hand out time-limited URLs).
///     Treat it as valid only while `fetched_at` is recent. On 401/403/expiry,
///     the reader asks the repository to re-resolve — the reader never imports
///     a source.
@DataClassName('PageData')
class Pages extends Table {
  /// REFERENCES chapters(id) ON DELETE CASCADE
  TextColumn get chapterId =>
      text().references(Chapters, #id, onDelete: KeyAction.cascade)();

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
    'CHECK (page_index >= 0)',
    'CHECK (json_valid(headers))',
  ];
}
