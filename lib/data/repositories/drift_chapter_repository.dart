import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/utilities/clock.dart';
import '../../core/utilities/id_generator.dart';
import '../../domain/entities/chapter.dart';
import '../../domain/entities/chapter_progress.dart';
import '../../domain/entities/reader_page.dart';
import '../../domain/enums/source_kind.dart';
import '../../domain/exceptions/entity_not_found_exception.dart';
import '../../domain/read_models/sync_result.dart';
import '../../domain/repositories/chapter_repository.dart';
import '../../domain/value_objects/page_cache_status.dart' as page_cache;
import '../../domain/value_objects/page_cache_ttl.dart';
import '../../domain/value_objects/reading_progress.dart';
import '../chapter_writer.dart';
import '../mappers/chapter_mapper.dart';
import '../mappers/chapter_progress_mapper.dart';
import '../mappers/date_time_mapper.dart';
import '../mappers/reader_page_mapper.dart';

/// Drift-backed [ChapterRepository].
final class DriftChapterRepository implements ChapterRepository {
  DriftChapterRepository(this._db, {required this.ids, required this.clock})
    : _writer = ChapterWriter(_db, ids: ids, clock: clock);

  final AppDatabase _db;
  final IdGenerator ids;
  final Clock clock;
  final ChapterWriter _writer;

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
  Future<SyncResult> upsertChapters(
    String mangaSourceId,
    List<ChapterDraft> chapters,
  ) {
    return _db.transaction(() async {
      final parent = await (_db.select(
        _db.mangaSources,
      )..where((t) => t.id.equals(mangaSourceId))).getSingleOrNull();
      if (parent == null) {
        throw EntityNotFoundException('manga source', mangaSourceId);
      }

      return _writer.write(mangaSourceId, chapters);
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
  }) {
    return _db.transaction(() async {
      final chapter = await _chapterOrThrow(chapterId);
      final existing = await (_db.select(
        _db.chapterState,
      )..where((t) => t.chapterId.equals(chapterId))).getSingleOrNull();

      final now = clock.now();
      final value = ChapterProgress(
        chapterId: chapterId,
        // Sticky: a debounced write racing a "mark read" cannot unread a
        // chapter. Clearing read state is an explicit setRead(false).
        isRead: isRead || (existing?.isRead ?? false),
        progress: progress,
        updatedAt: now,
      );
      await _db
          .into(_db.chapterState)
          .insertOnConflictUpdate(value.toCompanion());

      await _touchLibrary(mangaSourceId: chapter.mangaSourceId, at: now);
    });
  }

  @override
  Future<void> setRead(String chapterId, {required bool isRead}) {
    return _db.transaction(() async {
      final chapter = await _chapterOrThrow(chapterId);

      if (!isRead) {
        await (_db.delete(
          _db.chapterState,
        )..where((t) => t.chapterId.equals(chapterId))).go();
        return;
      }

      final existing = await (_db.select(
        _db.chapterState,
      )..where((t) => t.chapterId.equals(chapterId))).getSingleOrNull();

      final now = clock.now();
      final value = ChapterProgress(
        chapterId: chapterId,
        isRead: true,
        progress: existing == null
            ? const ReadingProgress.none()
            : ReadingProgress(
                pageIndex: existing.lastPageIndex,
                fraction: existing.progressFraction,
              ),
        updatedAt: now,
      );
      await _db
          .into(_db.chapterState)
          .insertOnConflictUpdate(value.toCompanion());

      await _touchLibrary(mangaSourceId: chapter.mangaSourceId, at: now);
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
  Future<page_cache.PageCacheStatus> pageCacheStatus(String chapterId) async {
    final chapter = await _chapterOrThrow(chapterId);
    final pages = await pagesFor(chapterId);

    final link = await (_db.select(
      _db.mangaSources,
    )..where((t) => t.id.equals(chapter.mangaSourceId))).getSingleOrNull();
    final source = link == null
        ? null
        : await (_db.select(
            _db.sources,
          )..where((t) => t.id.equals(link.sourceId))).getSingleOrNull();

    return page_cache.pageCacheStatus(
      pages: pages,
      chapterFetchedAt: dateTimeFromEpochMillis(chapter.fetchedAt),
      chapterPageCount: chapter.pageCount,
      // A missing link or source means the schema's FK is already broken; the
      // conservative default keeps the reader working instead of throwing.
      sourceKind: source == null
          ? SourceKind.builtin
          : SourceKind.parse(source.kind),
      ttl: pageUrlTtlFromConfig(_configOf(source)),
      now: clock.now(),
    );
  }

  @override
  Future<void> replacePages(String chapterId, List<ReaderPage> pages) {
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

    return _db.transaction(() async {
      await _chapterOrThrow(chapterId);

      final existingRows = await (_db.select(
        _db.pages,
      )..where((t) => t.chapterId.equals(chapterId))).get();
      final existingByIndex = <int, PageData>{
        for (final row in existingRows) row.pageIndex: row,
      };

      if (seenIndexes.isEmpty) {
        await (_db.delete(
          _db.pages,
        )..where((t) => t.chapterId.equals(chapterId))).go();
        return;
      }

      await (_db.delete(_db.pages)..where(
            (t) =>
                t.chapterId.equals(chapterId) &
                t.pageIndex.isNotIn(seenIndexes),
          ))
          .go();

      for (final page in pages) {
        final existing = existingByIndex[page.pageIndex];
        final sameUrl = existing != null && existing.url == page.url;

        final resolved = ReaderPage(
          chapterId: chapterId,
          pageIndex: page.pageIndex,
          url: page.url,
          headers: page.headers,
          // Dimensions describe the image at the old URL. Keep them only when
          // the URL is unchanged; a new image needs a fresh measurement.
          width: page.width ?? (sameUrl ? existing.width : null),
          height: page.height ?? (sameUrl ? existing.height : null),
          byteSize: page.byteSize ?? (sameUrl ? existing.byteSize : null),
          fetchedAt: page.fetchedAt ?? clock.now(),
        );
        await _db
            .into(_db.pages)
            .insertOnConflictUpdate(resolved.toCompanion());
      }
    });
  }

  @override
  Future<void> setPageDimensions(
    String chapterId,
    int pageIndex, {
    required int width,
    required int height,
    int? byteSize,
  }) async {
    if (width <= 0) {
      throw ArgumentError.value(width, 'width', 'must be > 0');
    }
    if (height <= 0) {
      throw ArgumentError.value(height, 'height', 'must be > 0');
    }
    if (byteSize != null && byteSize <= 0) {
      throw ArgumentError.value(byteSize, 'byteSize', 'must be > 0');
    }
    if (pageIndex < 0) {
      throw ArgumentError.value(pageIndex, 'pageIndex', 'must be >= 0');
    }

    final updated =
        await (_db.update(_db.pages)..where(
              (t) =>
                  t.chapterId.equals(chapterId) & t.pageIndex.equals(pageIndex),
            ))
            .write(
              PagesCompanion(
                width: Value(width),
                height: Value(height),
                byteSize: byteSize == null
                    ? const Value.absent()
                    : Value(byteSize),
              ),
            );
    if (updated == 0) {
      throw EntityNotFoundException('page', '$chapterId:$pageIndex');
    }
  }

  /// Adapter config as a map. Invalid JSON — which the schema's `CHECK
  /// (json_valid(config))` should make impossible — falls back to an empty map
  /// so the default page TTL applies instead of throwing in the reader path.
  static Map<String, Object?> _configOf(SourceData? source) {
    if (source == null) {
      return const <String, Object?>{};
    }
    try {
      final decoded = jsonDecode(source.config);
      if (decoded is Map<String, dynamic>) {
        return <String, Object?>{
          for (final entry in decoded.entries) entry.key: entry.value,
        };
      }
    } on FormatException {
      // Fall through to the default config.
    }
    return const <String, Object?>{};
  }

  Future<ChapterData> _chapterOrThrow(String chapterId) async {
    final chapter = await (_db.select(
      _db.chapters,
    )..where((t) => t.id.equals(chapterId))).getSingleOrNull();
    if (chapter == null) {
      throw EntityNotFoundException('chapter', chapterId);
    }
    return chapter;
  }

  /// Stamps the owning library card's `last_read_at` in the same transaction as
  /// the progress row. A missing entry is fine: the title can be linked without
  /// being on a shelf.
  Future<void> _touchLibrary({
    required String mangaSourceId,
    required DateTime at,
  }) async {
    final source = await (_db.select(
      _db.mangaSources,
    )..where((t) => t.id.equals(mangaSourceId))).getSingleOrNull();
    if (source == null) {
      return;
    }

    await (_db.update(
      _db.libraryEntries,
    )..where((t) => t.mangaId.equals(source.mangaId))).write(
      LibraryEntriesCompanion(
        lastReadAt: Value(at.toUtc().millisecondsSinceEpoch),
      ),
    );
  }
}
