import 'package:drift/drift.dart';

import 'manga.dart';
import 'sources.dart';

/// One series, N source records. Chapters hang off `manga_sources`, not `manga`
/// — one series on three sources has three different chapter lists
/// (`docs/DATABASE.md` §3.3).
///
/// UNIQUE (source_id, source_manga_key) enforced via [uniqueKeys].
@DataClassName('MangaSourceData')
class MangaSources extends Table {
  TextColumn get id => text()();

  /// REFERENCES manga(id) ON DELETE CASCADE
  TextColumn get mangaId => text().references(Manga, #id, onDelete: KeyAction.cascade)();

  /// REFERENCES sources(id) ON DELETE CASCADE
  TextColumn get sourceId => text().references(Sources, #id, onDelete: KeyAction.cascade)();

  /// Source's key for this series.
  TextColumn get sourceMangaKey => text()();

  TextColumn get sourceUrl => text().nullable()();

  /// Title as the source spells it.
  TextColumn get sourceTitle => text().nullable()();

  /// For Updates detection.
  RealColumn get latestChapterNumber => real().nullable()();

  IntColumn get chapterCount => integer().nullable()();

  /// ok|stale|unavailable
  TextColumn get status => text().withDefault(const Constant('ok'))();

  IntColumn get lastSyncedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {sourceId, sourceMangaKey},
  ];
}
