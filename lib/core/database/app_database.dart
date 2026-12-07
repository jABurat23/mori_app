import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'connection.dart';
import 'fts.dart';
import 'pre_migration_backup.dart';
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
/// Connection-level PRAGMAs run in `DriftNativeOptions.setup`; `foreign_keys = ON`
/// is enforced in `beforeOpen` — it is easy to forget and silently disables every
/// `ON DELETE CASCADE` (`docs/DATABASE.md` §2).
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
  AppDatabase._(super.executor);

  /// For testing with an in-memory (or file-backed) executor.
  AppDatabase.forTesting(super.executor);

  /// Opens `<ApplicationSupportDirectory>/mori.sqlite`.
  ///
  /// An older database is first copied to
  /// `<ApplicationSupportDirectory>/backups/pre-migration-v<from>.db` with
  /// `VACUUM INTO`. A database written by a newer build is refused instead of
  /// opened (`DatabaseTooNewException`).
  static Future<AppDatabase> open() async {
    final databaseFile = await resolveDatabaseFile();

    final backup = await backupIfUpgrading(
      dbFile: databaseFile,
      targetVersion: targetSchemaVersion,
      backupDir: resolveBackupDirectory(databaseFile),
    );

    final database = AppDatabase._(
      driftDatabase(
        name: 'mori',
        native: DriftNativeOptions(
          databasePath: () async => databaseFile.path,
          setup: applyConnectionSetup,
        ),
      ),
    );

    // Force the lazy connection open so migrations and `beforeOpen` run now.
    // If this throws, the pre-migration backup above is kept (DATABASE.md §6).
    await database.customSelect('SELECT 1').get();

    // Retention: keep the copy only on failure.
    if (backup != null) {
      await backup.delete();
    }

    return database;
  }

  /// Schema version this build targets — starts at 1 (`docs/DATABASE.md` §1).
  static const int targetSchemaVersion = 1;

  @override
  int get schemaVersion => targetSchemaVersion;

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
      // Connection-level PRAGMAs (WAL, synchronous, busy_timeout, temp_store) run
      // in `applyConnectionPragmas` before Drift opens the database. Only
      // `foreign_keys` belongs here — it must run after migrations.
      await customStatement('PRAGMA foreign_keys = ON;');
    },
    onUpgrade: (Migrator m, int from, int to) async {
      // The pre-migration backup already happened in `open()` before Drift opened
      // the file: `VACUUM INTO` cannot run inside the transaction Drift uses for
      // migrations. Future migrations still must add/backfill/deprecate — never
      // DROP user data.
    },
  );
}
