import 'package:drift/drift.dart';

import '../core/database/app_database.dart';
import '../core/utilities/clock.dart';
import '../core/utilities/id_generator.dart';
import '../domain/entities/chapter.dart';
import '../domain/read_models/sync_result.dart';
import 'mappers/chapter_mapper.dart';

/// One implementation of the chapter upsert used by every write path.
///
/// `LibraryRepository.add`, `LibraryRepository.linkSource` and
/// `ChapterRepository.upsertChapters` all funnel through this class so the
/// no-delete, id-preserving and stats rules cannot drift apart. Call it inside a
/// transaction; the class itself does not open one, which lets callers include
/// the manga, source record and library entry in the same atomic unit.
final class ChapterWriter {
  ChapterWriter(this._db, {required this.ids, required this.clock});

  final AppDatabase _db;
  final IdGenerator ids;
  final Clock clock;

  /// Upserts [chapters] and refreshes the source record's sync statistics.
  Future<SyncResult> write(
    String mangaSourceId,
    List<ChapterDraft> chapters,
  ) async {
    _rejectDuplicateKeys(chapters);

    final now = clock.now();
    final existingRows = await (_db.select(
      _db.chapters,
    )..where((t) => t.mangaSourceId.equals(mangaSourceId))).get();
    final existingByKey = <String, ChapterData>{
      for (final row in existingRows) row.sourceChapterKey: row,
    };

    var inserted = 0;
    var updated = 0;
    var unchanged = 0;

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
        inserted += 1;
        continue;
      }

      final changed = _metadataChanged(existing, draft);
      if (!changed) {
        // Nothing to write: re-stamping fetched_at on an unchanged row would
        // invalidate the cached page list for no reason.
        unchanged += 1;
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
          publishedAt: Value(draft.publishedAt?.toUtc().millisecondsSinceEpoch),
          fetchedAt: Value(now.millisecondsSinceEpoch),
        ),
      );
      updated += 1;
    }

    await _writeStats(mangaSourceId, now);

    return SyncResult(
      inserted: inserted,
      updated: updated,
      unchanged: unchanged,
    );
  }

  Future<void> _writeStats(String mangaSourceId, DateTime now) async {
    final rows = await (_db.select(
      _db.chapters,
    )..where((t) => t.mangaSourceId.equals(mangaSourceId))).get();

    double? latest;
    for (final row in rows) {
      final number = row.number;
      if (number != null && (latest == null || number > latest)) {
        latest = number;
      }
    }

    await (_db.update(
      _db.mangaSources,
    )..where((t) => t.id.equals(mangaSourceId))).write(
      MangaSourcesCompanion(
        chapterCount: Value(rows.length),
        latestChapterNumber: Value(latest),
        lastSyncedAt: Value(now.toUtc().millisecondsSinceEpoch),
        // A successful fetch proves the link works again, even if it had been
        // marked stale by an earlier failure.
        status: const Value('ok'),
      ),
    );
  }

  static void _rejectDuplicateKeys(List<ChapterDraft> chapters) {
    final seen = <String>{};
    for (final chapter in chapters) {
      if (!seen.add(chapter.sourceChapterKey)) {
        throw ArgumentError.value(
          chapter.sourceChapterKey,
          'chapters',
          'Duplicate source chapter key',
        );
      }
    }
  }

  static bool _metadataChanged(ChapterData row, ChapterDraft draft) {
    final publishedAt = draft.publishedAt?.toUtc().millisecondsSinceEpoch;
    return row.number != draft.number ||
        row.numberDisplay != draft.numberDisplay ||
        row.title != draft.title ||
        row.volume != draft.volume ||
        row.lang != draft.lang ||
        row.pageCount != draft.pageCount ||
        row.publishedAt != publishedAt;
  }
}
