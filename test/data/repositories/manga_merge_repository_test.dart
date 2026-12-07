import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_chapter_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_manga_merge_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/enums/source_kind.dart';
import 'package:mori/domain/exceptions/entity_not_found_exception.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';

import '../../support/repository_support.dart';

LibraryAddition _addition({
  required String sourceId,
  required String sourceMangaKey,
  String title = 'Solo Leveling',
  String author = 'Chugong',
  List<ChapterDraft> chapters = const <ChapterDraft>[],
}) => LibraryAddition(
  title: title,
  sourceId: sourceId,
  sourceMangaKey: sourceMangaKey,
  author: author,
  chapters: chapters,
);

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late DriftLibraryRepository library;
  late DriftChapterRepository chapters;
  late DriftMangaMergeRepository merge;

  setUp(() async {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));

    final sources = DriftSourceRepository(db);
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
    merge = DriftMangaMergeRepository(db, clock: clock);
  });

  tearDown(() async {
    await db.close();
  });

  group('findDuplicateGroups', () {
    test('groups titles with the same normalised title and author', () async {
      await library.add(
        _addition(sourceId: 'local', sourceMangaKey: 'solo-local'),
      );
      clock.advance(const Duration(minutes: 1));
      await library.add(
        _addition(sourceId: 'mangadex', sourceMangaKey: 'solo-md'),
      );
      clock.advance(const Duration(minutes: 1));
      await library.add(
        _addition(
          sourceId: 'local',
          sourceMangaKey: 'other',
          title: 'Other',
          author: 'Someone',
        ),
      );

      final groups = await merge.findDuplicateGroups();

      expect(groups, hasLength(1));
      expect(groups.single, hasLength(2));
      expect(
        groups.single.map((manga) => manga.id).toSet(),
        hasLength(2),
        reason: 'both titles still exist before the merge',
      );
      expect(groups.single.first.title, 'Solo Leveling');
    });

    test('is empty when no titles match', () async {
      await library.add(
        _addition(sourceId: 'local', sourceMangaKey: 'a', title: 'A'),
      );
      await library.add(
        _addition(sourceId: 'local', sourceMangaKey: 'b', title: 'B'),
      );

      expect(await merge.findDuplicateGroups(), isEmpty);
    });
  });

  group('merge', () {
    test(
      'moves source records and keeps chapters, progress and entry',
      () async {
        final keep = await library.add(
          _addition(
            sourceId: 'local',
            sourceMangaKey: 'solo-local',
            chapters: const <ChapterDraft>[
              ChapterDraft(sourceChapterKey: 'l1', numberDisplay: '1'),
            ],
          ),
        );
        clock.advance(const Duration(minutes: 1));
        final duplicate = await library.add(
          _addition(
            sourceId: 'mangadex',
            sourceMangaKey: 'solo-md',
            chapters: const <ChapterDraft>[
              ChapterDraft(sourceChapterKey: 'm1', numberDisplay: '1'),
            ],
          ),
        );

        final duplicateSource = await (db.select(
          db.mangaSources,
        )..where((t) => t.mangaId.equals(duplicate.manga.id))).getSingle();
        final duplicateChapter =
            await (db.select(db.chapters)
                  ..where((t) => t.mangaSourceId.equals(duplicateSource.id)))
                .getSingle();
        await chapters.saveProgress(
          duplicateChapter.id,
          isRead: false,
          progress: ReadingProgress(pageIndex: 6, fraction: 0.6),
        );

        clock.advance(const Duration(hours: 1));
        await merge.merge(
          keepMangaId: keep.manga.id,
          mergeMangaId: duplicate.manga.id,
        );

        final mangaRows = await db.select(db.manga).get();
        expect(mangaRows, hasLength(1));
        expect(mangaRows.single.id, keep.manga.id);
        expect(mangaRows.single.updatedAt, clock.now().millisecondsSinceEpoch);

        final sourceRows = await db.select(db.mangaSources).get();
        expect(sourceRows, hasLength(2));
        expect(sourceRows.map((row) => row.mangaId).toSet(), <String>{
          keep.manga.id,
        });

        expect(await db.select(db.chapters).get(), hasLength(2));
        final progress = await chapters.progressFor(duplicateChapter.id);
        expect(progress?.progress.fraction, 0.6);
        expect(progress?.progress.pageIndex, 6);

        final entries = await db.select(db.libraryEntries).get();
        expect(entries, hasLength(1));
        expect(entries.single.mangaId, keep.manga.id);

        expect(await merge.findDuplicateGroups(), isEmpty);
      },
    );

    test('throws for unknown titles and leaves data untouched', () async {
      final keep = await library.add(
        _addition(sourceId: 'local', sourceMangaKey: 'solo-local'),
      );

      await expectLater(
        merge.merge(keepMangaId: 'missing', mergeMangaId: keep.manga.id),
        throwsA(isA<EntityNotFoundException>()),
      );
      await expectLater(
        merge.merge(keepMangaId: keep.manga.id, mergeMangaId: 'missing'),
        throwsA(isA<EntityNotFoundException>()),
      );

      expect(await db.select(db.manga).get(), hasLength(1));
      expect(await db.select(db.mangaSources).get(), hasLength(1));
    });

    test('rejects merging a title into itself', () {
      expect(
        () => merge.merge(keepMangaId: 'same', mergeMangaId: 'same'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}
