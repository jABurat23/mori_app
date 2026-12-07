import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';

import '../../generated_migrations/schema.dart';

/// Locks the shipped schema to `drift_schemas/drift_schema_v1.json`.
///
/// The generated `DatabaseAtV1` builds the snapshot schema in memory; the real
/// [AppDatabase] builds its own through `onCreate`. If a table, column, index,
/// constraint, trigger or the `manga_fts` virtual table changes without
/// regenerating the snapshot, the two disagree and this test fails.
///
/// Until the first public release, regenerate the snapshot in the same commit as
/// the schema change (`docs/DATABASE.md` §6). After release, v1 is frozen.
void main() {
  test('a fresh database matches the v1 snapshot', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    // Strict: nothing may exist that the snapshot does not know about. FTS5's
    // shadow tables are skipped because `manga_fts` is a VirtualTableInfo.
    await verifier.migrateAndValidate(
      db,
      AppDatabase.targetSchemaVersion,
      options: const ValidationOptions(validateDropped: true),
    );
  });
}
