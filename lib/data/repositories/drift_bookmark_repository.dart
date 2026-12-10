import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/utilities/clock.dart';
import '../../core/utilities/id_generator.dart';
import '../../domain/entities/bookmark.dart';
import '../../domain/exceptions/entity_not_found_exception.dart';
import '../../domain/read_models/bookmark_with_context.dart';
import '../../domain/repositories/bookmark_repository.dart';
import '../mappers/bookmark_mapper.dart';

/// Drift-backed [BookmarkRepository].
///
/// The schema has no unique index on `(chapter_id, page_index)`, so [add]
/// looks the pair up inside its transaction and updates instead of inserting a
/// duplicate. Everything else is a straight read.
final class DriftBookmarkRepository implements BookmarkRepository {
  DriftBookmarkRepository(this._db, {required this.ids, required this.clock});

  final AppDatabase _db;
  final IdGenerator ids;
  final Clock clock;

  @override
  Future<Bookmark> add({
    required String chapterId,
    required int pageIndex,
    String? note,
    String? thumbnailPath,
  }) {
    if (pageIndex < 0) {
      throw ArgumentError.value(pageIndex, 'pageIndex', 'must be >= 0');
    }

    return _db.transaction(() async {
      final chapter = await (_db.select(
        _db.chapters,
      )..where((t) => t.id.equals(chapterId))).getSingleOrNull();
      if (chapter == null) {
        throw EntityNotFoundException('chapter', chapterId);
      }

      final existing =
          await (_db.select(_db.bookmarks)..where(
                (t) =>
                    t.chapterId.equals(chapterId) &
                    t.pageIndex.equals(pageIndex),
              ))
              .getSingleOrNull();

      if (existing != null) {
        // A supplied value replaces the stored one; an omitted one is left
        // alone, so re-saving a page never silently clears its note.
        if (note == null && thumbnailPath == null) {
          return existing.toEntity();
        }
        await (_db.update(
          _db.bookmarks,
        )..where((t) => t.id.equals(existing.id))).write(
          BookmarksCompanion(
            note: note == null ? const Value.absent() : Value(note),
            thumbnailPath: thumbnailPath == null
                ? const Value.absent()
                : Value(thumbnailPath),
          ),
        );
        final updated = await (_db.select(
          _db.bookmarks,
        )..where((t) => t.id.equals(existing.id))).getSingle();
        return updated.toEntity();
      }

      final bookmark = Bookmark(
        id: ids.generate(),
        chapterId: chapterId,
        pageIndex: pageIndex,
        note: note,
        thumbnailPath: thumbnailPath,
        createdAt: clock.now(),
      );
      await _db.into(_db.bookmarks).insert(bookmark.toCompanion());
      return bookmark;
    });
  }

  @override
  Future<void> updateNote(String id, String? note) async {
    final updated =
        await (_db.update(_db.bookmarks)..where((t) => t.id.equals(id))).write(
          BookmarksCompanion(note: Value(note)),
        );
    if (updated == 0) {
      throw EntityNotFoundException('bookmark', id);
    }
  }

  @override
  Future<void> remove(String id) async {
    await (_db.delete(_db.bookmarks)..where((t) => t.id.equals(id))).go();
  }

  @override
  Stream<List<Bookmark>> watchForChapter(String chapterId) {
    final query = _db.select(_db.bookmarks)
      ..where((t) => t.chapterId.equals(chapterId))
      ..orderBy([
        (t) => OrderingTerm.asc(t.pageIndex),
        (t) => OrderingTerm.asc(t.id),
      ]);
    return query.watch().map(
      (rows) => <Bookmark>[for (final row in rows) row.toEntity()],
    );
  }

  @override
  Stream<List<BookmarkWithContext>> watchForManga(String mangaId) {
    final query =
        _db.select(_db.bookmarks).join([
            innerJoin(
              _db.chapters,
              _db.chapters.id.equalsExp(_db.bookmarks.chapterId),
            ),
            innerJoin(
              _db.mangaSources,
              _db.mangaSources.id.equalsExp(_db.chapters.mangaSourceId),
            ),
          ])
          ..where(_db.mangaSources.mangaId.equals(mangaId))
          ..orderBy([
            OrderingTerm.desc(_db.bookmarks.createdAt),
            OrderingTerm.desc(_db.bookmarks.id),
          ]);

    return query.watch().map(
      (rows) => <BookmarkWithContext>[
        for (final row in rows)
          BookmarkWithContext(
            bookmark: row.readTable(_db.bookmarks).toEntity(),
            mangaId: row.readTable(_db.mangaSources).mangaId,
            mangaSourceId: row.readTable(_db.chapters).mangaSourceId,
            chapterNumberDisplay: row.readTable(_db.chapters).numberDisplay,
            chapterTitle: row.readTable(_db.chapters).title,
          ),
      ],
    );
  }
}
