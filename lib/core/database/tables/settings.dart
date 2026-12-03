import 'package:drift/drift.dart';

/// Typed key/value settings. Window geometry lives here too
/// (`docs/DATABASE.md` §3.10).
///
/// Keep it a string map at the storage layer; expose typed Dart accessors.
@DataClassName('SettingsData')
class Settings extends Table {
  TextColumn get key => text()();

  TextColumn get value => text()();

  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {key};
}
