import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_chapter_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/entities/reader_page.dart';
import 'package:mori/domain/entities/source.dart';
import 'package:mori/domain/enums/source_kind.dart';
import 'package:mori/domain/exceptions/entity_not_found_exception.dart';
import 'package:mori/domain/value_objects/page_cache_status.dart';

import '../../support/repository_support.dart';

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late DriftSourceRepository sources;
  late DriftLibraryRepository library;
  late DriftChapterRepository chapters;
  var sequence = 0;

  setUp(() async {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 10, 9));
    sources = DriftSourceRepository(db, clock: clock);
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
    sequence = 0;
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> addChapter({
    required String sourceId,
    int pageCount = 2,
  }) async {
    sequence += 1;
    final item = await library.add(
      LibraryAddition(
        title: 'Title $sequence',
        sourceId: sourceId,
        sourceMangaKey: 'key-$sequence',
        chapters: <ChapterDraft>[
          ChapterDraft(
            sourceChapterKey: 'c1',
            numberDisplay: '1',
            number: 1,
            pageCount: pageCount,
          ),
        ],
      ),
    );
    final link = (await (db.select(
      db.mangaSources,
    )..where((t) => t.mangaId.equals(item.manga.id))).getSingle());
    return (await (db.select(
      db.chapters,
    )..where((t) => t.mangaSourceId.equals(link.id))).getSingle()).id;
  }

  Future<void> storePages(String chapterId, int count) async {
    await chapters.replacePages(chapterId, <ReaderPage>[
      for (var index = 0; index < count; index++)
        ReaderPage(
          chapterId: chapterId,
          pageIndex: index,
          url: 'https://example.test/$chapterId/$index.jpg',
          fetchedAt: clock.now(),
        ),
    ]);
  }

  test('a fresh page list stays fresh until the default 15 minutes', () async {
    final id = await addChapter(sourceId: 'mangadex');
    await storePages(id, 2);

    clock.advance(const Duration(minutes: 14));
    expect(await chapters.pageCacheStatus(id), PageCacheStatus.fresh);

    clock.advance(const Duration(minutes: 1));
    expect(await chapters.pageCacheStatus(id), PageCacheStatus.stale);
  });

  test('a source config overrides the ttl', () async {
    await sources.upsert(
      Source(
        id: 'mangadex',
        displayName: 'MangaDex',
        version: '1.0.0',
        kind: SourceKind.builtin,
        config: const <String, Object?>{'pageUrlTtlMinutes': 1},
        installedAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
    final id = await addChapter(sourceId: 'mangadex');
    await storePages(id, 2);

    clock.advance(const Duration(seconds: 59));
    expect(await chapters.pageCacheStatus(id), PageCacheStatus.fresh);

    clock.advance(const Duration(seconds: 1));
    expect(await chapters.pageCacheStatus(id), PageCacheStatus.stale);
  });

  test('local files never age out', () async {
    final id = await addChapter(sourceId: 'local');
    await storePages(id, 2);

    clock.advance(const Duration(days: 30));

    expect(await chapters.pageCacheStatus(id), PageCacheStatus.fresh);
  });

  test('a chapter fetched after its pages is stale', () async {
    final id = await addChapter(sourceId: 'mangadex');
    await storePages(id, 2);

    await (db.update(db.chapters)..where((t) => t.id.equals(id))).write(
      ChaptersCompanion(
        fetchedAt: Value(
          clock.now().add(const Duration(minutes: 1)).millisecondsSinceEpoch,
        ),
      ),
    );

    expect(await chapters.pageCacheStatus(id), PageCacheStatus.stale);
  });

  test('a page count mismatch is stale even for local files', () async {
    final id = await addChapter(sourceId: 'local', pageCount: 3);
    await storePages(id, 2);

    expect(await chapters.pageCacheStatus(id), PageCacheStatus.stale);
  });

  test('an unknown chapter throws', () async {
    await expectLater(
      chapters.pageCacheStatus('nope'),
      throwsA(isA<EntityNotFoundException>()),
    );
  });

  test('invalid config JSON falls back to the default ttl', () async {
    final id = await addChapter(sourceId: 'mangadex');
    await storePages(id, 2);

    // The schema's CHECK makes invalid JSON unreachable through the repository;
    // bypass it to prove the reader path degrades instead of throwing.
    await db.customStatement('PRAGMA ignore_check_constraints = ON;');
    await (db.update(db.sources)..where((t) => t.id.equals('mangadex'))).write(
      const SourcesCompanion(config: Value('{not json')),
    );
    await db.customStatement('PRAGMA ignore_check_constraints = OFF;');

    clock.advance(const Duration(minutes: 14));
    expect(await chapters.pageCacheStatus(id), PageCacheStatus.fresh);

    clock.advance(const Duration(minutes: 1));
    expect(await chapters.pageCacheStatus(id), PageCacheStatus.stale);
  });
}
