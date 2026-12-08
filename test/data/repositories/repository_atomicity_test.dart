import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_manga_merge_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/enums/source_kind.dart';

import '../../support/repository_support.dart';

Future<int> _ftsCount(AppDatabase db) async {
  final row = await db
      .customSelect('SELECT COUNT(*) AS row_count FROM manga_fts')
      .getSingle();
  return row.read<int>('row_count');
}

LibraryAddition _addition({
  required String sourceId,
  required String sourceMangaKey,
  String title = 'Solo Leveling',
  List<String> altTitles = const <String>[],
  String? description,
  List<ChapterDraft> chapters = const <ChapterDraft>[],
}) => LibraryAddition(
  title: title,
  sourceId: sourceId,
  sourceMangaKey: sourceMangaKey,
  altTitles: altTitles,
  description: description,
  chapters: chapters,
);

void main() {
  late AppDatabase db;
  late FixedClock clock;

  setUp(() async {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));
    final sources = DriftSourceRepository(db, clock: clock);
    await sources.upsert(testSource());
    await sources.upsert(
      testSource(
        id: 'mangadex',
        displayName: 'MangaDex',
        kind: SourceKind.builtin,
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'add rolls back every row and the search index on an id collision',
    () async {
      final library = DriftLibraryRepository(
        db,
        ids: const RepeatingIdGenerator('collision'),
        clock: clock,
      );

      await expectLater(
        library.add(
          _addition(
            sourceId: 'local',
            sourceMangaKey: 'solo',
            chapters: const <ChapterDraft>[
              ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1'),
              ChapterDraft(sourceChapterKey: 'c2', numberDisplay: '2'),
            ],
          ),
        ),
        throwsA(anything),
      );

      expect(await db.select(db.manga).get(), isEmpty);
      expect(await db.select(db.mangaSources).get(), isEmpty);
      expect(await db.select(db.chapters).get(), isEmpty);
      expect(await db.select(db.libraryEntries).get(), isEmpty);
      expect(
        await _ftsCount(db),
        0,
        reason: 'the AFTER INSERT trigger must roll back with the manga row',
      );
    },
  );

  test(
    'merge rolls back metadata, links and entries when a write fails',
    () async {
      final library = DriftLibraryRepository(
        db,
        ids: SequentialIdGenerator(),
        clock: clock,
      );
      final keep = await library.add(
        _addition(
          sourceId: 'local',
          sourceMangaKey: 'a',
          altTitles: const <String>['Keep Alt'],
          description: 'keep description',
        ),
      );
      clock.advance(const Duration(minutes: 1));
      final duplicate = await library.add(
        _addition(
          sourceId: 'mangadex',
          sourceMangaKey: 'b',
          title: 'Solo Leveling!',
          altTitles: const <String>['Duplicate Alt'],
          description: 'duplicate description',
        ),
      );

      await db.customStatement(
        'CREATE TRIGGER fail_merge BEFORE UPDATE ON manga_sources '
        "BEGIN SELECT RAISE(ABORT, 'forced merge failure'); END;",
      );

      final merge = DriftMangaMergeRepository(db, clock: clock);
      await expectLater(
        merge.merge(
          keepMangaId: keep.manga.id,
          mergeMangaId: duplicate.manga.id,
        ),
        throwsA(anything),
      );

      final mangaRows = await db.select(db.manga).get();
      expect(mangaRows, hasLength(2));
      final keptRow = mangaRows.firstWhere((row) => row.id == keep.manga.id);
      expect(keptRow.altTitles, '["Keep Alt"]');
      expect(keptRow.description, 'keep description');

      final linkRows = await db.select(db.mangaSources).get();
      expect(linkRows, hasLength(2));
      expect(
        linkRows
            .firstWhere((row) => row.mangaId == duplicate.manga.id)
            .sourceId,
        'mangadex',
      );
      expect(await db.select(db.libraryEntries).get(), hasLength(2));
      expect(await _ftsCount(db), 2);

      final duplicateMatch = await db
          .customSelect(
            'SELECT COUNT(*) AS row_count FROM manga_fts '
            "WHERE manga_fts MATCH 'duplicate'",
          )
          .getSingle();
      expect(
        duplicateMatch.read<int>('row_count'),
        1,
        reason: 'the rolled-back alt-title update must not leak into FTS',
      );
    },
  );
}
