import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_bookmark_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/commands/source_link_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/enums/source_kind.dart';
import 'package:mori/domain/exceptions/entity_not_found_exception.dart';

import '../../support/repository_support.dart';

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late DriftLibraryRepository library;
  late DriftBookmarkRepository bookmarks;
  late String mangaId;
  late String localLinkId;
  late String mangadexLinkId;
  late String localChapterOne;
  late String mangadexChapterOne;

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
    bookmarks = DriftBookmarkRepository(
      db,
      ids: SequentialIdGenerator(prefix: 'bm'),
      clock: clock,
    );

    final item = await library.add(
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
    mangaId = item.manga.id;

    await library.linkSource(
      SourceLinkAddition(
        mangaId: mangaId,
        sourceId: 'mangadex',
        sourceMangaKey: 'solo-md',
        chapters: const <ChapterDraft>[
          ChapterDraft(sourceChapterKey: 'md-1', numberDisplay: '1', number: 1),
        ],
      ),
    );

    final links = await db.select(db.mangaSources).get();
    localLinkId = links.firstWhere((link) => link.sourceId == 'local').id;
    mangadexLinkId = links.firstWhere((link) => link.sourceId == 'mangadex').id;
    localChapterOne = await _chapterId(db, localLinkId, 'c1');
    mangadexChapterOne = await _chapterId(db, mangadexLinkId, 'md-1');
  });

  tearDown(() async {
    await db.close();
  });

  test('saves a page and reads it back', () async {
    final saved = await bookmarks.add(
      chapterId: localChapterOne,
      pageIndex: 4,
      note: 'the panel',
      thumbnailPath: 'covers/thumb.webp',
    );

    expect(saved.id, 'bm-1');
    expect(saved.pageIndex, 4);
    expect(saved.note, 'the panel');
    expect(saved.createdAt, clock.now());

    final forChapter = await bookmarks.watchForChapter(localChapterOne).first;
    expect(forChapter, <dynamic>[saved]);
  });

  test(
    'is idempotent per chapter and page and updates a supplied note',
    () async {
      final first = await bookmarks.add(
        chapterId: localChapterOne,
        pageIndex: 4,
        note: 'first',
      );

      clock.advance(const Duration(minutes: 1));
      final second = await bookmarks.add(
        chapterId: localChapterOne,
        pageIndex: 4,
        note: 'second',
        thumbnailPath: 'thumb.webp',
      );

      expect(second.id, first.id);
      expect(second.note, 'second');
      expect(second.thumbnailPath, 'thumb.webp');
      expect(second.createdAt, first.createdAt);
      expect(await db.select(db.bookmarks).get(), hasLength(1));
    },
  );

  test('leaves an existing note alone when the re-save omits it', () async {
    await bookmarks.add(
      chapterId: localChapterOne,
      pageIndex: 4,
      note: 'keep me',
      thumbnailPath: 'thumb.webp',
    );

    final again = await bookmarks.add(chapterId: localChapterOne, pageIndex: 4);

    expect(again.note, 'keep me');
    expect(again.thumbnailPath, 'thumb.webp');
  });

  test('a different page is a different bookmark', () async {
    await bookmarks.add(chapterId: localChapterOne, pageIndex: 0);
    await bookmarks.add(chapterId: localChapterOne, pageIndex: 1);

    expect(await db.select(db.bookmarks).get(), hasLength(2));
  });

  test('rejects a negative page index', () {
    expect(
      () => bookmarks.add(chapterId: localChapterOne, pageIndex: -1),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('throws for an unknown chapter', () async {
    await expectLater(
      bookmarks.add(chapterId: 'nope', pageIndex: 0),
      throwsA(isA<EntityNotFoundException>()),
    );
  });

  test('orders chapter bookmarks by page index', () async {
    await bookmarks.add(chapterId: localChapterOne, pageIndex: 2);
    await bookmarks.add(chapterId: localChapterOne, pageIndex: 0);
    await bookmarks.add(chapterId: localChapterOne, pageIndex: 1);

    final ordered = await bookmarks.watchForChapter(localChapterOne).first;

    expect(ordered.map((bookmark) => bookmark.pageIndex), <int>[0, 1, 2]);
  });

  test('joins every link of a title, newest first', () async {
    await bookmarks.add(
      chapterId: localChapterOne,
      pageIndex: 1,
      note: 'from local',
    );
    clock.advance(const Duration(minutes: 5));
    await bookmarks.add(
      chapterId: mangadexChapterOne,
      pageIndex: 2,
      note: 'from mangadex',
    );

    final forManga = await bookmarks.watchForManga(mangaId).first;

    expect(forManga, hasLength(2));
    expect(forManga.first.bookmark.note, 'from mangadex');
    expect(forManga.first.mangaSourceId, mangadexLinkId);
    expect(forManga.first.mangaId, mangaId);
    expect(forManga.first.chapterNumberDisplay, '1');

    expect(forManga.last.bookmark.note, 'from local');
    expect(forManga.last.mangaSourceId, localLinkId);
  });

  test('only returns the requested title', () async {
    final other = await library.add(
      const LibraryAddition(
        title: 'Other Title',
        sourceId: 'local',
        sourceMangaKey: 'other',
        chapters: <ChapterDraft>[
          ChapterDraft(sourceChapterKey: 'o1', numberDisplay: '1', number: 1),
        ],
      ),
    );
    final otherLink = (await db.select(db.mangaSources).get()).firstWhere(
      (link) => link.mangaId == other.manga.id,
    );
    final otherChapter = await _chapterId(db, otherLink.id, 'o1');

    await bookmarks.add(chapterId: localChapterOne, pageIndex: 0);
    await bookmarks.add(chapterId: otherChapter, pageIndex: 0);

    final forManga = await bookmarks.watchForManga(mangaId).first;

    expect(forManga, hasLength(1));
    expect(forManga.single.bookmark.chapterId, localChapterOne);
  });

  test('deleting a chapter cascades its bookmarks only', () async {
    await bookmarks.add(chapterId: localChapterOne, pageIndex: 0);
    await bookmarks.add(chapterId: mangadexChapterOne, pageIndex: 0);

    await (db.delete(
      db.chapters,
    )..where((t) => t.id.equals(localChapterOne))).go();

    final remaining = await db.select(db.bookmarks).get();
    expect(remaining, hasLength(1));
    expect(remaining.single.chapterId, mangadexChapterOne);
  });

  test('unlinking a source cascades that link\u2019s bookmarks only', () async {
    await bookmarks.add(chapterId: localChapterOne, pageIndex: 0);
    await bookmarks.add(chapterId: mangadexChapterOne, pageIndex: 0);

    await library.unlinkSource(localLinkId);

    final remaining = await db.select(db.bookmarks).get();
    expect(remaining, hasLength(1));
    expect(remaining.single.chapterId, mangadexChapterOne);
  });

  test('updateNote replaces, clears and rejects an unknown id', () async {
    final saved = await bookmarks.add(
      chapterId: localChapterOne,
      pageIndex: 0,
      note: 'old',
    );

    await bookmarks.updateNote(saved.id, 'new');
    expect(
      (await bookmarks.watchForChapter(localChapterOne).first).single.note,
      'new',
    );

    await bookmarks.updateNote(saved.id, null);
    expect(
      (await bookmarks.watchForChapter(localChapterOne).first).single.note,
      isNull,
    );

    await expectLater(
      bookmarks.updateNote('missing', 'x'),
      throwsA(isA<EntityNotFoundException>()),
    );
  });

  test('remove is idempotent', () async {
    final saved = await bookmarks.add(chapterId: localChapterOne, pageIndex: 0);

    await bookmarks.remove(saved.id);
    await bookmarks.remove(saved.id);

    expect(await db.select(db.bookmarks).get(), isEmpty);
  });
}

Future<String> _chapterId(
  AppDatabase db,
  String mangaSourceId,
  String sourceChapterKey,
) async {
  final row =
      await (db.select(db.chapters)..where(
            (t) =>
                t.mangaSourceId.equals(mangaSourceId) &
                t.sourceChapterKey.equals(sourceChapterKey),
          ))
          .getSingle();
  return row.id;
}
