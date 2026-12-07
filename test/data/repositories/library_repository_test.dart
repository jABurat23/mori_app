import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/enums/manga_status.dart';
import 'package:mori/domain/exceptions/entity_not_found_exception.dart';
import 'package:mori/domain/exceptions/library_entry_exists_exception.dart';

import '../../support/repository_support.dart';

LibraryAddition _addition({
  String title = 'Solo Leveling',
  String sourceId = 'local',
  String key = 'solo-leveling',
  String? author = 'Chugong',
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
  coverPath: '/covers/solo.webp',
  sourceUrl: 'https://example.test/solo',
  sourceTitle: 'Solo Leveling (source title)',
  chapters: chapters,
);

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late DriftLibraryRepository library;
  late DriftSourceRepository sources;

  setUp(() async {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));
    library = DriftLibraryRepository(
      db,
      ids: SequentialIdGenerator(),
      clock: clock,
    );
    sources = DriftSourceRepository(db);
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

    test('watchLibrary puts the most recently read title first', () async {
      final first = await library.add(_addition(title: 'First', key: 'a'));
      clock.advance(const Duration(minutes: 1));
      final second = await library.add(_addition(title: 'Second', key: 'b'));

      clock.advance(const Duration(minutes: 10));
      await library.recordRead(first.manga.id, clock.now());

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
}
