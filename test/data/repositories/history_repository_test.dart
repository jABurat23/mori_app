import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_chapter_repository.dart';
import 'package:mori/data/repositories/drift_history_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/commands/source_link_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/enums/source_kind.dart';
import 'package:mori/domain/read_models/continue_entry.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';

import '../../support/repository_support.dart';

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late DriftLibraryRepository library;
  late DriftChapterRepository chapters;
  late DriftHistoryRepository history;

  setUp(() async {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 10, 9));
    final sources = DriftSourceRepository(db, clock: clock);
    await sources.upsert(testSource());
    await sources.upsert(
      testSource(
        id: 'mangadex',
        displayName: 'MangaDex',
        kind: SourceKind.builtin,
      ),
    );

    library = DriftLibraryRepository(
      db,
      ids: SequentialIdGenerator(prefix: 'lib'),
      clock: clock,
    );
    chapters = DriftChapterRepository(
      db,
      ids: SequentialIdGenerator(prefix: 'ch'),
      clock: clock,
    );
    history = DriftHistoryRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  /// Adds a title with numbered chapters and returns its id.
  Future<String> addTitle(
    String title,
    List<ChapterDraft> drafts, {
    String sourceId = 'local',
  }) async {
    final item = await library.add(
      LibraryAddition(
        title: title,
        sourceId: sourceId,
        sourceMangaKey: title.toLowerCase().replaceAll(' ', '-'),
        chapters: drafts,
      ),
    );
    return item.manga.id;
  }

  Future<String> linkId(String mangaId, String sourceId) async {
    final links = await (db.select(
      db.mangaSources,
    )..where((t) => t.mangaId.equals(mangaId))).get();
    return links.firstWhere((link) => link.sourceId == sourceId).id;
  }

  Future<String> chapterId(String mangaSourceId, String key) async {
    final row =
        await (db.select(db.chapters)..where(
              (t) =>
                  t.mangaSourceId.equals(mangaSourceId) &
                  t.sourceChapterKey.equals(key),
            ))
            .getSingle();
    return row.id;
  }

  List<ChapterDraft> numbered(int count) => <ChapterDraft>[
    for (var index = 1; index <= count; index++)
      ChapterDraft(
        sourceChapterKey: 'c$index',
        numberDisplay: '$index',
        number: index.toDouble(),
      ),
  ];

  test('watchRecent lists every touched chapter newest first', () async {
    final manga = await addTitle('Solo Leveling', numbered(2));
    final link = await linkId(manga, 'local');
    final first = await chapterId(link, 'c1');
    final second = await chapterId(link, 'c2');

    await chapters.saveProgress(
      first,
      isRead: false,
      progress: ReadingProgress(pageIndex: 1, fraction: 0.1),
    );
    clock.advance(const Duration(minutes: 3));
    await chapters.saveProgress(
      second,
      isRead: true,
      progress: ReadingProgress(pageIndex: 9, fraction: 1),
    );

    final recent = await history.watchRecent().first;

    expect(recent.map((entry) => entry.chapterId), <String>[second, first]);
    expect(recent.first.isRead, isTrue);
    expect(recent.first.mangaTitle, 'Solo Leveling');
    expect(recent.first.chapterNumberDisplay, '2');
    expect(recent.last.lastPageIndex, 1);
    expect(recent.last.progressFraction, 0.1);
    expect(recent.last.readAt, DateTime.utc(2026, 12, 10, 9));
  });

  test('watchRecent honours the limit', () async {
    final manga = await addTitle('Solo Leveling', numbered(3));
    final link = await linkId(manga, 'local');
    for (final index in <int>[1, 2, 3]) {
      await chapters.saveProgress(
        await chapterId(link, 'c$index'),
        isRead: false,
        progress: const ReadingProgress.none(),
      );
      clock.advance(const Duration(minutes: 1));
    }

    expect(await history.watchRecent(limit: 2).first, hasLength(2));
  });

  test('resumes an unread chapter with its stored position', () async {
    final manga = await addTitle('Solo Leveling', numbered(3));
    final link = await linkId(manga, 'local');
    final first = await chapterId(link, 'c1');

    await chapters.saveProgress(
      first,
      isRead: false,
      progress: ReadingProgress(pageIndex: 4, fraction: 0.4),
    );

    final entry = (await history.watchContinueReading().first).single;

    expect(entry.mangaId, manga);
    expect(entry.chapterId, first);
    expect(entry.isNext, isFalse);
    expect(entry.resumePageIndex, 4);
    expect(entry.progressFraction, 0.4);
  });

  test('a read chapter points at the next chapter with no position', () async {
    final manga = await addTitle('Solo Leveling', numbered(3));
    final link = await linkId(manga, 'local');
    final first = await chapterId(link, 'c1');
    final second = await chapterId(link, 'c2');

    await chapters.saveProgress(
      first,
      isRead: true,
      progress: ReadingProgress(pageIndex: 9, fraction: 1),
    );

    final entry = (await history.watchContinueReading().first).single;

    expect(entry.chapterId, second);
    expect(entry.chapterNumberDisplay, '2');
    expect(entry.isNext, isTrue);
    expect(entry.resumePageIndex, isNull);
    expect(entry.progressFraction, isNull);
  });

  test('a read last chapter stays on that chapter', () async {
    final manga = await addTitle('Solo Leveling', numbered(2));
    final link = await linkId(manga, 'local');
    final second = await chapterId(link, 'c2');

    await chapters.saveProgress(
      second,
      isRead: true,
      progress: ReadingProgress(pageIndex: 9, fraction: 1),
    );

    final entry = (await history.watchContinueReading().first).single;

    expect(entry.chapterId, second);
    expect(entry.isNext, isFalse);
    expect(entry.resumePageIndex, 9);
  });

  test('excludes titles that are not in the library', () async {
    final manga = await addTitle('Solo Leveling', numbered(1));
    final link = await linkId(manga, 'local');
    await chapters.saveProgress(
      await chapterId(link, 'c1'),
      isRead: false,
      progress: const ReadingProgress.none(),
    );

    await (db.delete(
      db.libraryEntries,
    )..where((t) => t.mangaId.equals(manga))).go();

    expect(await history.watchContinueReading().first, isEmpty);
    expect(await history.watchRecent().first, hasLength(1));
  });

  test(
    'two links of one title resume the most recently touched link',
    () async {
      final manga = await addTitle('Solo Leveling', numbered(2));
      final local = await linkId(manga, 'local');

      await library.linkSource(
        SourceLinkAddition(
          mangaId: manga,
          sourceId: 'mangadex',
          sourceMangaKey: 'solo-md',
          chapters: const <ChapterDraft>[
            ChapterDraft(
              sourceChapterKey: 'md-1',
              numberDisplay: '1',
              number: 1,
            ),
            ChapterDraft(
              sourceChapterKey: 'md-2',
              numberDisplay: '2',
              number: 2,
            ),
          ],
        ),
      );
      final mangadex = await linkId(manga, 'mangadex');

      // Local was opened first, MangaDex later: the later link wins.
      await chapters.saveProgress(
        await chapterId(local, 'c1'),
        isRead: false,
        progress: ReadingProgress(pageIndex: 2, fraction: 0.2),
      );
      clock.advance(const Duration(hours: 1));
      await chapters.saveProgress(
        await chapterId(mangadex, 'md-1'),
        isRead: false,
        progress: ReadingProgress(pageIndex: 5, fraction: 0.5),
      );

      final entry = (await history.watchContinueReading().first).single;

      expect(entry.mangaSourceId, mangadex);
      expect(entry.chapterId, await chapterId(mangadex, 'md-1'));
      expect(entry.resumePageIndex, 5);
    },
  );

  test('a read chapter never jumps to a chapter with no number', () async {
    final manga = await addTitle('Solo Leveling', const <ChapterDraft>[
      ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1', number: 1),
      ChapterDraft(sourceChapterKey: 'extra', numberDisplay: 'Extra'),
    ]);
    final link = await linkId(manga, 'local');
    final first = await chapterId(link, 'c1');

    await chapters.saveProgress(
      first,
      isRead: true,
      progress: ReadingProgress(pageIndex: 9, fraction: 1),
    );

    final entry = (await history.watchContinueReading().first).single;

    expect(entry.chapterId, first);
    expect(entry.isNext, isFalse);
  });

  test(
    'a chapter with no number is never used as the starting point for next',
    () async {
      final manga = await addTitle('Solo Leveling', const <ChapterDraft>[
        ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1', number: 1),
        ChapterDraft(sourceChapterKey: 'extra', numberDisplay: 'Extra'),
      ]);
      final link = await linkId(manga, 'local');
      final extra = await chapterId(link, 'extra');

      await chapters.saveProgress(
        extra,
        isRead: true,
        progress: ReadingProgress(pageIndex: 9, fraction: 1),
      );

      final entry = (await history.watchContinueReading().first).single;

      expect(entry.chapterId, extra);
      expect(entry.isNext, isFalse);
    },
  );

  test('orders the shelf by the latest touch and honours the limit', () async {
    final first = await addTitle('Alpha', numbered(1));
    final firstLink = await linkId(first, 'local');
    clock.advance(const Duration(minutes: 1));

    final second = await addTitle('Beta', numbered(1));
    final secondLink = await linkId(second, 'local');
    clock.advance(const Duration(minutes: 1));

    final third = await addTitle('Gamma', numbered(1));
    final thirdLink = await linkId(third, 'local');
    clock.advance(const Duration(minutes: 1));

    for (final pair in <List<String>>[
      <String>[firstLink, 'c1'],
      <String>[secondLink, 'c1'],
      <String>[thirdLink, 'c1'],
    ]) {
      await chapters.saveProgress(
        await chapterId(pair[0], pair[1]),
        isRead: false,
        progress: const ReadingProgress.none(),
      );
      clock.advance(const Duration(minutes: 1));
    }

    final shelf = await history.watchContinueReading().first;
    expect(shelf.map((entry) => entry.mangaTitle), <String>[
      'Gamma',
      'Beta',
      'Alpha',
    ]);

    final limited = await history.watchContinueReading(limit: 2).first;
    expect(limited.map((entry) => entry.mangaTitle), <String>['Gamma', 'Beta']);
  });

  test('one entry per title even with several touched chapters', () async {
    final manga = await addTitle('Solo Leveling', numbered(3));
    final link = await linkId(manga, 'local');
    for (final index in <int>[1, 2, 3]) {
      await chapters.saveProgress(
        await chapterId(link, 'c$index'),
        isRead: false,
        progress: ReadingProgress(pageIndex: index, fraction: 0.1),
      );
      clock.advance(const Duration(minutes: 1));
    }

    final List<ContinueEntry> shelf = await history
        .watchContinueReading()
        .first;

    expect(shelf, hasLength(1));
    expect(shelf.single.chapterNumberDisplay, '3');
  });
}
