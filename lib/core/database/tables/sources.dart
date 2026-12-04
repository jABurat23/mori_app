import 'package:drift/drift.dart';

/// Installed adapters. `enabled = 0` never cascades — it only hides the source
/// from Browse (`docs/DATABASE.md` §3.2).
///
/// `enabled` is stored as INTEGER 0/1 with a CHECK constraint.
/// `kind` is an enum: builtin|local|extension.
/// `config` must be valid JSON.
@DataClassName('SourceData')
class Sources extends Table {
  /// 'local', 'mangadex', 'js:example.org'
  TextColumn get id => text()();

  TextColumn get displayName => text()();

  TextColumn get version => text()();

  /// builtin|local|extension
  TextColumn get kind => text()();

  TextColumn get lang => text().withDefault(const Constant('all'))();

  /// 1=true, 0=false. Stored as INTEGER 0/1.
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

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
    'CHECK (enabled IN (0, 1))',
  ];
}
