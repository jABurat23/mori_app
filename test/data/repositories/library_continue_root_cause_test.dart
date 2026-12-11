// ignore_for_file: avoid_print
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/data/repositories/drift_chapter_repository.dart';
import 'package:mori/data/repositories/drift_history_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/enums/manga_status.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';

import '../../support/repository_support.dart';

void main() {
  test('watchContinueReading emits for a saveProgress-seeded title (root-cause evidence)', () async {
    final db = createTestDatabase();
    final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
    final ids = SequentialIdGenerator(prefix: 't');
    final sourceRepo = DriftSourceRepository(db, clock: clock);
    await sourceRepo.upsert(testSource());
    final library = DriftLibraryRepository(db, ids: ids, clock: clock);
    final chapterRepo = DriftChapterRepository(
      db,
      ids: SequentialIdGenerator(prefix: 'ch'),
      clock: clock,
    );
    final item = await library.add(
      LibraryAddition(
        title: 'Quiet Engine',
        sourceId: 'local',
        sourceMangaKey: 'quiet-engine',
        author: 'Test Author',
        genres: const <String>['Test'],
        mangaStatus: MangaStatus.completed,
        year: 2020,
        coverPath: '/covers/missing.webp',
        coverColor: 0xFF3E4650,
        sourceUrl: 'https://example.test/x',
        libraryStatus: LibraryStatus.reading,
        chapters: <ChapterDraft>[
          for (var i = 1; i <= 5; i++)
            ChapterDraft(
              sourceChapterKey: 'c$i',
              numberDisplay: '$i',
              number: i.toDouble(),
            ),
        ],
      ),
    );
    final links = await library.watchLinks(item.manga.id).first;
    final primary = links.reduce(
      (a, b) => (a.chapterCount ?? 0) >= (b.chapterCount ?? 0) ? a : b,
    );
    final chapterList = await chapterRepo.chaptersFor(primary.id);
    for (var i = 0; i < 2; i++) {
      await chapterRepo.saveProgress(
        chapterList[i].id,
        isRead: true,
        progress: const ReadingProgress.none(),
      );
    }
    final items = await library.watchLibrary().first;
    print(
      'LIBRARY_ITEMS=${items.map((i) => '${i.manga.title}/${i.entry.status}').toList()}',
    );
    print('LINKS=${links.map((l) => '${l.id}/${l.chapterCount}').toList()}');
    print('CHAPTERS=${chapterList.map((c) => c.numberDisplay).toList()}');
    final history = DriftHistoryRepository(db);
    final entries = await history.watchContinueReading().first.timeout(
      const Duration(seconds: 5),
    );
    print(
      'CONTINUE=${entries.map((e) => '${e.mangaTitle}|${e.chapterNumberDisplay}|next=${e.isNext}|page=${e.resumePageIndex}').toList()}',
    );
    expect(
      entries,
      isNotEmpty,
      reason: 'seeded title should appear in Continue Reading',
    );
    await db.close();
  });
}
