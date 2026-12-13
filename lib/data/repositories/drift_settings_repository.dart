import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/utilities/clock.dart';
import '../../domain/repositories/settings_repository.dart';

/// Drift-backed [SettingsRepository] over the `settings` table.
///
/// One transaction per write, so a value and its `updated_at` (epoch millis
/// from the injected [Clock]) land together.
final class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db, {required this.clock});

  final AppDatabase _db;
  final Clock clock;

  @override
  Future<String?> get(String key) async {
    final row = await (_db.select(
      _db.settings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  @override
  Future<void> set(String key, String value) => _db.transaction(() async {
    final now = clock.now().toUtc().millisecondsSinceEpoch;
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion(
            key: Value(key),
            value: Value(value),
            updatedAt: Value(now),
          ),
        );
  });

  @override
  Future<void> remove(String key) => _db.transaction(() async {
    await (_db.delete(_db.settings)..where((t) => t.key.equals(key))).go();
  });

  @override
  Stream<String?> watch(String key) {
    final query = _db.select(_db.settings)..where((t) => t.key.equals(key));
    return query.watch().map((rows) => rows.isEmpty ? null : rows.first.value);
  }
}
