import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/utilities/clock.dart';
import '../../core/utilities/id_generator.dart';
import '../../domain/entities/chapter.dart';
import '../../domain/entities/chapter_progress.dart';
import '../../domain/entities/reader_page.dart';
import '../../domain/exceptions/entity_not_found_exception.dart';
import '../../domain/repositories/chapter_repository.dart';
import '../../domain/value_objects/reading_progress.dart';
import '../mappers/chapter_mapper.dart';
import '../mappers/chapter_progress_mapper.dart';
import '../mappers/reader_page_mapper.dart';

/// Drift-backed [ChapterRepository].
final class DriftChapterRepository implements ChapterRepository {
  DriftChapterRepository(this._db, {required this.ids, required this.clock});

  final AppDatabase _db;
  final IdGenerator ids;
  final Clock clock;

  @override
  Stream<List<Chapter>> watchChapters(String mangaSourceId) {
    final query = _db.select(_db.chapters)
      ..where((t) => t.mangaSourceId.equals(mangaSourceId))
      ..orderBy(_chapterOrder);
    return query.watch().map(
      (rows) => <Chapter>[for (final row in rows) row.toEntity()],
    );
  }

  @override
  Future<List<Chapter>> chaptersFor(String mangaSourceId) async {
    final query = _db.select(_db.chapters)
      ..where((t) => t.mangaSourceId.equals(mangaSourceId))
      ..orderBy(_chapterOrder);
    final rows = await query.get();
    return <Chapter>[for (final row in rows) row.toEntity()];
  }

  List<OrderingTerm Function($ChaptersTable)> get _chapterOrder => [
    (t) => OrderingTerm(expression: t.number, nulls: NullsOrder.last),
    (t) => OrderingTerm(expression: t.numberDisplay),
  ];

  @override
  Future<void> upsertChapters(
    String mangaSourceId,
    List<ChapterDraft> chapters,
  ) async {
    final seenKeys = <String>{};
    for (final chapter in chapters) {
      if (!seenKeys.add(chapter.sourceChapterKey)) {
        throw ArgumentError.value(
          chapter.sourceChapterKey,
          'chapters',
          'Duplicate source chapter key',
        );
      }
    }

    await _db.transaction(() async {
      final parent = await (_db.select(
        _db.mangaSources,
      )..where((t) => t.id.equals(mangaSourceId))).getSingleOrNull();
      if (parent == null) {
        throw EntityNotFoundException('manga source', mangaSourceId);
      }

      final now = clock.now();
      final existingRows = await (_db.select(
        _db.chapters,
      )..where((t) => t.mangaSourceId.equals(mangaSourceId))).get();
      final existingByKey = <String, ChapterData>{
        for (final row in existingRows) row.sourceChapterKey: row,
      };

      for (final draft in chapters) {
        final existing = existingByKey[draft.sourceChapterKey];
        if (existing == null) {
          final chapter = Chapter(
            id: ids.generate(),
            mangaSourceId: mangaSourceId,
            sourceChapterKey: draft.sourceChapterKey,
            number: draft.number,
            numberDisplay: draft.numberDisplay,
            title: draft.title,
            volume: draft.volume,
            lang: draft.lang,
            pageCount: draft.pageCount,
            publishedAt: draft.publishedAt,
            fetchedAt: now,
          );
          await _db.into(_db.chapters).insert(chapter.toCompanion());
          continue;
        }

        await (_db.update(
          _db.chapters,
        )..where((t) => t.id.equals(existing.id))).write(
          ChaptersCompanion(
            number: Value(draft.number),
            numberDisplay: Value(draft.numberDisplay),
            title: Value(draft.title),
            volume: Value(draft.volume),
            lang: Value(draft.lang),
            pageCount: Value(draft.pageCount),
            publishedAt: Value(
              draft.publishedAt?.toUtc().millisecondsSinceEpoch,
            ),
            fetchedAt: Value(now.millisecondsSinceEpoch),
          ),
        );
      }
    });
  }

  @override
  Future<ChapterProgress?> progressFor(String chapterId) async {
    final query = _db.select(_db.chapterState)
      ..where((t) => t.chapterId.equals(chapterId));
    final row = await query.getSingleOrNull();
    return row?.toEntity();
  }

  @override
  Stream<ChapterProgress?> watchProgress(String chapterId) {
    final query = _db.select(_db.chapterState)
      ..where((t) => t.chapterId.equals(chapterId));
    return query.watchSingleOrNull().map((row) => row?.toEntity());
  }

  @override
  Future<void> saveProgress(
    String chapterId, {
    required bool isRead,
    required ReadingProgress progress,
  }) async {
    await _db.transaction(() async {
      final chapter = await (_db.select(
        _db.chapters,
      )..where((t) => t.id.equals(chapterId))).getSingleOrNull();
      if (chapter == null) {
        throw EntityNotFoundException('chapter', chapterId);
      }

      final value = ChapterProgress(
        chapterId: chapterId,
        isRead: isRead,
        progress: progress,
        updatedAt: clock.now(),
      );
      await _db
          .into(_db.chapterState)
          .insertOnConflictUpdate(value.toCompanion());
    });
  }

  @override
  Future<List<ReaderPage>> pagesFor(String chapterId) async {
    final query = _db.select(_db.pages)
      ..where((t) => t.chapterId.equals(chapterId))
      ..orderBy([(t) => OrderingTerm.asc(t.pageIndex)]);
    final rows = await query.get();
    return <ReaderPage>[for (final row in rows) row.toEntity()];
  }

  @override
  Future<void> replacePages(String chapterId, List<ReaderPage> pages) async {
    final seenIndexes = <int>{};
    for (final page in pages) {
      if (page.chapterId != chapterId) {
        throw ArgumentError.value(
          page.chapterId,
          'pages',
          'Page belongs to a different chapter',
        );
      }
      if (!seenIndexes.add(page.pageIndex)) {
        throw ArgumentError.value(
          page.pageIndex,
          'pages',
          'Duplicate page index',
        );
      }
    }

    await _db.transaction(() async {
      final chapter = await (_db.select(
        _db.chapters,
      )..where((t) => t.id.equals(chapterId))).getSingleOrNull();
      if (chapter == null) {
        throw EntityNotFoundException('chapter', chapterId);
      }

      await (_db.delete(
        _db.pages,
      )..where((t) => t.chapterId.equals(chapterId))).go();

      for (final page in pages) {
        await _db.into(_db.pages).insert(page.toCompanion());
      }
    });
  }
}
