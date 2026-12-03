import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';

/// Helper to insert a source and return its id.
Future<String> _insertSource(AppDatabase db, {String id = 'src-1'}) async {
  await db.into(db.sources).insert(
    SourcesCompanion.insert(
      id: id,
      displayName: 'Test Source',
      version: '1.0.0',
      kind: 'builtin',
      lang: Value('all'),
      enabled: Value(1),
      config: Value('{}'),
      installedAt: 1000,
      updatedAt: 1000,
    ),
  );
  return id;
}

/// Helper to insert a manga and return its id.
Future<String> _insertManga(AppDatabase db, {String id = 'manga-1'}) async {
  await db.into(db.manga).insert(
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
Future<String> _insertMangaSource(AppDatabase db,
    {String id = 'ms-1', String mangaId = 'manga-1', String sourceId = 'src-1'}) async {
  await db.into(db.mangaSources).insert(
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
Future<String> _insertChapter(AppDatabase db,
    {String id = 'ch-1', String mangaSourceId = 'ms-1'}) async {
  await db.into(db.chapters).insert(
    ChaptersCompanion.insert(
      id: id,
      mangaSourceId: mangaSourceId,
      sourceChapterKey: 'sck-1',
      number: Value(null),
      numberDisplay: '1',
      title: Value(null),
      volume: Value(null),
      lang: Value(null),
      pageCount: Value(null),
      publishedAt: Value(null),
      fetchedAt: Value(2000),
    ),
  );
  return id;
}

/// Helper to insert chapter_state for a chapter.
Future<void> _insertChapterState(AppDatabase db,
    {String chapterId = 'ch-1'}) async {
  await db.into(db.chapterState).insert(
    ChapterStateCompanion.insert(
      chapterId: chapterId,
      isRead: Value(0),
      isCompleted: Value(0),
      lastPageIndex: Value(5),
      progressFraction: Value(0.25),
      updatedAt: 3000,
    ),
  );
}

/// Helper to insert a bookmark for a chapter.
Future<void> _insertBookmark(AppDatabase db,
    {String id = 'bm-1', String mangaId = 'manga-1', String chapterId = 'ch-1'}) async {
  await db.into(db.bookmarks).insert(
    BookmarksCompanion.insert(
      id: id,
      mangaId: mangaId,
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
      final result = await db.customSelect(
        'PRAGMA foreign_keys',
      ).get();
      expect(result.first.read<int>('foreign_keys'), 1);
    });

    test('journal_mode is WAL or memory (in-memory DB)', () async {
      final result = await db.customSelect(
        'PRAGMA journal_mode',
      ).get();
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
      expect(
        () async => await db.delete(db.sources).delete(SourcesCompanion(
          id: Value('src-1'),
        )),
        throwsA(isA<SqliteException>()),
      );

      // Verify chapters, chapter_state, and bookmarks are untouched
      final chapters = await db.select(db.chapters).get();
      expect(chapters, hasLength(1));

      final chapterStates = await db.select(db.chapterState).get();
      expect(chapterStates, hasLength(1));

      final bookmarks = await db.select(db.bookmarks).get();
      expect(bookmarks, hasLength(1));

      // Verify manga_sources still exists too
      final mangaSources = await db.select(db.mangaSources).get();
      expect(mangaSources, hasLength(1));
    });

    test('deleting a source with no manga_sources succeeds', () async {
      await _insertSource(db);

      await db.delete(db.sources).delete(SourcesCompanion(
        id: Value('src-1'),
      ));

      final sources = await db.select(db.sources).get();
      expect(sources, isEmpty);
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
      await db.into(db.chapters).insertOnConflictUpdate(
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
      expect(bookmark.mangaId, 'manga-1');
      expect(bookmark.chapterId, 'ch-1');
    });
  });

  group('CHECK constraints on status', () {
    test('invalid manga status is rejected', () async {
      await _insertSource(db);

      expect(
        () async => await db.into(db.manga).insert(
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
        throwsA(isA<SqliteException>()),
      );

      // Verify no manga was inserted
      final mangas = await db.select(db.manga).get();
      expect(mangas, isEmpty);
    });

    test('invalid library_entries status is rejected', () async {
      await _insertSource(db);
      await _insertManga(db);

      expect(
        () async => await db.into(db.libraryEntries).insert(
          LibraryEntriesCompanion.insert(
            mangaId: 'manga-1',
            status: Value('invalid_status'),
            isFavorite: Value(0),
            sortOrder: Value(null),
            notes: Value(null),
            addedAt: 1000,
            lastReadAt: Value(null),
          ),
        ),
        throwsA(isA<SqliteException>()),
      );

      final entries = await db.select(db.libraryEntries).get();
      expect(entries, isEmpty);
    });

    test('invalid manga_sources status is rejected', () async {
      await _insertSource(db);
      await _insertManga(db);

      expect(
        () async => await db.into(db.mangaSources).insert(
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
        throwsA(isA<SqliteException>()),
      );

      final mangaSources = await db.select(db.mangaSources).get();
      expect(mangaSources, isEmpty);
    });

    test('valid statuses are accepted', () async {
      await _insertSource(db);
      await _insertManga(db);

      await db.into(db.mangaSources).insert(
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

      await db.into(db.libraryEntries).insert(
        LibraryEntriesCompanion.insert(
          mangaId: 'manga-1',
          status: Value('reading'),
          isFavorite: Value(1),
          sortOrder: Value(null),
          notes: Value(null),
          addedAt: 1000,
          lastReadAt: Value(null),
        ),
      );

      final ms = await db.select(db.mangaSources).get();
      expect(ms, hasLength(1));

      final le = await db.select(db.libraryEntries).get();
      expect(le, hasLength(1));
    });
  });

  group('CHECK constraints — sources.kind', () {
    test('invalid kind is rejected', () async {
      expect(
        () async => await db.into(db.sources).insert(
          SourcesCompanion.insert(
            id: 'src-bad',
            displayName: 'Bad Source',
            version: '1.0.0',
            kind: 'invalid_kind',
            lang: Value('all'),
            enabled: Value(1),
            config: Value('{}'),
            installedAt: 1000,
            updatedAt: 1000,
          ),
        ),
        throwsA(isA<SqliteException>()),
      );

      final sources = await db.select(db.sources).get();
      expect(sources, isEmpty);
    });

    test('valid kinds are accepted', () async {
      await db.into(db.sources).insert(
        SourcesCompanion.insert(
          id: 'src-builtin',
          displayName: 'Builtin',
          version: '1.0.0',
          kind: 'builtin',
          lang: Value('all'),
          enabled: Value(1),
          config: Value('{}'),
          installedAt: 1000,
          updatedAt: 1000,
        ),
      );
      await db.into(db.sources).insert(
        SourcesCompanion.insert(
          id: 'src-local',
          displayName: 'Local',
          version: '1.0.0',
          kind: 'local',
          lang: Value('all'),
          enabled: Value(1),
          config: Value('{}'),
          installedAt: 1000,
          updatedAt: 1000,
        ),
      );
      await db.into(db.sources).insert(
        SourcesCompanion.insert(
          id: 'src-extension',
          displayName: 'Extension',
          version: '1.0.0',
          kind: 'extension',
          lang: Value('all'),
          enabled: Value(1),
          config: Value('{}'),
          installedAt: 1000,
          updatedAt: 1000,
        ),
      );

      final sources = await db.select(db.sources).get();
      expect(sources, hasLength(3));
    });
  });

  group('CHECK constraints — json_valid', () {
    test('invalid alt_titles JSON is rejected on manga', () async {
      expect(
        () async => await db.into(db.manga).insert(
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
        throwsA(isA<SqliteException>()),
      );

      final mangas = await db.select(db.manga).get();
      expect(mangas, isEmpty);
    });

    test('invalid genres JSON is rejected on manga', () async {
      expect(
        () async => await db.into(db.manga).insert(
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
        throwsA(isA<SqliteException>()),
      );

      final mangas = await db.select(db.manga).get();
      expect(mangas, isEmpty);
    });

    test('invalid config JSON is rejected on sources', () async {
      expect(
        () async => await db.into(db.sources).insert(
          SourcesCompanion.insert(
            id: 'src-bad-config',
            displayName: 'Bad Config',
            version: '1.0.0',
            kind: 'builtin',
            lang: Value('all'),
            enabled: Value(1),
            config: Value('not-json'),
            installedAt: 1000,
            updatedAt: 1000,
          ),
        ),
        throwsA(isA<SqliteException>()),
      );

      final sources = await db.select(db.sources).get();
      expect(sources, isEmpty);
    });

    test('invalid headers JSON is rejected on pages', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      expect(
        () async => await db.into(db.pages).insert(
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
        throwsA(isA<SqliteException>()),
      );

      final pages = await db.select(db.pages).get();
      expect(pages, isEmpty);
    });

    test('valid JSON is accepted', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      await db.into(db.pages).insert(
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

      final pages = await db.select(db.pages).get();
      expect(pages, hasLength(1));
    });
  });

  group('CHECK constraints — progress_fraction range', () {
    test('progress_fraction > 1 is rejected', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      expect(
        () async => await db.into(db.chapterState).insert(
          ChapterStateCompanion.insert(
            chapterId: 'ch-1',
            isRead: Value(0),
            isCompleted: Value(0),
            lastPageIndex: Value(null),
            progressFraction: Value(1.5),
            updatedAt: 3000,
          ),
        ),
        throwsA(isA<SqliteException>()),
      );

      final states = await db.select(db.chapterState).get();
      expect(states, isEmpty);
    });

    test('progress_fraction < 0 is rejected', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      expect(
        () async => await db.into(db.chapterState).insert(
          ChapterStateCompanion.insert(
            chapterId: 'ch-1',
            isRead: Value(0),
            isCompleted: Value(0),
            lastPageIndex: Value(null),
            progressFraction: Value(-0.1),
            updatedAt: 3000,
          ),
        ),
        throwsA(isA<SqliteException>()),
      );

      final states = await db.select(db.chapterState).get();
      expect(states, isEmpty);
    });

    test('progress_fraction NULL is accepted', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);
      await _insertChapter(db);

      await db.into(db.chapterState).insert(
        ChapterStateCompanion.insert(
          chapterId: 'ch-1',
          isRead: Value(0),
          isCompleted: Value(0),
          lastPageIndex: Value(null),
          progressFraction: Value(null),
          updatedAt: 3000,
        ),
      );

      final states = await db.select(db.chapterState).get();
      expect(states, hasLength(1));
    });

    test('progress_fraction 0.0 and 1.0 are accepted', () async {
      await _insertSource(db);
      await _insertManga(db);
      await _insertMangaSource(db);

      await db.into(db.chapters).insert(
        ChaptersCompanion.insert(
          id: 'ch-zero',
          mangaSourceId: 'ms-1',
          sourceChapterKey: 'sck-zero',
          number: Value(null),
          numberDisplay: '0',
          title: Value(null),
          volume: Value(null),
          lang: Value(null),
          pageCount: Value(null),
          publishedAt: Value(null),
          fetchedAt: Value(2000),
        ),
      );
      await db.into(db.chapterState).insert(
        ChapterStateCompanion.insert(
          chapterId: 'ch-zero',
          isRead: Value(1),
          isCompleted: Value(1),
          lastPageIndex: Value(null),
          progressFraction: Value(1.0),
          updatedAt: 3000,
        ),
      );

      final states = await db.select(db.chapterState).get();
      expect(states, hasLength(1));
      expect(states.first.progressFraction, 1.0);
    });
  });
}
