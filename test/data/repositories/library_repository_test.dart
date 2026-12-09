import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_chapter_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/commands/source_link_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/entities/reader_page.dart';
import 'package:mori/domain/enums/library_sort.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/enums/manga_status.dart';
import 'package:mori/domain/enums/source_kind.dart';
import 'package:mori/domain/exceptions/entity_not_found_exception.dart';
import 'package:mori/domain/exceptions/library_entry_exists_exception.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';
import 'package:path/path.dart' as p;

import '../../support/repository_support.dart';

LibraryAddition _addition({
  String title = 'Solo Leveling',
  String sourceId = 'local',
  String key = 'solo-leveling',
  String? author = 'Chugong',
  String? coverPath = '/covers/solo.webp',
  List<ChapterDraft> chapters = const <ChapterDraft>[],
}) => LibraryAddition(
  title: title,
  sourceId: sourceId,
  sourceMangaKey: key,
  altTitles: const <String>['Na Honjaman Level Up'],
  author: author,
  genres: const <String>['Action', 'Fantasy'],
  mangaStatus: MangaStatus.ongoing,
  year: 2018,
  coverPath: coverPath,
  sourceUrl: 'https://example.test/solo',
  sourceTitle: 'Solo Leveling (source title)',
  chapters: chapters,
);

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late DriftLibraryRepository library;
  late DriftSourceRepository sources;
  late DriftChapterRepository chapters;

  setUp(() async {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));
    library = DriftLibraryRepository(
      db,
      ids: SequentialIdGenerator(),
      clock: clock,
    );
    chapters = DriftChapterRepository(
      db,
      ids: SequentialIdGenerator(prefix: 'chapter'),
      clock: clock,
    );
    sources = DriftSourceRepository(db, clock: clock);
    await sources.upsert(testSource());
  });

  tearDown(() async {
    await db.close();
  });

  group('add', () {
    test(
      'writes the title, source record, chapters and entry atomically',
      () async {
        final item = await library.add(
          _addition(
            chapters: const <ChapterDraft>[
              ChapterDraft(
                sourceChapterKey: 'c1',
                numberDisplay: '1',
                number: 1,
              ),
              ChapterDraft(
                sourceChapterKey: 'c2',
                numberDisplay: '2',
                number: 2,
              ),
            ],
          ),
        );

        expect(item.manga.id, 'test-id-1');
        expect(item.manga.title, 'Solo Leveling');
        expect(item.manga.altTitles, <String>['Na Honjaman Level Up']);
        expect(item.manga.genres, <String>['Action', 'Fantasy']);
        expect(item.manga.status, MangaStatus.ongoing);
        expect(item.manga.coverPath, '/covers/solo.webp');
        expect(item.manga.createdAt, clock.now());

        expect(item.entry.mangaId, item.manga.id);
        expect(item.entry.status, LibraryStatus.planToRead);
        expect(item.entry.addedAt, clock.now());

        final mangaRows = await db.select(db.manga).get();
        expect(mangaRows, hasLength(1));
        expect(mangaRows.single.updatedAt, clock.now().millisecondsSinceEpoch);

        final sourceRows = await db.select(db.mangaSources).get();
        expect(sourceRows, hasLength(1));
        expect(sourceRows.single.id, 'test-id-2');
        expect(sourceRows.single.mangaId, item.manga.id);
        expect(sourceRows.single.sourceMangaKey, 'solo-leveling');
        expect(sourceRows.single.chapterCount, 2);
        expect(
          sourceRows.single.lastSyncedAt,
          clock.now().millisecondsSinceEpoch,
        );

        final chapterRows = await db.select(db.chapters).get();
        expect(chapterRows, hasLength(2));
        expect(chapterRows.map((row) => row.mangaSourceId).toSet(), <String>{
          sourceRows.single.id,
        });
        expect(
          chapterRows.every(
            (row) => row.fetchedAt == clock.now().millisecondsSinceEpoch,
          ),
          isTrue,
        );

        expect(await db.select(db.libraryEntries).get(), hasLength(1));
      },
    );

    test('rejects a duplicate source record', () async {
      await library.add(_addition());

      await expectLater(
        library.add(_addition()),
        throwsA(isA<LibraryEntryExistsException>()),
      );

      expect(await db.select(db.manga).get(), hasLength(1));
      expect(await db.select(db.mangaSources).get(), hasLength(1));
    });

    test('rejects an empty title', () {
      expect(
        () => library.add(_addition(title: '   ')),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('rejects an uninstalled source', () async {
      await expectLater(
        library.add(_addition(sourceId: 'mangadex')),
        throwsA(isA<EntityNotFoundException>()),
      );
      expect(await db.select(db.manga).get(), isEmpty);
    });

    test('rejects duplicate chapter keys in one addition', () async {
      await expectLater(
        library.add(
          _addition(
            chapters: const <ChapterDraft>[
              ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1'),
              ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '2'),
            ],
          ),
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(await db.select(db.manga).get(), isEmpty);
    });
  });

  group('linkSource', () {
    test('attaches a second source without a second library card', () async {
      await sources.upsert(
        testSource(
          id: 'mangadex',
          displayName: 'MangaDex',
          kind: SourceKind.builtin,
        ),
      );
      final item = await library.add(_addition(key: 'solo-local'));

      final linked = await library.linkSource(
        SourceLinkAddition(
          mangaId: item.manga.id,
          sourceId: 'mangadex',
          sourceMangaKey: 'solo-md',
          sourceUrl: 'https://mangadex.test/solo',
          sourceTitle: 'Solo Leveling',
          chapters: const <ChapterDraft>[
            ChapterDraft(sourceChapterKey: 'm1', numberDisplay: '1'),
            ChapterDraft(sourceChapterKey: 'm2', numberDisplay: '2'),
          ],
        ),
      );

      expect(linked.mangaId, item.manga.id);
      expect(linked.sourceId, 'mangadex');
      expect(linked.chapterCount, 2);
      expect(linked.lastSyncedAt, clock.now());
      expect(await db.select(db.libraryEntries).get(), hasLength(1));
      expect(await db.select(db.manga).get(), hasLength(1));

      final links = await db.select(db.mangaSources).get();
      expect(links, hasLength(2));
      expect(links.every((row) => row.mangaId == item.manga.id), isTrue);
      expect(await db.select(db.chapters).get(), hasLength(2));
    });

    test('linking the same source twice is idempotent', () async {
      await sources.upsert(
        testSource(
          id: 'mangadex',
          displayName: 'MangaDex',
          kind: SourceKind.builtin,
        ),
      );
      final item = await library.add(_addition(key: 'solo-local'));
      final addition = SourceLinkAddition(
        mangaId: item.manga.id,
        sourceId: 'mangadex',
        sourceMangaKey: 'solo-md',
        chapters: const <ChapterDraft>[
          ChapterDraft(sourceChapterKey: 'm1', numberDisplay: '1'),
        ],
      );

      final first = await library.linkSource(addition);
      clock.advance(const Duration(hours: 1));
      final second = await library.linkSource(
        SourceLinkAddition(
          mangaId: item.manga.id,
          sourceId: 'mangadex',
          sourceMangaKey: 'solo-md',
          sourceUrl: 'https://mangadex.test/solo?v=2',
          sourceTitle: 'Solo Leveling (renamed)',
          chapters: const <ChapterDraft>[
            ChapterDraft(sourceChapterKey: 'm1', numberDisplay: '1'),
            ChapterDraft(sourceChapterKey: 'm2', numberDisplay: '2'),
          ],
        ),
      );

      expect(second.id, first.id);
      expect(second.chapterCount, 2);
      expect(second.lastSyncedAt, clock.now());
      expect(second.sourceUrl, 'https://mangadex.test/solo?v=2');
      expect(second.sourceTitle, 'Solo Leveling (renamed)');
      expect(
        await (db.select(
          db.mangaSources,
        )..where((t) => t.sourceId.equals('mangadex'))).get(),
        hasLength(1),
      );
      expect(await db.select(db.chapters).get(), hasLength(2));
    });

    test('refuses a source key owned by a different title', () async {
      await sources.upsert(
        testSource(
          id: 'mangadex',
          displayName: 'MangaDex',
          kind: SourceKind.builtin,
        ),
      );
      final first = await library.add(_addition(title: 'First', key: 'a'));
      final other = await library.add(_addition(title: 'Other', key: 'b'));
      await library.linkSource(
        SourceLinkAddition(
          mangaId: first.manga.id,
          sourceId: 'mangadex',
          sourceMangaKey: 'solo-md',
        ),
      );

      await expectLater(
        library.linkSource(
          SourceLinkAddition(
            mangaId: other.manga.id,
            sourceId: 'mangadex',
            sourceMangaKey: 'solo-md',
          ),
        ),
        throwsA(
          isA<LibraryEntryExistsException>().having(
            (exception) => exception.mangaId,
            'mangaId',
            first.manga.id,
          ),
        ),
      );

      expect(await db.select(db.mangaSources).get(), hasLength(3));
    });

    test('throws for unknown titles, sources and an empty key', () async {
      final item = await library.add(_addition());

      await expectLater(
        library.linkSource(
          SourceLinkAddition(
            mangaId: 'missing',
            sourceId: 'local',
            sourceMangaKey: 'x',
          ),
        ),
        throwsA(isA<EntityNotFoundException>()),
      );
      await expectLater(
        library.linkSource(
          SourceLinkAddition(
            mangaId: item.manga.id,
            sourceId: 'missing',
            sourceMangaKey: 'x',
          ),
        ),
        throwsA(isA<EntityNotFoundException>()),
      );
      expect(
        () => library.linkSource(
          SourceLinkAddition(
            mangaId: item.manga.id,
            sourceId: 'local',
            sourceMangaKey: '   ',
          ),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('rolls back the link when a chapter write fails', () async {
      final item = await library.add(
        _addition(
          key: 'solo-local',
          chapters: const <ChapterDraft>[
            ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1'),
          ],
        ),
      );
      final existingChapterId = (await db.select(db.chapters).getSingle()).id;
      final failing = DriftLibraryRepository(
        db,
        ids: RepeatingIdGenerator(existingChapterId),
        clock: clock,
      );

      await expectLater(
        failing.linkSource(
          SourceLinkAddition(
            mangaId: item.manga.id,
            sourceId: 'local',
            sourceMangaKey: 'solo-second',
            chapters: const <ChapterDraft>[
              ChapterDraft(sourceChapterKey: 's1', numberDisplay: '1'),
            ],
          ),
        ),
        throwsA(anything),
      );

      expect(await db.select(db.mangaSources).get(), hasLength(1));
      expect(await db.select(db.chapters).get(), hasLength(1));
      expect(await db.select(db.libraryEntries).get(), hasLength(1));
    });
  });

  group('reads', () {
    test('find returns the joined card or null', () async {
      final item = await library.add(_addition());

      final found = await library.find(item.manga.id);
      expect(found?.manga.title, 'Solo Leveling');
      expect(found?.entry.mangaId, item.manga.id);

      clock.advance(const Duration(minutes: 1));
      final other = await library.add(_addition(key: 'other', title: 'Other'));
      expect(await library.find('missing'), isNull);
      expect(await library.find(other.manga.id), isNotNull);
    });

    test('watchLibrary filters by shelf and favourites', () async {
      final first = await library.add(_addition(title: 'First', key: 'a'));
      clock.advance(const Duration(minutes: 1));
      final second = await library.add(_addition(title: 'Second', key: 'b'));

      await library.updateStatus(first.manga.id, LibraryStatus.reading);
      await library.setFavorite(second.manga.id, isFavorite: true);

      final reading = await library
          .watchLibrary(status: LibraryStatus.reading)
          .first;
      expect(reading.map((item) => item.manga.id), <String>[first.manga.id]);

      final favourites = await library.watchLibrary(favoritesOnly: true).first;
      expect(favourites.map((item) => item.manga.id), <String>[
        second.manga.id,
      ]);

      final all = await library.watchLibrary().first;
      expect(all, hasLength(2));
      // Newest addition first while nothing has been read.
      expect(all.first.manga.id, second.manga.id);
    });

    test('progress stamps lastReadAt and reorders the library', () async {
      final first = await library.add(
        _addition(
          title: 'First',
          key: 'a',
          chapters: const <ChapterDraft>[
            ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1'),
          ],
        ),
      );
      clock.advance(const Duration(minutes: 1));
      final second = await library.add(_addition(title: 'Second', key: 'b'));

      final firstSource = await (db.select(
        db.mangaSources,
      )..where((t) => t.mangaId.equals(first.manga.id))).getSingle();
      final firstChapter = (await chapters.chaptersFor(firstSource.id)).single;

      clock.advance(const Duration(minutes: 10));
      await chapters.saveProgress(
        firstChapter.id,
        isRead: false,
        progress: ReadingProgress(pageIndex: 2, fraction: 0.2),
      );

      final all = await library.watchLibrary().first;
      expect(all.map((item) => item.manga.id), <String>[
        first.manga.id,
        second.manga.id,
      ]);
      expect(all.first.entry.lastReadAt, clock.now());
    });
  });

  group('entry updates', () {
    test('updates status, favourite, order and notes', () async {
      final item = await library.add(_addition());

      await library.updateStatus(item.manga.id, LibraryStatus.onHold);
      await library.setFavorite(item.manga.id, isFavorite: true);
      await library.setSortOrder(item.manga.id, 7);
      await library.setNotes(item.manga.id, 'read on the train');

      final updated = await library.find(item.manga.id);
      expect(updated?.entry.status, LibraryStatus.onHold);
      expect(updated?.entry.isFavorite, isTrue);
      expect(updated?.entry.sortOrder, 7);
      expect(updated?.entry.notes, 'read on the train');

      await library.setSortOrder(item.manga.id, null);
      await library.setNotes(item.manga.id, null);
      final cleared = await library.find(item.manga.id);
      expect(cleared?.entry.sortOrder, isNull);
      expect(cleared?.entry.notes, isNull);
    });

    test('throws when the entry does not exist', () async {
      await expectLater(
        library.updateStatus('missing', LibraryStatus.reading),
        throwsA(isA<EntityNotFoundException>()),
      );
      await expectLater(
        library.setFavorite('missing', isFavorite: true),
        throwsA(isA<EntityNotFoundException>()),
      );
      await expectLater(
        library.setNotes('missing', 'x'),
        throwsA(isA<EntityNotFoundException>()),
      );
    });
  });

  group('unlinkSource', () {
    test('erases one link and leaves the rest of the title intact', () async {
      await sources.upsert(
        testSource(
          id: 'mangadex',
          displayName: 'MangaDex',
          kind: SourceKind.builtin,
        ),
      );
      final item = await library.add(
        _addition(
          key: 'solo-local',
          chapters: const <ChapterDraft>[
            ChapterDraft(sourceChapterKey: 'l1', numberDisplay: '1'),
          ],
        ),
      );
      await library.linkSource(
        SourceLinkAddition(
          mangaId: item.manga.id,
          sourceId: 'mangadex',
          sourceMangaKey: 'solo-md',
          chapters: const <ChapterDraft>[
            ChapterDraft(sourceChapterKey: 'm1', numberDisplay: '1'),
          ],
        ),
      );

      final localLink =
          await (db.select(db.mangaSources)..where(
                (t) =>
                    t.mangaId.equals(item.manga.id) &
                    t.sourceId.equals('local'),
              ))
              .getSingle();
      final link =
          await (db.select(db.mangaSources)..where(
                (t) =>
                    t.mangaId.equals(item.manga.id) &
                    t.sourceId.equals('mangadex'),
              ))
              .getSingle();

      final localChapter = (await chapters.chaptersFor(localLink.id)).single;
      final linkedChapter = (await chapters.chaptersFor(link.id)).single;

      await chapters.saveProgress(
        localChapter.id,
        isRead: false,
        progress: ReadingProgress(pageIndex: 1, fraction: 0.1),
      );
      await chapters.saveProgress(
        linkedChapter.id,
        isRead: true,
        progress: ReadingProgress(pageIndex: 5, fraction: 0.5),
      );
      await chapters.replacePages(localChapter.id, <ReaderPage>[
        ReaderPage(
          chapterId: localChapter.id,
          pageIndex: 0,
          url: 'https://local.test/0.png',
        ),
      ]);
      await chapters.replacePages(linkedChapter.id, <ReaderPage>[
        ReaderPage(
          chapterId: linkedChapter.id,
          pageIndex: 0,
          url: 'https://mangadex.test/0.png',
        ),
      ]);

      final now = clock.now().millisecondsSinceEpoch;
      await db
          .into(db.bookmarks)
          .insert(
            BookmarksCompanion.insert(
              id: 'bookmark-local',
              chapterId: localChapter.id,
              pageIndex: 0,
              createdAt: now,
            ),
          );
      await db
          .into(db.bookmarks)
          .insert(
            BookmarksCompanion.insert(
              id: 'bookmark-linked',
              chapterId: linkedChapter.id,
              pageIndex: 0,
              createdAt: now,
            ),
          );

      final ftsBefore = await db
          .customSelect(
            'SELECT manga_id, title FROM manga_fts ORDER BY manga_id',
          )
          .get();

      await library.unlinkSource(link.id);

      expect(
        await (db.select(
          db.mangaSources,
        )..where((t) => t.id.equals(link.id))).getSingleOrNull(),
        isNull,
      );
      expect(
        await (db.select(
          db.chapters,
        )..where((t) => t.mangaSourceId.equals(link.id))).get(),
        isEmpty,
      );
      expect(
        await (db.select(
          db.chapterState,
        )..where((t) => t.chapterId.equals(linkedChapter.id))).get(),
        isEmpty,
      );
      expect(
        await (db.select(
          db.bookmarks,
        )..where((t) => t.chapterId.equals(linkedChapter.id))).get(),
        isEmpty,
      );
      expect(
        await (db.select(
          db.pages,
        )..where((t) => t.chapterId.equals(linkedChapter.id))).get(),
        isEmpty,
      );

      // The other link keeps its chapters, progress, pages and bookmark.
      expect(
        await (db.select(
          db.chapters,
        )..where((t) => t.mangaSourceId.equals(localLink.id))).get(),
        hasLength(1),
      );
      expect(
        await (db.select(
          db.chapterState,
        )..where((t) => t.chapterId.equals(localChapter.id))).get(),
        hasLength(1),
      );
      expect(
        await (db.select(
          db.pages,
        )..where((t) => t.chapterId.equals(localChapter.id))).get(),
        hasLength(1),
      );
      expect(
        await (db.select(
          db.bookmarks,
        )..where((t) => t.chapterId.equals(localChapter.id))).get(),
        hasLength(1),
      );

      // The title and its library card survive.
      expect(await db.select(db.manga).get(), hasLength(1));
      expect(await db.select(db.libraryEntries).get(), hasLength(1));
      expect(await library.find(item.manga.id), isNotNull);

      final ftsAfter = await db
          .customSelect(
            'SELECT manga_id, title FROM manga_fts ORDER BY manga_id',
          )
          .get();
      expect(
        ftsAfter
            .map(
              (row) =>
                  '${row.read<String>('manga_id')}|'
                  '${row.read<String>('title')}',
            )
            .toList(),
        ftsBefore
            .map(
              (row) =>
                  '${row.read<String>('manga_id')}|'
                  '${row.read<String>('title')}',
            )
            .toList(),
      );
    });

    test('throws for an unknown link', () async {
      await expectLater(
        library.unlinkSource('missing'),
        throwsA(isA<EntityNotFoundException>()),
      );
    });
  });

  group('watchLibrary sorts', () {
    Future<void> setLastRead(String mangaId, DateTime? value) async {
      await (db.update(
        db.libraryEntries,
      )..where((t) => t.mangaId.equals(mangaId))).write(
        LibraryEntriesCompanion(
          lastReadAt: Value(value?.millisecondsSinceEpoch),
        ),
      );
    }

    test('title orders by normalised title then id', () async {
      final first = await library.add(
        _addition(title: 'solo leveling', key: 'a'),
      );
      final second = await library.add(
        _addition(title: 'Solo  Leveling!', key: 'b'),
      );
      final alpha = await library.add(_addition(title: 'Alpha', key: 'c'));

      final sorted = await library.watchLibrary(sort: LibrarySort.title).first;

      expect(sorted.map((item) => item.manga.id), <String>[
        alpha.manga.id,
        first.manga.id,
        second.manga.id,
      ]);
    });

    test('recentlyAdded puts newest first and breaks ties by id', () async {
      final first = await library.add(_addition(title: 'First', key: 'a'));
      clock.advance(const Duration(minutes: 1));
      final second = await library.add(_addition(title: 'Second', key: 'b'));
      clock.advance(const Duration(minutes: 1));
      final third = await library.add(_addition(title: 'Third', key: 'c'));

      final sorted = await library
          .watchLibrary(sort: LibrarySort.recentlyAdded)
          .first;

      expect(sorted.map((item) => item.manga.id), <String>[
        third.manga.id,
        second.manga.id,
        first.manga.id,
      ]);
    });

    test('recentlyAdded breaks a same-instant tie by id', () async {
      final first = await library.add(_addition(title: 'Zeta', key: 'a'));
      final second = await library.add(_addition(title: 'Aardvark', key: 'b'));

      final sorted = await library
          .watchLibrary(sort: LibrarySort.recentlyAdded)
          .first;

      expect(sorted.map((item) => item.manga.id), <String>[
        first.manga.id,
        second.manga.id,
      ]);
    });

    test('recentlyRead (the default) puts unread titles last', () async {
      final first = await library.add(_addition(title: 'First', key: 'a'));
      clock.advance(const Duration(minutes: 1));
      final second = await library.add(_addition(title: 'Second', key: 'b'));
      clock.advance(const Duration(minutes: 1));
      final third = await library.add(_addition(title: 'Third', key: 'c'));

      await setLastRead(
        first.manga.id,
        clock.now().add(const Duration(hours: 2)),
      );
      await setLastRead(
        third.manga.id,
        clock.now().add(const Duration(hours: 1)),
      );

      final sorted = await library.watchLibrary().first;
      expect(sorted.map((item) => item.manga.id), <String>[
        first.manga.id,
        third.manga.id,
        second.manga.id,
      ]);
    });

    test('manual puts unordered titles last', () async {
      final first = await library.add(_addition(title: 'First', key: 'a'));
      clock.advance(const Duration(minutes: 1));
      final second = await library.add(_addition(title: 'Second', key: 'b'));
      clock.advance(const Duration(minutes: 1));
      final third = await library.add(_addition(title: 'Third', key: 'c'));

      await library.setSortOrder(first.manga.id, 2);
      await library.setSortOrder(second.manga.id, 0);

      final sorted = await library.watchLibrary(sort: LibrarySort.manual).first;

      expect(sorted.map((item) => item.manga.id), <String>[
        second.manga.id,
        first.manga.id,
        third.manga.id,
      ]);
    });

    test('filters combine with a sort', () async {
      final first = await library.add(_addition(title: 'Alpha', key: 'a'));
      clock.advance(const Duration(minutes: 1));
      final second = await library.add(_addition(title: 'Bravo', key: 'b'));
      clock.advance(const Duration(minutes: 1));
      final third = await library.add(_addition(title: 'Charlie', key: 'c'));

      await library.updateStatus(first.manga.id, LibraryStatus.reading);
      await library.updateStatus(third.manga.id, LibraryStatus.reading);
      await library.setFavorite(second.manga.id, isFavorite: true);

      final reading = await library
          .watchLibrary(status: LibraryStatus.reading, sort: LibrarySort.title)
          .first;
      expect(reading.map((item) => item.manga.id), <String>[
        first.manga.id,
        third.manga.id,
      ]);

      final favourites = await library
          .watchLibrary(favoritesOnly: true, sort: LibrarySort.title)
          .first;
      expect(favourites.map((item) => item.manga.id), <String>[
        second.manga.id,
      ]);
    });
  });

  group('reorder', () {
    test('sets manual positions in the given order', () async {
      final first = await library.add(_addition(title: 'First', key: 'a'));
      clock.advance(const Duration(minutes: 1));
      final second = await library.add(_addition(title: 'Second', key: 'b'));
      clock.advance(const Duration(minutes: 1));
      final third = await library.add(_addition(title: 'Third', key: 'c'));

      await library.reorder(<String>[
        third.manga.id,
        first.manga.id,
        second.manga.id,
      ]);

      final ordered = await library
          .watchLibrary(sort: LibrarySort.manual)
          .first;
      expect(ordered.map((item) => item.manga.id), <String>[
        third.manga.id,
        first.manga.id,
        second.manga.id,
      ]);
      expect(ordered.map((item) => item.entry.sortOrder), <int>[0, 1, 2]);
    });

    test('an unknown id changes nothing', () async {
      final first = await library.add(_addition(title: 'First', key: 'a'));
      clock.advance(const Duration(minutes: 1));
      final second = await library.add(_addition(title: 'Second', key: 'b'));
      await library.setSortOrder(first.manga.id, 9);
      await library.setSortOrder(second.manga.id, 3);

      await expectLater(
        library.reorder(<String>[first.manga.id, 'missing', second.manga.id]),
        throwsA(isA<EntityNotFoundException>()),
      );

      expect((await library.find(first.manga.id))?.entry.sortOrder, 9);
      expect((await library.find(second.manga.id))?.entry.sortOrder, 3);
    });
  });

  group('remove', () {
    test('cascades through source records, chapters and entry', () async {
      final item = await library.add(
        _addition(
          chapters: const <ChapterDraft>[
            ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1'),
          ],
        ),
      );

      await library.remove(item.manga.id);

      expect(await db.select(db.manga).get(), isEmpty);
      expect(await db.select(db.mangaSources).get(), isEmpty);
      expect(await db.select(db.chapters).get(), isEmpty);
      expect(await db.select(db.libraryEntries).get(), isEmpty);
    });

    test('is idempotent', () async {
      await library.remove('missing');
    });
  });

  group('cover cleanup', () {
    test('remove deletes the cover when no title references it', () async {
      final directory = await Directory.systemTemp.createTemp('mori_covers_');
      addTearDown(() async {
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      });
      final cover = File(p.join(directory.path, 'solo.webp'))
        ..writeAsBytesSync(<int>[1, 2, 3]);

      final item = await library.add(_addition(coverPath: cover.path));
      expect(await cover.exists(), isTrue);

      await library.remove(item.manga.id);

      expect(await cover.exists(), isFalse);
    });

    test('remove keeps a cover shared with another title', () async {
      final directory = await Directory.systemTemp.createTemp('mori_covers_');
      addTearDown(() async {
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      });
      final cover = File(p.join(directory.path, 'shared.webp'))
        ..writeAsBytesSync(<int>[1, 2, 3]);

      final first = await library.add(
        _addition(title: 'First', key: 'a', coverPath: cover.path),
      );
      final second = await library.add(
        _addition(title: 'Second', key: 'b', coverPath: cover.path),
      );

      await library.remove(first.manga.id);
      expect(await cover.exists(), isTrue);

      await library.remove(second.manga.id);
      expect(await cover.exists(), isFalse);
    });

    test('remove ignores a missing cover file', () async {
      final directory = await Directory.systemTemp.createTemp('mori_covers_');
      addTearDown(() async {
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      });
      final missing = File(p.join(directory.path, 'gone.webp'));

      final item = await library.add(_addition(coverPath: missing.path));
      await library.remove(item.manga.id);

      expect(await library.find(item.manga.id), isNull);
    });
  });

  test('two consecutive library reads are value-equal', () async {
    final added = await library.add(
      _addition(
        chapters: <ChapterDraft>[
          ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1', number: 1),
        ],
      ),
    );

    final first = await library.watchLibrary().first;
    final second = await library.watchLibrary().first;

    expect(first, equals(second));
    expect(first, hasLength(1));
    expect(first.single, equals(added));
  });
}
