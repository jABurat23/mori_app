import 'package:drift/drift.dart';

/// App metadata keys: `install_id`, `first_run_at`, `last_backup_at`,
/// `last_update_check_at` (`docs/DATABASE.md` §3.12).
///
/// Schema version is NOT stored here — Drift tracks it via `PRAGMA user_version`.
/// See `lib/core/database/app_database.dart`.
@DataClassName('AppMetaData')
class AppMeta extends Table {
  TextColumn get key => text()();

  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
