import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_chapter_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/entities/reader_page.dart';
import 'package:mori/domain/exceptions/entity_not_found_exception.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';

import '../../support/repository_support.dart';

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late DriftChapterRepository chapters;
  late String mangaSourceId;
  late String firstChapterId;

  setUp(() async {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));

    final sources = DriftSourceRepository(db, clock: clock);
    await sources.upsert(testSource());
    final library = DriftLibraryRepository(
      db,
      ids: SequentialIdGenerator(prefix: 'lib'),
      clock: clock,
    );
    chapters = DriftChapterRepository(
      db,
      ids: SequentialIdGenerator(prefix: 'ch'),
      clock: clock,
    );

    await library.add(
      const LibraryAddition(
        title: 'Solo Leveling',
        sourceId: 'local',
        sourceMangaKey: 'solo',
        chapters: <ChapterDraft>[
          ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1', number: 1),
          ChapterDraft(sourceChapterKey: 'c2', numberDisplay: '2', number: 2),
        ],
      ),
    );

    mangaSourceId = (await db.select(db.mangaSources).getSingle()).id;
    firstChapterId = (await chapters.chaptersFor(mangaSourceId))
        .firstWhere((chapter) => chapter.sourceChapterKey == 'c1')
        .id;
  });

  tearDown(() async {
    await db.close();
  });

  group('upsertChapters', () {
    test('keeps ids and progress while updating metadata', () async {
      await chapters.saveProgress(
        firstChapterId,
        isRead: false,
        progress: ReadingProgress(pageIndex: 4, fraction: 0.4),
      );

      clock.advance(const Duration(minutes: 5));
      await chapters.upsertChapters(mangaSourceId, const <ChapterDraft>[
        ChapterDraft(
          sourceChapterKey: 'c1',
          numberDisplay: '1',
          number: 1,
          title: 'Renamed by the source',
        ),
        ChapterDraft(sourceChapterKey: 'c3', numberDisplay: '3', number: 3),
      ]);

      final updated = await chapters.chaptersFor(mangaSourceId);
      expect(updated.map((chapter) => chapter.sourceChapterKey), <String>[
        'c1',
        'c2',
        'c3',
      ]);

      final first = updated.firstWhere(
        (chapter) => chapter.sourceChapterKey == 'c1',
      );
      expect(first.id, firstChapterId);
      expect(first.title, 'Renamed by the source');
      expect(first.fetchedAt, clock.now());

      // The chapter missing from the refresh is kept, not deleted.
      expect(
        updated.any((chapter) => chapter.sourceChapterKey == 'c2'),
        isTrue,
      );

      // A new chapter gets a fresh id.
      expect(
        updated.firstWhere((chapter) => chapter.sourceChapterKey == 'c3').id,
        'ch-1',
      );

      final progress = await chapters.progressFor(firstChapterId);
      expect(progress?.progress.pageIndex, 4);
      expect(progress?.progress.fraction, 0.4);
      expect(progress?.isRead, isFalse);
    });

    test('rejects duplicate keys before writing', () async {
      expect(
        () => chapters.upsertChapters(mangaSourceId, const <ChapterDraft>[
          ChapterDraft(sourceChapterKey: 'dup', numberDisplay: '1'),
          ChapterDraft(sourceChapterKey: 'dup', numberDisplay: '2'),
        ]),
        throwsA(isA<ArgumentError>()),
      );
      expect(await db.select(db.chapters).get(), hasLength(2));
    });

    test('reports inserted, updated and unchanged counts', () async {
      final result = await chapters.upsertChapters(
        mangaSourceId,
        const <ChapterDraft>[
          ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1', number: 1),
          ChapterDraft(
            sourceChapterKey: 'c2',
            numberDisplay: '2',
            number: 2,
            title: 'Now with a title',
          ),
          ChapterDraft(sourceChapterKey: 'c3', numberDisplay: '3', number: 3),
        ],
      );

      expect(result.inserted, 1);
      expect(result.updated, 1);
      expect(result.unchanged, 1);
      expect(result.total, 3);
    });

    test('keeps a dropped chapter with its progress and bookmark', () async {
      final secondChapter = (await chapters.chaptersFor(mangaSourceId))
          .firstWhere((chapter) => chapter.sourceChapterKey == 'c2');
      await chapters.saveProgress(
        secondChapter.id,
        isRead: false,
        progress: ReadingProgress(pageIndex: 5, fraction: 0.5),
      );
      await db
          .into(db.bookmarks)
          .insert(
            BookmarksCompanion.insert(
              id: 'bookmark-1',
              chapterId: secondChapter.id,
              pageIndex: 2,
              createdAt: clock.now().millisecondsSinceEpoch,
            ),
          );

      await chapters.upsertChapters(mangaSourceId, const <ChapterDraft>[
        ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1', number: 1),
      ]);

      final remaining = await chapters.chaptersFor(mangaSourceId);
      expect(
        remaining.map((chapter) => chapter.sourceChapterKey),
        contains('c2'),
      );
      final progress = await chapters.progressFor(secondChapter.id);
      expect(progress?.progress.pageIndex, 5);
      expect(await db.select(db.bookmarks).get(), hasLength(1));

      final source = await db.select(db.mangaSources).getSingle();
      expect(source.chapterCount, 2, reason: 'the stale row is still counted');
      expect(source.latestChapterNumber, 2);
    });

    test('refreshes source statistics after every write', () async {
      var source = await db.select(db.mangaSources).getSingle();
      expect(source.chapterCount, 2);
      expect(source.latestChapterNumber, 2);
      expect(source.lastSyncedAt, clock.now().millisecondsSinceEpoch);

      clock.advance(const Duration(minutes: 5));
      await chapters.upsertChapters(mangaSourceId, const <ChapterDraft>[
        ChapterDraft(sourceChapterKey: 'c3', numberDisplay: '2.5', number: 2.5),
      ]);

      source = await db.select(db.mangaSources).getSingle();
      expect(source.chapterCount, 3);
      expect(source.latestChapterNumber, 2.5);
      expect(source.lastSyncedAt, clock.now().millisecondsSinceEpoch);
    });

    test('a successful refresh returns a stale link to ok', () async {
      await (db.update(db.mangaSources)
            ..where((t) => t.id.equals(mangaSourceId)))
          .write(const MangaSourcesCompanion(status: Value('stale')));

      await chapters.upsertChapters(mangaSourceId, const <ChapterDraft>[
        ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1', number: 1),
      ]);

      expect((await db.select(db.mangaSources).getSingle()).status, 'ok');
    });

    test('throws for an unknown source record', () async {
      await expectLater(
        chapters.upsertChapters('missing', const <ChapterDraft>[]),
        throwsA(isA<EntityNotFoundException>()),
      );
    });
  });

  group('progress', () {
    test('saves and updates with the repository clock', () async {
      await chapters.saveProgress(
        firstChapterId,
        isRead: false,
        progress: ReadingProgress(pageIndex: 3, fraction: 0.3),
      );

      var progress = await chapters.progressFor(firstChapterId);
      expect(progress?.progress.pageIndex, 3);
      expect(progress?.progress.fraction, 0.3);
      expect(progress?.isRead, isFalse);
      expect(progress?.updatedAt, clock.now());

      clock.advance(const Duration(seconds: 30));
      await chapters.saveProgress(
        firstChapterId,
        isRead: true,
        progress: ReadingProgress(pageIndex: 9, fraction: 1),
      );

      progress = await chapters.progressFor(firstChapterId);
      expect(progress?.isRead, isTrue);
      expect(progress?.progress.pageIndex, 9);
      expect(progress?.progress.fraction, 1);
      expect(progress?.updatedAt, clock.now());

      expect(
        await db.select(db.chapterState).get(),
        hasLength(1),
        reason: 'saving twice updates the single row',
      );
    });

    test('watchProgress emits the current row', () async {
      await chapters.saveProgress(
        firstChapterId,
        isRead: false,
        progress: ReadingProgress(fraction: 0.5),
      );

      final progress = await chapters.watchProgress(firstChapterId).first;
      expect(progress?.progress.fraction, 0.5);
    });

    test('a chapter stays read after a later unread progress write', () async {
      await chapters.saveProgress(
        firstChapterId,
        isRead: true,
        progress: ReadingProgress(pageIndex: 9, fraction: 1),
      );

      clock.advance(const Duration(minutes: 1));
      await chapters.saveProgress(
        firstChapterId,
        isRead: false,
        progress: ReadingProgress(pageIndex: 2, fraction: 0.2),
      );

      final progress = await chapters.progressFor(firstChapterId);
      expect(progress?.isRead, isTrue);
      expect(progress?.progress.pageIndex, 2);
    });

    test('setRead marks read without losing the page position', () async {
      await chapters.saveProgress(
        firstChapterId,
        isRead: false,
        progress: ReadingProgress(pageIndex: 4, fraction: 0.4),
      );

      clock.advance(const Duration(minutes: 2));
      await chapters.setRead(firstChapterId, isRead: true);

      final progress = await chapters.progressFor(firstChapterId);
      expect(progress?.isRead, isTrue);
      expect(progress?.progress.pageIndex, 4);
      expect(progress?.progress.fraction, 0.4);
      expect(progress?.updatedAt, clock.now());
    });

    test('setRead(false) deletes the progress row', () async {
      await chapters.saveProgress(
        firstChapterId,
        isRead: true,
        progress: ReadingProgress(pageIndex: 9, fraction: 1),
      );

      await chapters.setRead(firstChapterId, isRead: false);

      expect(await chapters.progressFor(firstChapterId), isNull);
      expect(await db.select(db.chapterState).get(), isEmpty);
    });

    test('saveProgress stamps the library card in the same write', () async {
      expect(
        (await db.select(db.libraryEntries).getSingle()).lastReadAt,
        isNull,
      );

      clock.advance(const Duration(minutes: 3));
      await chapters.saveProgress(
        firstChapterId,
        isRead: false,
        progress: ReadingProgress(pageIndex: 1, fraction: 0.1),
      );

      expect(
        (await db.select(db.libraryEntries).getSingle()).lastReadAt,
        clock.now().millisecondsSinceEpoch,
      );
    });

    test('a failing library stamp rolls the progress row back', () async {
      await db.customStatement(
        'CREATE TRIGGER fail_stamp BEFORE UPDATE ON library_entries '
        "BEGIN SELECT RAISE(ABORT, 'forced stamp failure'); END;",
      );

      await expectLater(
        chapters.saveProgress(
          firstChapterId,
          isRead: true,
          progress: ReadingProgress(pageIndex: 4, fraction: 0.4),
        ),
        throwsA(anything),
      );

      expect(await chapters.progressFor(firstChapterId), isNull);
      expect(
        (await db.select(db.libraryEntries).getSingle()).lastReadAt,
        isNull,
      );
    });

    test('an unknown chapter does not stamp anything', () async {
      await expectLater(
        chapters.setRead('missing', isRead: true),
        throwsA(isA<EntityNotFoundException>()),
      );
      expect(
        (await db.select(db.libraryEntries).getSingle()).lastReadAt,
        isNull,
      );
    });
    test('throws for an unknown chapter', () async {
      await expectLater(
        chapters.saveProgress(
          'missing',
          isRead: false,
          progress: const ReadingProgress.none(),
        ),
        throwsA(isA<EntityNotFoundException>()),
      );
      expect(await chapters.progressFor('missing'), isNull);
    });
  });

  group('pages', () {
    test('replacePages orders rows and swaps the whole list', () async {
      await chapters.replacePages(firstChapterId, <ReaderPage>[
        ReaderPage(
          chapterId: firstChapterId,
          pageIndex: 1,
          url: 'https://example.test/2.jpg',
        ),
        ReaderPage(
          chapterId: firstChapterId,
          pageIndex: 0,
          url: 'https://example.test/1.jpg',
          headers: const <String, String>{'Referer': 'https://example.test/'},
          width: 800,
          height: 1200,
          fetchedAt: clock.now(),
        ),
      ]);

      final pages = await chapters.pagesFor(firstChapterId);
      expect(pages.map((page) => page.pageIndex), <int>[0, 1]);
      expect(pages.first.url, 'https://example.test/1.jpg');
      expect(pages.first.headers['Referer'], 'https://example.test/');
      expect(pages.first.width, 800);
      expect(pages.first.fetchedAt, clock.now());

      await chapters.replacePages(firstChapterId, <ReaderPage>[
        ReaderPage(
          chapterId: firstChapterId,
          pageIndex: 0,
          url: 'https://example.test/new.jpg',
        ),
      ]);

      final replaced = await chapters.pagesFor(firstChapterId);
      expect(replaced, hasLength(1));
      expect(replaced.single.url, 'https://example.test/new.jpg');
    });

    test('re-resolving the same URL keeps measured dimensions', () async {
      await chapters.replacePages(firstChapterId, <ReaderPage>[
        ReaderPage(
          chapterId: firstChapterId,
          pageIndex: 0,
          url: 'https://example.test/1.jpg',
          width: 800,
          height: 1200,
          byteSize: 25_000,
        ),
      ]);

      clock.advance(const Duration(hours: 1));
      await chapters.replacePages(firstChapterId, <ReaderPage>[
        ReaderPage(
          chapterId: firstChapterId,
          pageIndex: 0,
          url: 'https://example.test/1.jpg',
        ),
      ]);

      final page = (await chapters.pagesFor(firstChapterId)).single;
      expect(page.width, 800);
      expect(page.height, 1200);
      expect(page.byteSize, 25_000);
      expect(page.fetchedAt, clock.now());
    });

    test('changing a URL discards the old dimensions', () async {
      await chapters.replacePages(firstChapterId, <ReaderPage>[
        ReaderPage(
          chapterId: firstChapterId,
          pageIndex: 0,
          url: 'https://example.test/1.jpg',
          width: 800,
          height: 1200,
        ),
        ReaderPage(
          chapterId: firstChapterId,
          pageIndex: 1,
          url: 'https://example.test/2.jpg',
          width: 900,
          height: 1300,
        ),
      ]);

      await chapters.replacePages(firstChapterId, <ReaderPage>[
        ReaderPage(
          chapterId: firstChapterId,
          pageIndex: 0,
          url: 'https://example.test/new.jpg',
        ),
        ReaderPage(
          chapterId: firstChapterId,
          pageIndex: 1,
          url: 'https://example.test/2.jpg',
        ),
      ]);

      final pages = await chapters.pagesFor(firstChapterId);
      expect(pages.first.width, isNull);
      expect(pages.first.height, isNull);
      expect(pages[1].width, 900);
      expect(pages[1].height, 1300);
    });

    test('setPageDimensions updates and validates measurements', () async {
      await chapters.replacePages(firstChapterId, <ReaderPage>[
        ReaderPage(
          chapterId: firstChapterId,
          pageIndex: 0,
          url: 'https://example.test/1.jpg',
        ),
      ]);

      await chapters.setPageDimensions(
        firstChapterId,
        0,
        width: 1024,
        height: 1536,
        byteSize: 42000,
      );
      final page = (await chapters.pagesFor(firstChapterId)).single;
      expect(page.width, 1024);
      expect(page.height, 1536);
      expect(page.byteSize, 42000);

      await expectLater(
        chapters.setPageDimensions(
          firstChapterId,
          0,
          width: 100,
          height: 100,
          byteSize: 0,
        ),
        throwsA(isA<ArgumentError>()),
      );

      await expectLater(
        chapters.setPageDimensions(firstChapterId, 0, width: 0, height: 100),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        chapters.setPageDimensions(firstChapterId, 0, width: 100, height: -1),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        chapters.setPageDimensions(firstChapterId, 99, width: 1, height: 1),
        throwsA(isA<EntityNotFoundException>()),
      );
    });

    test('rejects pages from another chapter and duplicate indexes', () async {
      expect(
        () => chapters.replacePages(firstChapterId, <ReaderPage>[
          const ReaderPage(
            chapterId: 'other',
            pageIndex: 0,
            url: 'https://example.test/1.jpg',
          ),
        ]),
        throwsA(isA<ArgumentError>()),
      );

      expect(
        () => chapters.replacePages(firstChapterId, <ReaderPage>[
          ReaderPage(chapterId: firstChapterId, pageIndex: 0, url: 'a'),
          ReaderPage(chapterId: firstChapterId, pageIndex: 0, url: 'b'),
        ]),
        throwsA(isA<ArgumentError>()),
      );

      expect(await db.select(db.pages).get(), isEmpty);
    });

    test('throws for an unknown chapter', () async {
      await expectLater(
        chapters.replacePages('missing', const <ReaderPage>[]),
        throwsA(isA<EntityNotFoundException>()),
      );
    });
  });
}
