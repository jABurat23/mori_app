import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/utilities/clock.dart';
import '../../domain/entities/source.dart';
import '../../domain/enums/source_kind.dart';
import '../../domain/exceptions/entity_not_found_exception.dart';
import '../../domain/exceptions/source_in_use_exception.dart';
import '../../domain/repositories/source_repository.dart';
import '../mappers/source_mapper.dart';

/// Drift-backed [SourceRepository].
final class DriftSourceRepository implements SourceRepository {
  DriftSourceRepository(this._db, {required this.clock});

  final AppDatabase _db;
  final Clock clock;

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
    await _db
        .into(_db.sources)
        .insert(
          source.toCompanion(),
          onConflict: DoUpdate(
            (_) => source.toMetadataCompanion(),
            target: [_db.sources.id],
          ),
        );
  }

  @override
  Future<void> ensureBuiltinSources() => _db.transaction(() async {
    final now = clock.now();
    for (final builtin in _builtins) {
      // Insert-only: re-registering an adapter must never rewrite an existing
      // row, its enabled flag or its installed_at.
      if (await find(builtin.id) != null) {
        continue;
      }
      await _db
          .into(_db.sources)
          .insert(
            Source(
              id: builtin.id,
              displayName: builtin.displayName,
              version: builtin.version,
              kind: builtin.kind,
              lang: builtin.lang,
              installedAt: now,
              updatedAt: now,
            ).toCompanion(),
          );
    }
  });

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

/// The adapters MORI can ship without user configuration.
const List<_BuiltinSource> _builtins = <_BuiltinSource>[
  _BuiltinSource(
    id: 'local',
    displayName: 'Local Files',
    kind: SourceKind.local,
    version: '1.0.0',
    lang: 'all',
  ),
  _BuiltinSource(
    id: 'mangadex',
    displayName: 'MangaDex',
    kind: SourceKind.builtin,
    version: '1.0.0',
    lang: 'all',
  ),
];

final class _BuiltinSource {
  const _BuiltinSource({
    required this.id,
    required this.displayName,
    required this.kind,
    required this.version,
    required this.lang,
  });

  final String id;
  final String displayName;
  final SourceKind kind;
  final String version;

  /// Builtins advertise the whole catalogue; the adapter decides on a per-title
  /// basis which translations it can serve.
  final String lang;
}
