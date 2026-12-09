import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_chapter_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_manga_merge_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/enums/manga_status.dart';
import 'package:mori/domain/enums/source_kind.dart';
import 'package:mori/domain/exceptions/entity_not_found_exception.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';
import 'package:path/path.dart' as p;

import '../../support/repository_support.dart';

LibraryAddition _addition({
  required String sourceId,
  required String sourceMangaKey,
  String title = 'Solo Leveling',
  String? author = 'Chugong',
  String? artist,
  List<String> altTitles = const <String>[],
  List<String> genres = const <String>[],
  String? description,
  MangaStatus mangaStatus = MangaStatus.unknown,
  int? year,
  String? coverPath,
  String? coverUrl,
  int? coverColor,
  LibraryStatus libraryStatus = LibraryStatus.planToRead,
  bool isFavorite = false,
  String? notes,
  List<ChapterDraft> chapters = const <ChapterDraft>[],
}) => LibraryAddition(
  title: title,
  sourceId: sourceId,
  sourceMangaKey: sourceMangaKey,
  author: author,
  artist: artist,
  altTitles: altTitles,
  genres: genres,
  description: description,
  mangaStatus: mangaStatus,
  year: year,
  coverPath: coverPath,
  coverUrl: coverUrl,
  coverColor: coverColor,
  libraryStatus: libraryStatus,
  isFavorite: isFavorite,
  notes: notes,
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
      expect(groups.single.items, hasLength(2));
      expect(groups.single.authorsDiffer, isFalse);
      expect(
        groups.single.items.map((manga) => manga.id).toSet(),
        hasLength(2),
        reason: 'both titles still exist before the merge',
      );
      expect(groups.single.items.first.title, 'Solo Leveling');
    });

    test(
      'groups punctuation, spacing and case variants by title only',
      () async {
        await library.add(
          _addition(
            sourceId: 'local',
            sourceMangaKey: 'solo-local',
            title: 'Solo  Leveling!',
          ),
        );
        clock.advance(const Duration(minutes: 1));
        await library.add(
          _addition(
            sourceId: 'mangadex',
            sourceMangaKey: 'solo-md',
            title: 'solo-leveling',
            author: 'Someone Else',
          ),
        );

        final groups = await merge.findDuplicateGroups();

        expect(groups, hasLength(1));
        expect(groups.single.items, hasLength(2));
        expect(
          groups.single.authorsDiffer,
          isTrue,
          reason: 'title-only grouping must still warn about author conflicts',
        );
        expect(
          groups.single.items.first.title,
          'Solo  Leveling!',
          reason: 'items are oldest first',
        );
      },
    );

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
        await db
            .into(db.bookmarks)
            .insert(
              BookmarksCompanion.insert(
                id: 'bookmark-merge',
                chapterId: duplicateChapter.id,
                pageIndex: 3,
                createdAt: clock.now().millisecondsSinceEpoch,
              ),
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
        expect(await db.select(db.bookmarks).get(), hasLength(1));

        final entries = await db.select(db.libraryEntries).get();
        expect(entries, hasLength(1));
        expect(entries.single.mangaId, keep.manga.id);

        expect(await merge.findDuplicateGroups(), isEmpty);
      },
    );

    test(
      'merges entries and alt titles without rewriting kept metadata',
      () async {
        final keep = await library.add(
          _addition(
            sourceId: 'local',
            sourceMangaKey: 'solo-local',
            altTitles: const <String>['Na Honjaman Level Up'],
            genres: const <String>['Action'],
          ),
        );
        clock.advance(const Duration(minutes: 1));
        final duplicate = await library.add(
          _addition(
            sourceId: 'mangadex',
            sourceMangaKey: 'solo-md',
            altTitles: const <String>[
              'Only I Level Up',
              'Na Honjaman Level Up',
            ],
            genres: const <String>['Fantasy'],
            description: 'A description from MangaDex',
            libraryStatus: LibraryStatus.completed,
            isFavorite: true,
            notes: 'prefer the MangaDex translation',
            chapters: const <ChapterDraft>[
              ChapterDraft(sourceChapterKey: 'm1', numberDisplay: '1'),
            ],
          ),
        );
        await library.setSortOrder(duplicate.manga.id, 7);

        final duplicateSource = await (db.select(
          db.mangaSources,
        )..where((t) => t.mangaId.equals(duplicate.manga.id))).getSingle();
        final duplicateChapter = (await chapters.chaptersFor(
          duplicateSource.id,
        )).single;
        clock.advance(const Duration(minutes: 10));
        await chapters.saveProgress(
          duplicateChapter.id,
          isRead: true,
          progress: ReadingProgress(pageIndex: 5, fraction: 0.5),
        );
        final readAt = clock.now();

        await merge.merge(
          keepMangaId: keep.manga.id,
          mergeMangaId: duplicate.manga.id,
        );

        final updated = await library.find(keep.manga.id);
        expect(updated, isNotNull);
        expect(updated!.manga.altTitles, <String>[
          'Na Honjaman Level Up',
          'Only I Level Up',
        ]);
        expect(updated.manga.genres, <String>[
          'Action',
        ], reason: 'the kept title keeps its own non-empty genres');
        expect(
          updated.manga.description,
          'A description from MangaDex',
          reason: 'the kept title had no description, so it is filled in',
        );
        expect(
          updated.entry.status,
          LibraryStatus.planToRead,
          reason: 'shelf status is the kept card\'s',
        );
        expect(updated.entry.isFavorite, isTrue);
        expect(
          updated.entry.sortOrder,
          isNull,
          reason: 'manual order is the kept card\'s',
        );
        expect(updated.entry.notes, 'prefer the MangaDex translation');
        expect(updated.entry.addedAt, keep.entry.addedAt);
        expect(updated.entry.lastReadAt, readAt);
      },
    );

    test(
      'appends duplicate notes after a blank line when both exist',
      () async {
        final keep = await library.add(
          _addition(
            sourceId: 'local',
            sourceMangaKey: 'a',
            notes: 'read on the train',
          ),
        );
        clock.advance(const Duration(minutes: 1));
        final duplicate = await library.add(
          _addition(
            sourceId: 'mangadex',
            sourceMangaKey: 'b',
            notes: 'prefer the MangaDex translation',
          ),
        );

        await merge.merge(
          keepMangaId: keep.manga.id,
          mergeMangaId: duplicate.manga.id,
        );

        expect(
          (await library.find(keep.manga.id))?.entry.notes,
          'read on the train\n\nprefer the MangaDex translation',
        );
      },
    );

    test('keeps the duplicate title as an alternative name', () async {
      final keep = await library.add(
        _addition(sourceId: 'local', sourceMangaKey: 'a'),
      );
      clock.advance(const Duration(minutes: 1));
      final duplicate = await library.add(
        _addition(
          sourceId: 'mangadex',
          sourceMangaKey: 'b',
          title: 'Only I Level Up',
        ),
      );

      await merge.merge(
        keepMangaId: keep.manga.id,
        mergeMangaId: duplicate.manga.id,
      );

      expect((await library.find(keep.manga.id))?.manga.altTitles, <String>[
        'Only I Level Up',
      ]);
      expect(
        (await library.find(keep.manga.id))?.manga.title,
        'Solo Leveling',
        reason: 'the duplicate title never replaces the kept title',
      );
    });

    test('adopts the duplicate cover and keeps the file', () async {
      final directory = await Directory.systemTemp.createTemp('mori_merge_');
      addTearDown(() async {
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      });
      final cover = File(p.join(directory.path, 'duplicate.webp'))
        ..writeAsBytesSync(<int>[1, 2, 3]);

      final keep = await library.add(
        _addition(sourceId: 'local', sourceMangaKey: 'a'),
      );
      clock.advance(const Duration(minutes: 1));
      final duplicate = await library.add(
        _addition(
          sourceId: 'mangadex',
          sourceMangaKey: 'b',
          coverPath: cover.path,
        ),
      );

      await merge.merge(
        keepMangaId: keep.manga.id,
        mergeMangaId: duplicate.manga.id,
      );

      expect(
        (await library.find(keep.manga.id))?.manga.coverPath,
        cover.path,
        reason: 'a coverless kept title adopts the duplicate cover as a unit',
      );
      expect(
        await cover.exists(),
        isTrue,
        reason: 'the adopted file is still referenced by the kept title',
      );
    });

    test(
      'deletes the duplicate cover when the kept title has its own',
      () async {
        final directory = await Directory.systemTemp.createTemp('mori_merge_');
        addTearDown(() async {
          if (await directory.exists()) {
            await directory.delete(recursive: true);
          }
        });
        final keepCover = File(p.join(directory.path, 'keep.webp'))
          ..writeAsBytesSync(<int>[1, 2, 3]);
        final duplicateCover = File(p.join(directory.path, 'duplicate.webp'))
          ..writeAsBytesSync(<int>[4, 5, 6]);

        final keep = await library.add(
          _addition(
            sourceId: 'local',
            sourceMangaKey: 'a',
            coverPath: keepCover.path,
          ),
        );
        clock.advance(const Duration(minutes: 1));
        final duplicate = await library.add(
          _addition(
            sourceId: 'mangadex',
            sourceMangaKey: 'b',
            coverPath: duplicateCover.path,
          ),
        );

        await merge.merge(
          keepMangaId: keep.manga.id,
          mergeMangaId: duplicate.manga.id,
        );

        expect(
          (await library.find(keep.manga.id))?.manga.coverPath,
          keepCover.path,
        );
        expect(await keepCover.exists(), isTrue);
        expect(await duplicateCover.exists(), isFalse);
      },
    );

    test(
      'fills missing description, author, artist, year, genres and status',
      () async {
        final keep = await library.add(
          _addition(sourceId: 'local', sourceMangaKey: 'a', author: null),
        );
        clock.advance(const Duration(minutes: 1));
        final duplicate = await library.add(
          _addition(
            sourceId: 'mangadex',
            sourceMangaKey: 'b',
            artist: 'Dubu',
            description: 'Filled description',
            genres: const <String>['Action'],
            mangaStatus: MangaStatus.ongoing,
            year: 2018,
          ),
        );

        await merge.merge(
          keepMangaId: keep.manga.id,
          mergeMangaId: duplicate.manga.id,
        );

        final merged = (await library.find(keep.manga.id))!.manga;
        expect(merged.description, 'Filled description');
        expect(merged.author, 'Chugong');
        expect(merged.artist, 'Dubu');
        expect(merged.year, 2018);
        expect(merged.genres, <String>['Action']);
        expect(merged.status, MangaStatus.ongoing);
      },
    );

    test('whitespace-only kept strings count as missing', () async {
      final keep = await library.add(
        _addition(
          sourceId: 'local',
          sourceMangaKey: 'a',
          author: '   ',
          artist: '\t',
          description: '  ',
        ),
      );
      clock.advance(const Duration(minutes: 1));
      final duplicate = await library.add(
        _addition(
          sourceId: 'mangadex',
          sourceMangaKey: 'b',
          artist: 'Dubu',
          description: 'Real description',
        ),
      );

      await merge.merge(
        keepMangaId: keep.manga.id,
        mergeMangaId: duplicate.manga.id,
      );

      final merged = (await library.find(keep.manga.id))!.manga;
      expect(merged.author, 'Chugong');
      expect(merged.artist, 'Dubu');
      expect(merged.description, 'Real description');
    });

    test(
      'never overwrites existing values even when the duplicate is better',
      () async {
        final keep = await library.add(
          _addition(
            sourceId: 'local',
            sourceMangaKey: 'a',
            author: 'Keep Author',
            artist: 'Keep Artist',
            description: 'Keep description',
            genres: const <String>['Keep Genre'],
            mangaStatus: MangaStatus.completed,
            year: 1999,
            coverUrl: 'https://keep.example/cover.png',
            coverColor: 0xFF111111,
          ),
        );
        clock.advance(const Duration(minutes: 1));
        final duplicate = await library.add(
          _addition(
            sourceId: 'mangadex',
            sourceMangaKey: 'b',
            author: 'Better Author',
            artist: 'Better Artist',
            description: 'Better description',
            genres: const <String>['Better Genre'],
            mangaStatus: MangaStatus.ongoing,
            year: 2020,
            coverPath: '/better.webp',
            coverUrl: 'https://better.example/cover.png',
            coverColor: 0xFF222222,
          ),
        );

        await merge.merge(
          keepMangaId: keep.manga.id,
          mergeMangaId: duplicate.manga.id,
        );

        final merged = (await library.find(keep.manga.id))!.manga;
        expect(merged.author, 'Keep Author');
        expect(merged.artist, 'Keep Artist');
        expect(merged.description, 'Keep description');
        expect(merged.year, 1999);
        expect(merged.genres, <String>['Keep Genre']);
        expect(merged.status, MangaStatus.completed);
        expect(merged.coverPath, isNull);
        expect(merged.coverUrl, 'https://keep.example/cover.png');
        expect(merged.coverColor, 0xFF111111);
      },
    );

    test('adopts the duplicate cover path, url and colour as a unit', () async {
      final keep = await library.add(
        _addition(sourceId: 'local', sourceMangaKey: 'a'),
      );
      clock.advance(const Duration(minutes: 1));
      final duplicate = await library.add(
        _addition(
          sourceId: 'mangadex',
          sourceMangaKey: 'b',
          coverPath: '/dup/cover.webp',
          coverUrl: 'https://dup.example/cover.webp',
          coverColor: 0xFF223344,
        ),
      );

      await merge.merge(
        keepMangaId: keep.manga.id,
        mergeMangaId: duplicate.manga.id,
      );

      final merged = (await library.find(keep.manga.id))!.manga;
      expect(merged.coverPath, '/dup/cover.webp');
      expect(merged.coverUrl, 'https://dup.example/cover.webp');
      expect(merged.coverColor, 0xFF223344);
    });

    test('a kept cover_url is enough to keep its cover', () async {
      final keep = await library.add(
        _addition(
          sourceId: 'local',
          sourceMangaKey: 'a',
          coverUrl: 'https://keep.example/cover.webp',
          coverColor: 0xFF111111,
        ),
      );
      clock.advance(const Duration(minutes: 1));
      final duplicate = await library.add(
        _addition(
          sourceId: 'mangadex',
          sourceMangaKey: 'b',
          coverPath: '/dup/cover.webp',
          coverUrl: 'https://dup.example/cover.webp',
          coverColor: 0xFF223344,
        ),
      );

      await merge.merge(
        keepMangaId: keep.manga.id,
        mergeMangaId: duplicate.manga.id,
      );

      final merged = (await library.find(keep.manga.id))!.manga;
      expect(merged.coverPath, isNull);
      expect(merged.coverUrl, 'https://keep.example/cover.webp');
      expect(merged.coverColor, 0xFF111111);
    });

    test(
      'a local title with no author gains the MangaDex author and description',
      () async {
        final local = await library.add(
          _addition(
            sourceId: 'local',
            sourceMangaKey: 'solo-local',
            author: null,
          ),
        );
        clock.advance(const Duration(minutes: 1));
        final mangaDex = await library.add(
          _addition(
            sourceId: 'mangadex',
            sourceMangaKey: 'solo-md',
            description: 'A MangaDex description',
          ),
        );

        final groups = await merge.findDuplicateGroups();
        expect(groups, hasLength(1));
        expect(
          groups.single.authorsDiffer,
          isTrue,
          reason: 'a missing author warns before merging',
        );

        await merge.merge(
          keepMangaId: local.manga.id,
          mergeMangaId: mangaDex.manga.id,
        );

        final merged = (await library.find(local.manga.id))!.manga;
        expect(merged.author, 'Chugong');
        expect(merged.description, 'A MangaDex description');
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
