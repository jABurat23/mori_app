import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;

import '../logging/app_logger.dart';
import 'connection.dart';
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
  include: {'fts.drift'},
)
class AppDatabase extends _$AppDatabase {
  AppDatabase._(super.executor);

  /// For testing with an in-memory (or file-backed) executor.
  AppDatabase.forTesting(super.executor);

  /// Opens `<data root>/mori.sqlite`, where the data root is
  /// `%LOCALAPPDATA%\MORI` on Windows (`docs/DATABASE.md` §2).
  ///
  /// Order matters:
  /// 1. An older database is copied to `<data root>/backups/pre-migration-v<from>.db`
  ///    with `VACUUM INTO`. A database written by a newer build is refused instead
  ///    of opened ([DatabaseTooNewException]).
  /// 2. Backups older than 14 days are pruned. Pruning is best effort — a failure
  ///    is logged and never blocks launch, and it is skipped entirely when step 1
  ///    threw.
  /// 3. The database is opened and forced through migrations and `beforeOpen`.
  ///
  /// Backups are kept after a successful migration: they are the recovery path for
  /// a migration that corrupts data silently.
  ///
  /// [dataDirectory], [now] and [targetVersion] are test seams.
  static Future<AppDatabase> open({
    Directory? dataDirectory,
    DateTime? now,
    @visibleForTesting int? targetVersion,
  }) async {
    final root = dataDirectory ?? await resolveDataDirectory();
    final databaseFile = File(p.join(root.path, 'mori.sqlite'));

    await backupIfUpgrading(
      dbFile: databaseFile,
      targetVersion: targetVersion ?? targetSchemaVersion,
      backupDir: resolveBackupDirectory(databaseFile),
    );

    try {
      await pruneOldBackups(
        resolveBackupDirectory(databaseFile),
        now: now ?? DateTime.now(),
      );
    } catch (error, stackTrace) {
      // Retention is housekeeping; it must never stop the app from starting.
      AppLogger.log.warning('Could not prune old backups', error, stackTrace);
    }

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
    await database.customSelect('SELECT 1').get();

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
