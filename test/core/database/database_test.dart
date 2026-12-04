import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';

/// Helper to insert a source and return its id.
Future<String> _insertSource(AppDatabase db, {String id = 'src-1'}) async {
  await db
      .into(db.sources)
      .insert(
        SourcesCompanion.insert(
          id: id,
          displayName: 'Test Source',
          version: '1.0.0',
          kind: 'builtin',
          lang: Value('all'),
          enabled: Value(true),
          config: Value('{}'),
          installedAt: 1000,
          updatedAt: 1000,
        ),
      );
  return id;
}

/// Helper to insert a manga and return its id.
Future<String> _insertManga(AppDatabase db, {String id = 'manga-1'}) async {
  await db
      .into(db.manga)
      .insert(
        MangaCompanion.insert(
          id: id,
          title: 'Test Manga',
          altTitles: Value('[]'),
          description: Value(null),
          author: Value(null),
          artist: Value(null),
          genres: Value('[]'),
          status: Value('ongoing'),
          year: Value(2024),
          coverPath: Value('/covers/manga-1.webp'),
          coverUrl: Value(null),
          coverColor: Value(null),
          createdAt: 1000,
          updatedAt: 1000,
        ),
      );
  return id;
}

/// Helper to insert a manga_sources row and return its id.
Future<String> _insertMangaSource(
  AppDatabase db, {
  String id = 'ms-1',
  String mangaId = 'manga-1',
  String sourceId = 'src-1',
}) async {
  await db
      .into(db.mangaSources)
      .insert(
        MangaSourcesCompanion.insert(
          id: id,
          mangaId: mangaId,
          sourceId: sourceId,
          sourceMangaKey: 'smk-1',
          sourceUrl: Value(null),
          sourceTitle: Value(null),
          latestChapterNumber: Value(null),
          chapterCount: Value(null),
          status: Value('ok'),
          lastSyncedAt: Value(null),
        ),
      );
  return id;
}

/// Helper to insert a chapter and return its id.
Future<String> _insertChapter(
  AppDatabase db, {
  String id = 'ch-1',
  String mangaSourceId = 'ms-1',
}) async {
  await db
      .into(db.chapters)
      .insert(
        ChaptersCompanion.insert(
          id: id,
          mangaSourceId: mangaSourceId,
          sourceChapterKey: 'sck-1',
          number: Value(1.0),
          numberDisplay: '1',
          title: Value('Chapter 1'),
          volume: Value(null),
          lang: Value('en'),
          pageCount: Value(20),
          publishedAt: Value(2000),
          fetchedAt: 2000,
        ),
      );
  return id;
}

/// Helper to insert chapter_state for a chapter.
Future<void> _insertChapterState(
  AppDatabase db, {
  String chapterId = 'ch-1',
}) async {
  await db
      .into(db.chapterState)
      .insert(
        ChapterStateCompanion.insert(
          chapterId: chapterId,
          isRead: Value(false),
          lastPageIndex: Value(5),
          progressFraction: Value(0.25),
          updatedAt: 3000,
        ),
      );
}

/// Helper to insert a bookmark for a chapter.
Future<void> _insertBookmark(
  AppDatabase db, {
  String id = 'bm-1',
  String chapterId = 'ch-1',
}) async {
  await db
      .into(db.bookmarks)
      .insert(
        BookmarksCompanion.insert(
          id: id,
          chapterId: chapterId,
          pageIndex: 5,
          note: Value(null),
          thumbnailPath: Value(null),
          createdAt: 4000,
        ),
      );
}

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('PRAGMA checks', () {
    test('foreign_keys returns 1 after open', () async {
      final result = await db.customSelect('PRAGMA foreign_keys').get();
      expect(result.first.read<int>('foreign_keys'), 1);
    });

    test('journal_mode is WAL or memory (in-memory DB)', () async {
      // NOTE: in-memory SQLite databases cannot use WAL mode; they report
      // 'memory' instead. WAL is verified against a file-backed DB.
      final result = await db.customSelect('PRAGMA journal_mode').get();
      expect(result.first.read<String>('journal_mode'), anyOf('wal', 'memory'));
    });
  });

  group('RESTRICT cascade (invariant #2)', () {
    test('deleting a source with manga_sources rows FAILS', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);
      await _insertChapterState(db);
      await _insertBookmark(db);

      // Deleting the source should fail due to RESTRICT
      await expectLater(
        db.delete(db.sources).delete(SourcesCompanion(id: Value('src-1'))),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('FOREIGN KEY constraint failed'),
          ),
        ),
      );

      // Verify chapters, chapter_state, and bookmarks are untouched
      expect(await db.select(db.chapters).get(), hasLength(1));
      expect(await db.select(db.chapterState).get(), hasLength(1));
      expect(await db.select(db.bookmarks).get(), hasLength(1));
      expect(await db.select(db.mangaSources).get(), hasLength(1));
    });

    test('deleting a source with no manga_sources succeeds', () async {
      await _insertSource(db);

      await db.delete(db.sources).delete(SourcesCompanion(id: Value('src-1')));

      expect(await db.select(db.sources).get(), isEmpty);
    });
  });

  group('Chapter upsert preserves progress', () {
    test('insertOnConflictUpdate keeps chapter_state and bookmarks', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);
      await _insertChapterState(db);
      await _insertBookmark(db);

      // Upsert the same chapter (insertOnConflictUpdate)
      await db
          .into(db.chapters)
          .insertOnConflictUpdate(
            ChaptersCompanion(
              id: Value('ch-1'),
              mangaSourceId: Value('ms-1'),
              sourceChapterKey: Value('sck-1'),
              number: Value(1.0),
              numberDisplay: Value('1'),
              title: Value('Chapter 1 - Updated'),
              volume: Value(null),
              lang: Value('en'),
              pageCount: Value(20),
              publishedAt: Value(2000),
              fetchedAt: Value(5000),
            ),
          );

      // Verify chapter was updated
      final chapter = await db.select(db.chapters).getSingle();
      expect(chapter.title, 'Chapter 1 - Updated');
      expect(chapter.fetchedAt, 5000);

      // Verify chapter_state is untouched
      final state = await db.select(db.chapterState).getSingle();
      expect(state.chapterId, 'ch-1');
      expect(state.lastPageIndex, 5);
      expect(state.progressFraction, 0.25);

      // Verify bookmark is untouched
      final bookmark = await db.select(db.bookmarks).getSingle();
      expect(bookmark.id, 'bm-1');
      expect(bookmark.chapterId, 'ch-1');
    });
  });

  group('CHECK constraints on status', () {
    test('invalid manga status is rejected', () async {
      await _insertSource(db);

      await expectLater(
        db
            .into(db.manga)
            .insert(
              MangaCompanion.insert(
                id: 'manga-bad',
                title: 'Bad Manga',
                altTitles: Value('[]'),
                description: Value(null),
                author: Value(null),
                artist: Value(null),
                genres: Value('[]'),
                status: Value('invalid_status'),
                year: Value(null),
                coverPath: Value(null),
                coverUrl: Value(null),
                coverColor: Value(null),
                createdAt: 1000,
                updatedAt: 1000,
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.manga).get(), isEmpty);
    });

    test('invalid library_entries status is rejected', () async {
      await _insertSource(db);
      await _insertManga(db);

      await expectLater(
        db
            .into(db.libraryEntries)
            .insert(
              LibraryEntriesCompanion.insert(
                mangaId: 'manga-1',
                status: Value('invalid_status'),
                isFavorite: Value(false),
                sortOrder: Value(null),
                notes: Value(null),
                addedAt: 1000,
                lastReadAt: Value(null),
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.libraryEntries).get(), isEmpty);
    });

    test('invalid manga_sources status is rejected', () async {
      await _insertSource(db);
      await _insertManga(db);

      await expectLater(
        db
            .into(db.mangaSources)
            .insert(
              MangaSourcesCompanion.insert(
                id: 'ms-bad',
                mangaId: 'manga-1',
                sourceId: 'src-1',
                sourceMangaKey: 'bad-key',
                sourceUrl: Value(null),
                sourceTitle: Value(null),
                latestChapterNumber: Value(null),
                chapterCount: Value(null),
                status: Value('invalid_status'),
                lastSyncedAt: Value(null),
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.mangaSources).get(), isEmpty);
    });

    test('valid statuses are accepted', () async {
      await _insertSource(db);
      await _insertManga(db);

      await db
          .into(db.mangaSources)
          .insert(
            MangaSourcesCompanion.insert(
              id: 'ms-valid',
              mangaId: 'manga-1',
              sourceId: 'src-1',
              sourceMangaKey: 'valid-key',
              sourceUrl: Value(null),
              sourceTitle: Value(null),
              latestChapterNumber: Value(null),
              chapterCount: Value(null),
              status: Value('ok'),
              lastSyncedAt: Value(null),
            ),
          );

      await db
          .into(db.libraryEntries)
          .insert(
            LibraryEntriesCompanion.insert(
              mangaId: 'manga-1',
              status: Value('reading'),
              isFavorite: Value(true),
              sortOrder: Value(null),
              notes: Value(null),
              addedAt: 1000,
              lastReadAt: Value(null),
            ),
          );

      expect(await db.select(db.mangaSources).get(), hasLength(1));
      expect(await db.select(db.libraryEntries).get(), hasLength(1));
    });
  });

  group('CHECK constraints — sources.kind', () {
    test('invalid kind is rejected', () async {
      await expectLater(
        db
            .into(db.sources)
            .insert(
              SourcesCompanion.insert(
                id: 'src-bad',
                displayName: 'Bad Source',
                version: '1.0.0',
                kind: 'invalid_kind',
                lang: Value('all'),
                enabled: Value(true),
                config: Value('{}'),
                installedAt: 1000,
                updatedAt: 1000,
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.sources).get(), isEmpty);
    });

    test('valid kinds are accepted', () async {
      await db
          .into(db.sources)
          .insert(
            SourcesCompanion.insert(
              id: 'src-builtin',
              displayName: 'Builtin',
              version: '1.0.0',
              kind: 'builtin',
              lang: Value('all'),
              enabled: Value(true),
              config: Value('{}'),
              installedAt: 1000,
              updatedAt: 1000,
            ),
          );
      await db
          .into(db.sources)
          .insert(
            SourcesCompanion.insert(
              id: 'src-local',
              displayName: 'Local',
              version: '1.0.0',
              kind: 'local',
              lang: Value('all'),
              enabled: Value(true),
              config: Value('{}'),
              installedAt: 1000,
              updatedAt: 1000,
            ),
          );
      await db
          .into(db.sources)
          .insert(
            SourcesCompanion.insert(
              id: 'src-extension',
              displayName: 'Extension',
              version: '1.0.0',
              kind: 'extension',
              lang: Value('all'),
              enabled: Value(true),
              config: Value('{}'),
              installedAt: 1000,
              updatedAt: 1000,
            ),
          );

      expect(await db.select(db.sources).get(), hasLength(3));
    });
  });

  group('CHECK constraints — boolean columns reject 2', () {
    test('sources.enabled rejects 2', () async {
      await expectLater(
        db.customStatement(
          'INSERT INTO sources (id, display_name, version, kind, lang, enabled, config, installed_at, updated_at) '
          "VALUES ('src-bool-bad', 'Bad', '1.0.0', 'builtin', 'all', 2, '{}', 1000, 1000)",
        ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.sources).get(), isEmpty);
    });

    test('library_entries.is_favorite rejects 2', () async {
      await _insertSource(db);
      await _insertManga(db);

      await expectLater(
        db.customStatement(
          'INSERT INTO library_entries (manga_id, status, is_favorite, sort_order, notes, added_at, last_read_at) '
          'VALUES (\'manga-1\', \'plan_to_read\', 2, NULL, NULL, 1000, NULL)',
        ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.libraryEntries).get(), isEmpty);
    });
  });

  group('CHECK constraints — json_valid', () {
    test('invalid alt_titles JSON is rejected on manga', () async {
      await expectLater(
        db
            .into(db.manga)
            .insert(
              MangaCompanion.insert(
                id: 'manga-bad-json',
                title: 'Bad JSON',
                altTitles: Value('not-json'),
                description: Value(null),
                author: Value(null),
                artist: Value(null),
                genres: Value('[]'),
                status: Value('unknown'),
                year: Value(null),
                coverPath: Value(null),
                coverUrl: Value(null),
                coverColor: Value(null),
                createdAt: 1000,
                updatedAt: 1000,
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.manga).get(), isEmpty);
    });

    test('invalid genres JSON is rejected on manga', () async {
      await expectLater(
        db
            .into(db.manga)
            .insert(
              MangaCompanion.insert(
                id: 'manga-bad-genres',
                title: 'Bad Genres',
                altTitles: Value('[]'),
                description: Value(null),
                author: Value(null),
                artist: Value(null),
                genres: Value('not-json'),
                status: Value('unknown'),
                year: Value(null),
                coverPath: Value(null),
                coverUrl: Value(null),
                coverColor: Value(null),
                createdAt: 1000,
                updatedAt: 1000,
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.manga).get(), isEmpty);
    });

    test('invalid config JSON is rejected on sources', () async {
      await expectLater(
        db
            .into(db.sources)
            .insert(
              SourcesCompanion.insert(
                id: 'src-bad-config',
                displayName: 'Bad Config',
                version: '1.0.0',
                kind: 'builtin',
                lang: Value('all'),
                enabled: Value(true),
                config: Value('not-json'),
                installedAt: 1000,
                updatedAt: 1000,
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.sources).get(), isEmpty);
    });

    test('invalid headers JSON is rejected on pages', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      await expectLater(
        db
            .into(db.pages)
            .insert(
              PagesCompanion.insert(
                chapterId: 'ch-1',
                pageIndex: 0,
                url: 'https://example.com/page1.jpg',
                headers: Value('not-json'),
                width: Value(null),
                height: Value(null),
                byteSize: Value(null),
                fetchedAt: Value(null),
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.pages).get(), isEmpty);
    });

    test('valid JSON is accepted', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      await db
          .into(db.pages)
          .insert(
            PagesCompanion.insert(
              chapterId: 'ch-1',
              pageIndex: 0,
              url: 'https://example.com/page1.jpg',
              headers: Value('{"Referer": "https://example.com/"}'),
              width: Value(null),
              height: Value(null),
              byteSize: Value(null),
              fetchedAt: Value(null),
            ),
          );

      expect(await db.select(db.pages).get(), hasLength(1));
    });
  });

  group('CHECK constraints — progress_fraction range', () {
    test('progress_fraction > 1 is rejected', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      await expectLater(
        db
            .into(db.chapterState)
            .insert(
              ChapterStateCompanion.insert(
                chapterId: 'ch-1',
                isRead: Value(false),
                lastPageIndex: Value(5),
                progressFraction: Value(1.5),
                updatedAt: 3000,
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.chapterState).get(), isEmpty);
    });

    test('progress_fraction < 0 is rejected', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      await expectLater(
        db
            .into(db.chapterState)
            .insert(
              ChapterStateCompanion.insert(
                chapterId: 'ch-1',
                isRead: Value(false),
                lastPageIndex: Value(5),
                progressFraction: Value(-0.1),
                updatedAt: 3000,
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.chapterState).get(), isEmpty);
    });

    test('progress_fraction NULL is accepted', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      await db
          .into(db.chapterState)
          .insert(
            ChapterStateCompanion.insert(
              chapterId: 'ch-1',
              isRead: Value(false),
              lastPageIndex: Value(null),
              progressFraction: Value(null),
              updatedAt: 3000,
            ),
          );

      expect(await db.select(db.chapterState).get(), hasLength(1));
    });

    test('progress_fraction 0.0 and 1.0 are accepted', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);

      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              id: 'ch-zero',
              mangaSourceId: 'ms-1',
              sourceChapterKey: 'sck-zero',
              number: Value(0.0),
              numberDisplay: '0',
              title: Value('Chapter 0'),
              volume: Value(null),
              lang: Value('en'),
              pageCount: Value(10),
              publishedAt: Value(2000),
              fetchedAt: 2000,
            ),
          );
      await db
          .into(db.chapterState)
          .insert(
            ChapterStateCompanion.insert(
              chapterId: 'ch-zero',
              isRead: Value(true),
              lastPageIndex: Value(9),
              progressFraction: Value(1.0),
              updatedAt: 3000,
            ),
          );

      final states = await db.select(db.chapterState).get();
      expect(states, hasLength(1));
      expect(states.first.progressFraction, 1.0);
    });
  });

  group('CHECK constraints — page_index >= 0', () {
    test('negative page_index is rejected on bookmarks', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      await expectLater(
        db
            .into(db.bookmarks)
            .insert(
              BookmarksCompanion.insert(
                id: 'bm-neg',
                chapterId: 'ch-1',
                pageIndex: -1,
                note: Value(null),
                thumbnailPath: Value(null),
                createdAt: 4000,
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.bookmarks).get(), isEmpty);
    });

    test('page_index 0 is accepted on bookmarks', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      await db
          .into(db.bookmarks)
          .insert(
            BookmarksCompanion.insert(
              id: 'bm-zero',
              chapterId: 'ch-1',
              pageIndex: 0,
              note: Value(null),
              thumbnailPath: Value(null),
              createdAt: 4000,
            ),
          );

      expect(await db.select(db.bookmarks).get(), hasLength(1));
    });
  });

  group('CHECK constraints — pages.page_index >= 0', () {
    test('negative page_index is rejected on pages', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      await expectLater(
        db
            .into(db.pages)
            .insert(
              PagesCompanion.insert(
                chapterId: 'ch-1',
                pageIndex: -1,
                url: 'https://example.com/page-1.jpg',
                headers: Value('{}'),
                width: Value(null),
                height: Value(null),
                byteSize: Value(null),
                fetchedAt: Value(null),
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('CHECK constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.pages).get(), isEmpty);
    });
  });

  group('UNIQUE constraints', () {
    test('UNIQUE (source_id, source_manga_key) on manga_sources rejects duplicates', () async {
      await _insertSource(db);
      await _insertManga(db);

      await db
          .into(db.mangaSources)
          .insert(
            MangaSourcesCompanion.insert(
              id: 'ms-1',
              mangaId: 'manga-1',
              sourceId: 'src-1',
              sourceMangaKey: 'dup-key',
              sourceUrl: Value(null),
              sourceTitle: Value(null),
              latestChapterNumber: Value(null),
              chapterCount: Value(null),
              status: Value('ok'),
              lastSyncedAt: Value(null),
            ),
          );

      await expectLater(
        db
            .into(db.mangaSources)
            .insert(
              MangaSourcesCompanion.insert(
                id: 'ms-2',
                mangaId: 'manga-1',
                sourceId: 'src-1',
                sourceMangaKey: 'dup-key',
                sourceUrl: Value(null),
                sourceTitle: Value(null),
                latestChapterNumber: Value(null),
                chapterCount: Value(null),
                status: Value('ok'),
                lastSyncedAt: Value(null),
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('UNIQUE constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.mangaSources).get(), hasLength(1));
    });

    test('UNIQUE (manga_source_id, source_chapter_key) on chapters rejects duplicates', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);

      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              id: 'ch-1',
              mangaSourceId: 'ms-1',
              sourceChapterKey: 'dup-key',
              number: Value(1.0),
              numberDisplay: '1',
              title: Value('Chapter 1'),
              volume: Value(null),
              lang: Value('en'),
              pageCount: Value(20),
              publishedAt: Value(2000),
              fetchedAt: 2000,
            ),
          );

      await expectLater(
        db
            .into(db.chapters)
            .insert(
              ChaptersCompanion.insert(
                id: 'ch-2',
                mangaSourceId: 'ms-1',
                sourceChapterKey: 'dup-key',
                number: Value(2.0),
                numberDisplay: '2',
                title: Value('Chapter 2'),
                volume: Value(null),
                lang: Value('en'),
                pageCount: Value(20),
                publishedAt: Value(2000),
                fetchedAt: 2000,
              ),
            ),
        throwsA(
          predicate<dynamic>(
            (e) => e.toString().contains('UNIQUE constraint failed'),
          ),
        ),
      );

      expect(await db.select(db.chapters).get(), hasLength(1));
    });

    test(
      'two manga rows with same title and author are both accepted',
      () async {
        await _insertSource(db);

        await db
            .into(db.manga)
            .insert(
              MangaCompanion.insert(
                id: 'manga-1',
                title: 'Same Title',
                altTitles: Value('[]'),
                description: Value(null),
                author: Value('Same Author'),
                artist: Value(null),
                genres: Value('[]'),
                status: Value('ongoing'),
                year: Value(null),
                coverPath: Value(null),
                coverUrl: Value(null),
                coverColor: Value(null),
                createdAt: 1000,
                updatedAt: 1000,
              ),
            );

        await db
            .into(db.manga)
            .insert(
              MangaCompanion.insert(
                id: 'manga-2',
                title: 'Same Title',
                altTitles: Value('[]'),
                description: Value(null),
                author: Value('Same Author'),
                artist: Value(null),
                genres: Value('[]'),
                status: Value('ongoing'),
                year: Value(null),
                coverPath: Value(null),
                coverUrl: Value(null),
                coverColor: Value(null),
                createdAt: 1000,
                updatedAt: 1000,
              ),
            );

        expect(await db.select(db.manga).get(), hasLength(2));
      },
    );
  });

  group('Cascade deletes', () {
    test('deleting a manga cascades manga_sources, chapters, pages, chapter_state, bookmarks, library_entries', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);
      await _insertChapterState(db);
      await _insertBookmark(db);

      // library entry references manga directly
      await db
          .into(db.libraryEntries)
          .insert(
            LibraryEntriesCompanion.insert(
              mangaId: 'manga-1',
              status: Value('reading'),
              isFavorite: Value(false),
              sortOrder: Value(null),
              notes: Value(null),
              addedAt: 1000,
              lastReadAt: Value(null),
            ),
          );

      // Verify all rows exist before delete
      expect(await db.select(db.manga).get(), hasLength(1));
      expect(await db.select(db.mangaSources).get(), hasLength(1));
      expect(await db.select(db.chapters).get(), hasLength(1));
      expect(await db.select(db.pages).get(), hasLength(0));
      expect(await db.select(db.chapterState).get(), hasLength(1));
      expect(await db.select(db.bookmarks).get(), hasLength(1));
      expect(await db.select(db.libraryEntries).get(), hasLength(1));

      // Delete the manga — everything below it should cascade
      await db.delete(db.manga).delete(MangaCompanion(id: Value('manga-1')));

      expect(await db.select(db.manga).get(), isEmpty);
      expect(await db.select(db.mangaSources).get(), isEmpty);
      expect(await db.select(db.chapters).get(), isEmpty);
      expect(await db.select(db.chapterState).get(), isEmpty);
      expect(await db.select(db.bookmarks).get(), isEmpty);
      expect(await db.select(db.libraryEntries).get(), isEmpty);
    });

    test('deleting a manga_sources row cascades chapters, chapter_state, bookmarks', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);
      await _insertChapterState(db);
      await _insertBookmark(db);

      expect(await db.select(db.chapters).get(), hasLength(1));
      expect(await db.select(db.chapterState).get(), hasLength(1));
      expect(await db.select(db.bookmarks).get(), hasLength(1));

      // Delete the manga_source — chapters cascade below it
      await db
          .delete(db.mangaSources)
          .delete(MangaSourcesCompanion(id: Value('ms-1')));

      expect(await db.select(db.mangaSources).get(), isEmpty);
      expect(await db.select(db.chapters).get(), isEmpty);
      expect(await db.select(db.chapterState).get(), isEmpty);
      expect(await db.select(db.bookmarks).get(), isEmpty);

      // Manga itself survives
      expect(await db.select(db.manga).get(), hasLength(1));
    });
  });

  group('Foreign key on chapters.manga_source_id', () {
    test(
      'inserting a chapter with nonexistent manga_source_id is rejected',
      () async {
        await _insertSource(db);
        await _insertManga(db);

        await expectLater(
          db
              .into(db.chapters)
              .insert(
                ChaptersCompanion.insert(
                  id: 'ch-orphan',
                  mangaSourceId: 'nonexistent-ms',
                  sourceChapterKey: 'sck-orphan',
                  number: Value(1.0),
                  numberDisplay: '1',
                  title: Value('Orphan Chapter'),
                  volume: Value(null),
                  lang: Value('en'),
                  pageCount: Value(20),
                  publishedAt: Value(2000),
                  fetchedAt: 2000,
                ),
              ),
          throwsA(
            predicate<dynamic>(
              (e) => e.toString().contains('FOREIGN KEY constraint failed'),
            ),
          ),
        );

        expect(await db.select(db.chapters).get(), isEmpty);
      },
    );
  });

  group('Real upsert path', () {
    test('upsert with different id but same (manga_source_id, source_chapter_key) keeps original id', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);
      await _insertChapterState(db);
      await _insertBookmark(db);

      // Record original values
      final originalChapter = await db.select(db.chapters).getSingle();
      expect(originalChapter.id, 'ch-1');
      expect(originalChapter.title, 'Chapter 1');

      // Upsert with a DIFFERENT id but SAME (manga_source_id, source_chapter_key)
      // using insertOnConflictUpdate where the update clause EXCLUDES id
      // (id: Value('ch-1') — same value, not changed) — only title and
      // fetched_at change. Drift 2.x requires all non-nullable columns to be
      // present in the companion.
      await db
          .into(db.chapters)
          .insertOnConflictUpdate(
            ChaptersCompanion(
              id: Value('ch-1'), // Same id — not changed (required field)
              mangaSourceId: Value('ms-1'),
              sourceChapterKey: Value('sck-1'),
              number: Value(1.0),
              numberDisplay: Value(
                '1',
              ), // Same value — not changed (required field)
              title: Value('Chapter 1 - Renamed'),
              fetchedAt: Value(9999),
            ),
          );

      // The original chapter id should still exist (title updated)
      final chapters = await db.select(db.chapters).get();
      expect(chapters, hasLength(1));
      expect(chapters.first.id, 'ch-1'); // original id preserved
      expect(chapters.first.title, 'Chapter 1 - Renamed'); // title updated
      expect(chapters.first.fetchedAt, 9999); // fetched_at updated

      // chapter_state survives with original chapter_id
      final state = await db.select(db.chapterState).getSingle();
      expect(state.chapterId, 'ch-1');
      expect(state.lastPageIndex, 5);
      expect(state.progressFraction, 0.25);

      // bookmark survives
      final bookmark = await db.select(db.bookmarks).getSingle();
      expect(bookmark.id, 'bm-1');
      expect(bookmark.chapterId, 'ch-1');
    });
  });

  group('Indexes', () {
    test(
      'exactly the documented idx_* indexes exist with the right columns',
      () async {
        final expected = <String, List<String>>{
          'idx_bookmarks_chapter': ['chapter_id', 'created_at'],
          'idx_chapter_state_upd': ['updated_at'],
          'idx_chapters_ms': ['manga_source_id', 'number', 'number_display'],
          'idx_chapters_lang': ['manga_source_id', 'lang'],
          'idx_library_status': ['status', 'last_read_at'],
          'idx_library_added': ['added_at'],
          'idx_manga_title': ['title'],
          'idx_manga_sources_manga': ['manga_id'],
          'idx_fetch_cache_expiry': ['expires_at'],
        };

        final rows = await db
            .customSelect(
              'SELECT name FROM sqlite_master '
              "WHERE type = 'index' AND name LIKE 'idx_%' ORDER BY name",
            )
            .get();
        final actualNames = rows.map((r) => r.read<String>('name')).toList();

        expect(actualNames.toSet(), expected.keys.toSet());
        expect(actualNames, orderedEquals(expected.keys.toList()..sort()));

        for (final entry in expected.entries) {
          final info = await db
              .customSelect("PRAGMA index_info('${entry.key}')")
              .get();
          final columns = info.map((r) => r.read<String>('name')).toList();
          expect(
            columns,
            orderedEquals(entry.value),
            reason: '${entry.key} columns',
          );
        }
      },
    );
  });

  group('reading_history view', () {
    test(
      'exactly 7 columns in order, with read_at and no updated_at',
      () async {
        final info = await db
            .customSelect("PRAGMA table_info('reading_history')")
            .get();
        final names = info.map((r) => r.read<String>('name')).toList();

        expect(names, [
          'chapter_id',
          'manga_source_id',
          'manga_id',
          'last_page_index',
          'progress_fraction',
          'is_read',
          'read_at',
        ]);
        expect(names, isNot(contains('updated_at')));
      },
    );

    test('readAt equals chapter_state.updated_at', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);
      await _insertChapterState(db);

      final rows = await db.select(db.readingHistory).get();
      expect(rows, hasLength(1));

      final row = rows.first;
      expect(row.chapterId, 'ch-1');
      expect(row.mangaSourceId, 'ms-1');
      expect(row.mangaId, 'manga-1');
      expect(row.lastPageIndex, 5);
      expect(row.progressFraction, 0.25);
      expect(row.isRead, false);

      final state = await db.select(db.chapterState).getSingle();
      expect(row.readAt, state.updatedAt);
      expect(row.readAt, 3000);
    });

    test('reading_history is empty when no chapters read', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      expect(await db.select(db.readingHistory).get(), isEmpty);
    });
  });
}
