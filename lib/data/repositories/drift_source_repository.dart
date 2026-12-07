import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/source.dart';
import '../../domain/exceptions/entity_not_found_exception.dart';
import '../../domain/exceptions/source_in_use_exception.dart';
import '../../domain/repositories/source_repository.dart';
import '../mappers/source_mapper.dart';

/// Drift-backed [SourceRepository].
final class DriftSourceRepository implements SourceRepository {
  DriftSourceRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<Source>> watchInstalled() {
    final query = _db.select(_db.sources)
      ..orderBy([(t) => OrderingTerm.asc(t.displayName)]);
    return query.watch().map(
      (rows) => <Source>[for (final row in rows) row.toEntity()],
    );
  }

  @override
  Future<Source?> find(String sourceId) async {
    final query = _db.select(_db.sources)..where((t) => t.id.equals(sourceId));
    final row = await query.getSingleOrNull();
    return row?.toEntity();
  }

  @override
  Future<void> upsert(Source source) async {
    await _db.into(_db.sources).insertOnConflictUpdate(source.toCompanion());
  }

  @override
  Future<void> setEnabled(String sourceId, {required bool enabled}) async {
    final updated =
        await (_db.update(_db.sources)..where((t) => t.id.equals(sourceId)))
            .write(SourcesCompanion(enabled: Value(enabled)));
    if (updated == 0) {
      throw EntityNotFoundException('source', sourceId);
    }
  }

  @override
  Future<void> remove(String sourceId) async {
    await _db.transaction(() async {
      final references = _db.selectOnly(_db.mangaSources)
        ..addColumns([_db.mangaSources.mangaId])
        ..where(_db.mangaSources.sourceId.equals(sourceId));
      final rows = await references.get();
      if (rows.isNotEmpty) {
        throw SourceInUseException(sourceId, rows.length);
      }

      final deleted = await (_db.delete(
        _db.sources,
      )..where((t) => t.id.equals(sourceId))).go();
      if (deleted == 0) {
        throw EntityNotFoundException('source', sourceId);
      }
    });
  }
}
