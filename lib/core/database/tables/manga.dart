import 'package:drift/drift.dart';

/// Index on (title, COALESCE(author, '')) prevents duplicate adds of the
/// same series from different sources. Advisory — the UI still asks before
/// merging (`docs/DATABASE.md` §5).
@TableIndex(name: 'idx_manga_title', unique: true, columns: {#title, #author})
@DataClassName('MangaData')
class Manga extends Table {
  /// uuidv7 — MORI ids are UUIDv7 text (rule 1).
  TextColumn get id => text()();

  /// Snapshot at add-time.
  TextColumn get title => text()();

  /// JSON array of alternative titles.
  TextColumn get altTitles => text().withDefault(const Constant('[]'))();

  TextColumn get description => text().nullable()();

  TextColumn get author => text().nullable()();

  TextColumn get artist => text().nullable()();

  /// JSON array of genres.
  TextColumn get genres => text().withDefault(const Constant('[]'))();

  /// unknown|ongoing|completed|hiatus|cancelled
  TextColumn get status => text().withDefault(const Constant('unknown'))();

  IntColumn get year => integer().nullable()();

  /// Local file, downloaded at add-time.
  TextColumn get coverPath => text().nullable()();

  /// Remote fallback only.
  TextColumn get coverUrl => text().nullable()();

  /// Dominant ARGB for placeholder tint.
  IntColumn get coverColor => integer().nullable()();

  /// Epoch millis, UTC.
  IntColumn get createdAt => integer()();

  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (status IN (\'unknown\', \'ongoing\', \'completed\', \'hiatus\', \'cancelled\'))',
    'CHECK (json_valid(alt_titles))',
    'CHECK (json_valid(genres))',
  ];
}
