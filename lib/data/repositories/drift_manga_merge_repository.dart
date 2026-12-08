import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/utilities/clock.dart';
import '../../domain/entities/library_entry.dart';
import '../../domain/entities/manga.dart';
import '../../domain/exceptions/entity_not_found_exception.dart';
import '../../domain/read_models/duplicate_group.dart';
import '../../domain/repositories/manga_merge_repository.dart';
import '../../domain/value_objects/title_normalizer.dart';
import '../cover_files.dart';
import '../mappers/library_mapper.dart';
import '../mappers/manga_mapper.dart';

/// Drift-backed [MangaMergeRepository].
final class DriftMangaMergeRepository implements MangaMergeRepository {
  DriftMangaMergeRepository(this._db, {required this.clock});

  final AppDatabase _db;
  final Clock clock;

  @override
  Future<List<DuplicateGroup>> findDuplicateGroups() async {
    final rows = await _db.select(_db.manga).get();

    final groups = <String, List<MangaData>>{};
    for (final row in rows) {
      final key = normalizeTitle(row.title);
      if (key.isEmpty) {
        continue;
      }
      groups.putIfAbsent(key, () => <MangaData>[]).add(row);
    }

    final result = <DuplicateGroup>[];
    for (final group in groups.values) {
      if (group.length < 2) {
        continue;
      }
      group.sort((a, b) {
        final byCreated = a.createdAt.compareTo(b.createdAt);
        return byCreated != 0 ? byCreated : a.id.compareTo(b.id);
      });

      final authors = <String>{
        for (final row in group) (row.author ?? '').trim().toLowerCase(),
      };

      result.add(
        DuplicateGroup(
          items: <Manga>[for (final row in group) row.toEntity()],
          authorsDiffer: authors.length > 1,
        ),
      );
    }

    result.sort(
      (a, b) =>
          normalizeTitle(a.items.first.title)
              .compareTo(normalizeTitle(b.items.first.title)),
    );
    return result;
  }

  @override
  Future<void> merge({
    required String keepMangaId,
    required String mergeMangaId,
  }) async {
    if (keepMangaId == mergeMangaId) {
      throw ArgumentError('A title cannot be merged into itself');
    }

    final duplicateCoverPath = await _db.transaction<String?>(() async {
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

      await _mergeManga(keep, duplicate);
      await _moveSourceRecords(keepMangaId, mergeMangaId);
      await _mergeEntries(keepMangaId, mergeMangaId);

      await (_db.delete(
        _db.manga,
      )..where((t) => t.id.equals(mergeMangaId))).go();

      return duplicate.coverPath;
    });

    // After the transaction: the file system is not part of the database and a
    // locked cover must not roll back a successful merge.
    await deleteCoverFileIfUnreferenced(_db, duplicateCoverPath);
  }

  Future<void> _mergeManga(MangaData keep, MangaData duplicate) async {
    final keepEntity = keep.toEntity();
    final duplicateEntity = duplicate.toEntity();

    final altTitles = _unionText(
      keepEntity.altTitles,
      duplicateEntity.altTitles,
    );
    // The duplicate's own title is a real alternative name once its row is
    // gone, so preserve it unless it is the kept title spelled differently.
    final duplicateTitle = duplicateEntity.title;
    if (duplicateTitle.trim().isNotEmpty &&
        normalizeTitle(duplicateTitle) != normalizeTitle(keepEntity.title)) {
      final seen = <String>{
        for (final value in altTitles) value.trim().toLowerCase(),
      };
      if (seen.add(duplicateTitle.trim().toLowerCase())) {
        altTitles.add(duplicateTitle);
      }
    }

    // Every other column stays the kept title's: merging must not silently
    // rewrite the metadata the user chose.
    await (_db.update(
      _db.manga,
    )..where((t) => t.id.equals(keepEntity.id))).write(
      Manga(
        id: keepEntity.id,
        title: keepEntity.title,
        altTitles: altTitles,
        description: keepEntity.description,
        author: keepEntity.author,
        artist: keepEntity.artist,
        genres: keepEntity.genres,
        status: keepEntity.status,
        year: keepEntity.year,
        coverPath: keepEntity.coverPath,
        coverUrl: keepEntity.coverUrl,
        coverColor: keepEntity.coverColor,
        createdAt: keepEntity.createdAt,
        updatedAt: clock.now(),
      ).toCompanion(),
    );
  }

  Future<void> _moveSourceRecords(String keepMangaId, String mergeMangaId) =>
      (_db.update(_db.mangaSources)
            ..where((t) => t.mangaId.equals(mergeMangaId)))
          .write(MangaSourcesCompanion(mangaId: Value(keepMangaId)));

  Future<void> _mergeEntries(String keepMangaId, String mergeMangaId) async {
    final keepRow = await (_db.select(
      _db.libraryEntries,
    )..where((t) => t.mangaId.equals(keepMangaId))).getSingleOrNull();
    final duplicateRow = await (_db.select(
      _db.libraryEntries,
    )..where((t) => t.mangaId.equals(mergeMangaId))).getSingleOrNull();

    if (duplicateRow == null) {
      return;
    }

    if (keepRow == null) {
      // The duplicate's card becomes the kept title's card. This must happen
      // before the duplicate manga is deleted, or the cascade removes it.
      await (_db.update(_db.libraryEntries)
            ..where((t) => t.mangaId.equals(mergeMangaId)))
          .write(LibraryEntriesCompanion(mangaId: Value(keepMangaId)));
      return;
    }

    final keepEntry = keepRow.toEntity();
    final duplicateEntry = duplicateRow.toEntity();
    final merged = LibraryEntry(
      mangaId: keepMangaId,
      // Shelf and manual order are the user's decision on the kept card.
      status: keepEntry.status,
      isFavorite: keepEntry.isFavorite || duplicateEntry.isFavorite,
      sortOrder: keepEntry.sortOrder,
      notes: _mergeNotes(keepEntry.notes, duplicateEntry.notes),
      addedAt: _earlier(keepEntry.addedAt, duplicateEntry.addedAt),
      lastReadAt: _later(keepEntry.lastReadAt, duplicateEntry.lastReadAt),
    );

    await (_db.update(
      _db.libraryEntries,
    )..where((t) => t.mangaId.equals(keepMangaId))).write(merged.toCompanion());
    // The duplicate's row is removed by the manga cascade.
  }

  /// Keeps the kept card's notes first and appends the duplicate's after a
  /// blank line when they differ, so no annotation is lost.
  static String? _mergeNotes(String? keep, String? duplicate) {
    final keepText = keep?.trim() ?? '';
    final duplicateText = duplicate?.trim() ?? '';
    if (duplicateText.isEmpty || duplicateText == keepText) {
      return keep;
    }
    if (keepText.isEmpty) {
      return duplicate;
    }
    return '$keep\n\n$duplicate';
  }

  static DateTime _earlier(DateTime a, DateTime b) => a.isBefore(b) ? a : b;

  static DateTime? _later(DateTime? a, DateTime? b) {
    if (a == null) {
      return b;
    }
    if (b == null) {
      return a;
    }
    return a.isAfter(b) ? a : b;
  }

  /// Union preserving the first spelling and ignoring case/extra whitespace.
  static List<String> _unionText(List<String> first, List<String> second) {
    final seen = <String>{};
    final result = <String>[];
    for (final value in <String>[...first, ...second]) {
      final key = value.trim().toLowerCase();
      if (key.isEmpty || !seen.add(key)) {
        continue;
      }
      result.add(value);
    }
    return result;
  }
}
