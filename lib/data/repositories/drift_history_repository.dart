import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/read_models/continue_entry.dart';
import '../../domain/read_models/history_entry.dart';
import '../../domain/repositories/history_repository.dart';
import '../mappers/date_time_mapper.dart';

/// Drift-backed [HistoryRepository] over the `reading_history` view.
///
/// The view already joins `chapter_state` → `chapters` → `manga_sources`; these
/// queries add `manga` for the title and cover, and `library_entries` for the
/// Continue Reading shelf. Nothing here writes, and there is deliberately no
/// clear-history method: the view is derived from `chapter_state`, so deleting
/// history would delete read marks.
final class DriftHistoryRepository implements HistoryRepository {
  DriftHistoryRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<HistoryEntry>> watchRecent({int limit = 50}) {
    final query =
        _db.select(_db.readingHistory).join([
            innerJoin(
              _db.chapters,
              _db.chapters.id.equalsExp(_db.readingHistory.chapterId),
            ),
            innerJoin(
              _db.manga,
              _db.manga.id.equalsExp(_db.readingHistory.mangaId),
            ),
          ])
          ..orderBy([
            OrderingTerm.desc(_db.readingHistory.readAt),
            OrderingTerm.asc(_db.readingHistory.chapterId),
          ])
          ..limit(limit);

    return query.watch().map(
      (rows) => <HistoryEntry>[
        for (final row in rows)
          HistoryEntry(
            chapterId: row.readTable(_db.readingHistory).chapterId,
            mangaSourceId: row.readTable(_db.readingHistory).mangaSourceId,
            mangaId: row.readTable(_db.readingHistory).mangaId,
            mangaTitle: row.readTable(_db.manga).title,
            coverPath: row.readTable(_db.manga).coverPath,
            chapterNumberDisplay: row.readTable(_db.chapters).numberDisplay,
            chapterTitle: row.readTable(_db.chapters).title,
            lastPageIndex: row.readTable(_db.readingHistory).lastPageIndex,
            progressFraction: row
                .readTable(_db.readingHistory)
                .progressFraction,
            isRead: row.readTable(_db.readingHistory).isRead,
            readAt: dateTimeFromEpochMillis(
              row.readTable(_db.readingHistory).readAt,
            ),
          ),
      ],
    );
  }

  @override
  Stream<List<ContinueEntry>> watchContinueReading({int limit = 20}) {
    final query =
        _db.select(_db.readingHistory).join([
          innerJoin(
            _db.chapters,
            _db.chapters.id.equalsExp(_db.readingHistory.chapterId),
          ),
          innerJoin(
            _db.manga,
            _db.manga.id.equalsExp(_db.readingHistory.mangaId),
          ),
          innerJoin(
            _db.libraryEntries,
            _db.libraryEntries.mangaId.equalsExp(_db.readingHistory.mangaId),
          ),
        ])..orderBy([
          OrderingTerm.desc(_db.readingHistory.readAt),
          OrderingTerm.asc(_db.readingHistory.chapterId),
        ]);

    // The rows arrive newest first, so the first row seen for a title is its
    // most recently touched chapter. Grouping happens in Dart because the
    // per-title "next chapter" decision needs a second query anyway.
    return query.watch().asyncMap((rows) async {
      final seen = <String>{};
      final entries = <ContinueEntry>[];
      for (final row in rows) {
        final mangaId = row.readTable(_db.readingHistory).mangaId;
        if (!seen.add(mangaId)) {
          continue;
        }
        if (entries.length >= limit) {
          break;
        }
        entries.add(await _continueFor(row));
      }
      return entries;
    });
  }

  Future<ContinueEntry> _continueFor(TypedResult row) async {
    final history = row.readTable(_db.readingHistory);
    final chapter = row.readTable(_db.chapters);
    final manga = row.readTable(_db.manga);

    var chapterId = chapter.id;
    var numberDisplay = chapter.numberDisplay;
    var isNext = false;
    int? resumePageIndex = history.lastPageIndex;
    double? progressFraction = history.progressFraction;

    if (history.isRead) {
      final next = chapter.number == null
          ? null
          : await (_db.select(_db.chapters)
                  ..where(
                    (t) =>
                        t.mangaSourceId.equals(chapter.mangaSourceId) &
                        t.number.isBiggerThanValue(chapter.number!),
                  )
                  ..orderBy([
                    (t) => OrderingTerm.asc(t.number),
                    (t) => OrderingTerm.asc(t.numberDisplay),
                    (t) => OrderingTerm.asc(t.id),
                  ])
                  ..limit(1))
                .getSingleOrNull();

      if (next != null) {
        // Starting a new chapter: the old page position belongs to the old
        // chapter and must not be carried over.
        chapterId = next.id;
        numberDisplay = next.numberDisplay;
        isNext = true;
        resumePageIndex = null;
        progressFraction = null;
      }
    }

    return ContinueEntry(
      mangaId: manga.id,
      mangaTitle: manga.title,
      coverPath: manga.coverPath,
      chapterId: chapterId,
      mangaSourceId: chapter.mangaSourceId,
      chapterNumberDisplay: numberDisplay,
      resumePageIndex: resumePageIndex,
      progressFraction: progressFraction,
      isNext: isNext,
      readAt: dateTimeFromEpochMillis(history.readAt),
    );
  }
}
