import 'package:drift/drift.dart';

/// Installed adapters. `enabled = 0` never cascades — it only hides the source
/// from Browse (`docs/DATABASE.md` §3.2).
@DataClassName('SourceData')
class Sources extends Table {
  /// 'local', 'mangadex', 'js:example.org'
  TextColumn get id => text()();

  TextColumn get displayName => text()();

  TextColumn get version => text()();

  /// builtin|local|extension
  TextColumn get kind => text()();

  TextColumn get lang => text().withDefault(const Constant('all'))();

  /// 1=true, 0=false
  IntColumn get enabled => integer().withDefault(const Constant(1))();

  /// JSON, adapter-owned.
  TextColumn get config => text().withDefault(const Constant('{}'))();

  IntColumn get installedAt => integer()();

  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (kind IN (\'builtin\', \'local\', \'extension\'))',
    'CHECK (json_valid(config))',
  ];
}
