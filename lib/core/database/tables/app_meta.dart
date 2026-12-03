import 'package:drift/drift.dart';

/// App metadata keys: `schema_version`, `install_id`, `first_run_at`,
/// `last_backup_at`, `last_update_check_at` (`docs/DATABASE.md` §3.12).
@DataClassName('AppMetaData')
class AppMeta extends Table {
  TextColumn get key => text()();

  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
