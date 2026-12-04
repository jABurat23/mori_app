import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'fts.dart';
import 'tables/app_meta.dart';
import 'tables/bookmarks.dart';
import 'tables/chapter_state.dart';
import 'tables/chapters.dart';
import 'tables/library_entries.dart';
import 'tables/manga.dart';
import 'tables/manga_sources.dart';
import 'tables/pages.dart';
import 'tables/settings.dart';
import 'tables/source_fetch_cache.dart';
import 'tables/sources.dart';
import 'views/reading_history.dart';

part 'app_database.g.dart';

/// The full MORI SQLite database.
///
/// All tables, the `reading_history` view and the `manga_fts` index are defined per
/// `docs/DATABASE.md`.
/// Migration strategy starts at version 1. Every migration gets its own test
/// (built against the previous schema, then migrated, then data survival is
/// asserted).
///
/// PRAGMAs are enforced in `beforeOpen` — `foreign_keys = ON` is easy to forget
/// and silently disables every `ON DELETE CASCADE` (`docs/DATABASE.md` §2).
///
/// Schema version is tracked by Drift via `PRAGMA user_version` — `app_meta`
/// is reserved for `install_id`, `first_run_at`, `last_backup_at`,
/// `last_update_check_at` (`docs/DATABASE.md` §3.12). Do not duplicate
/// `schema_version` here; two sources of truth will drift apart.
@DriftDatabase(
  tables: [
    Manga,
    Sources,
    MangaSources,
    Chapters,
    Pages,
    LibraryEntries,
    ChapterState,
    Bookmarks,
    Settings,
    SourceFetchCache,
    AppMeta,
  ],
  views: [ReadingHistory],
)
class AppDatabase extends _$AppDatabase {
  /// Opens the database at `<appSupport>/mori.sqlite`.
  ///
  /// `driftDatabase` from `drift_flutter` resolves the platform-appropriate
  /// `QueryExecutor` (native on Windows, IndexedDB on the web).
  AppDatabase() : super(driftDatabase(name: 'mori'));

  /// For testing with an in-memory database.
  AppDatabase.forTesting(super.executor);

  /// Schema version — starts at 1 (`docs/DATABASE.md` §1).
  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      // FTS5 virtual tables and triggers cannot be expressed in Drift's table API,
      // so they run here. Every statement is IF NOT EXISTS: a future migration must
      // re-run this same batch idempotently after any rebuild of `manga`.
      for (final statement in mangaFtsStatements) {
        await customStatement(statement);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA journal_mode = WAL;');
      await customStatement('PRAGMA foreign_keys = ON;');
      await customStatement('PRAGMA synchronous = NORMAL;');
      await customStatement('PRAGMA busy_timeout = 5000;');
      await customStatement('PRAGMA temp_store = MEMORY;');
    },
    onUpgrade: (Migrator m, int from, int to) async {
      // No migrations shipped yet. Any future migration must:
      // 1. Copy the database file to `backups/pre-migration.db`
      // 2. Perform the schema change (add, backfill, deprecate — never DROP)
      // 3. Verify data survives
    },
  );
}
