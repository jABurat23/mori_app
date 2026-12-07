import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/utilities/clock.dart';
import '../../domain/entities/manga.dart';
import '../../domain/exceptions/entity_not_found_exception.dart';
import '../../domain/repositories/manga_merge_repository.dart';
import '../mappers/manga_mapper.dart';

/// Drift-backed [MangaMergeRepository].
final class DriftMangaMergeRepository implements MangaMergeRepository {
  DriftMangaMergeRepository(this._db, {required this.clock});

  final AppDatabase _db;
  final Clock clock;

  @override
  Future<List<List<Manga>>> findDuplicateGroups() async {
    final rows = await _db.select(_db.manga).get();

    final groups = <String, List<MangaData>>{};
    for (final row in rows) {
      final title = row.title.trim().toLowerCase();
      final author = (row.author ?? '').trim().toLowerCase();
      groups.putIfAbsent('$title\u0000$author', () => <MangaData>[]).add(row);
    }

    final result = <List<Manga>>[];
    for (final group in groups.values) {
      if (group.length < 2) {
        continue;
      }
      group.sort((a, b) {
        final byCreated = a.createdAt.compareTo(b.createdAt);
        return byCreated != 0 ? byCreated : a.id.compareTo(b.id);
      });
      result.add(<Manga>[for (final row in group) row.toEntity()]);
    }

    result.sort(
      (a, b) =>
          a.first.title.toLowerCase().compareTo(b.first.title.toLowerCase()),
    );
    return result;
  }

  @override
  Future<void> merge({
    required String keepMangaId,
    required String mergeMangaId,
  }) {
    if (keepMangaId == mergeMangaId) {
      throw ArgumentError('A title cannot be merged into itself');
    }

    return _db.transaction(() async {
      final keep = await (_db.select(
        _db.manga,
      )..where((t) => t.id.equals(keepMangaId))).getSingleOrNull();
      if (keep == null) {
        throw EntityNotFoundException('manga', keepMangaId);
      }
      final duplicate = await (_db.select(
        _db.manga,
      )..where((t) => t.id.equals(mergeMangaId))).getSingleOrNull();
      if (duplicate == null) {
        throw EntityNotFoundException('manga', mergeMangaId);
      }

      await (_db.update(_db.mangaSources)
            ..where((t) => t.mangaId.equals(mergeMangaId)))
          .write(MangaSourcesCompanion(mangaId: Value(keepMangaId)));

      await (_db.delete(
        _db.manga,
      )..where((t) => t.id.equals(mergeMangaId))).go();

      await (_db.update(
        _db.manga,
      )..where((t) => t.id.equals(keepMangaId))).write(
        MangaCompanion(
          updatedAt: Value(clock.now().toUtc().millisecondsSinceEpoch),
        ),
      );
    });
  }
}
