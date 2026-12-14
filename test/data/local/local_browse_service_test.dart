import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/core/database/connection.dart';
import 'package:mori/data/local/local_library_service.dart';
import 'package:mori/data/repositories/drift_chapter_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_settings_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/data/sources/local/local_exceptions.dart';
import 'package:mori/data/sources/local/local_source.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/commands/source_link_addition.dart';
import 'package:mori/domain/repositories/settings_repository.dart';

import '../../support/local_fixture.dart';
import '../../support/repository_support.dart';

void main() {
  late LocalFixture fixture;
  late Directory dataDir;
  late AppDatabase db;
  late FixedClock clock;
  late DriftLibraryRepository library;
  late DriftChapterRepository chapters;
  late DriftSettingsRepository settings;
  late DriftSourceRepository sources;
  late LocalLibraryService service;

  setUp(() async {
    fixture = await LocalFixture.create();
    dataDir = await Directory.systemTemp.createTemp('mori_browse_data_');
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));
    final ids = SequentialIdGenerator();
    library = DriftLibraryRepository(db, ids: ids, clock: clock);
    chapters = DriftChapterRepository(db, ids: ids, clock: clock);
    settings = DriftSettingsRepository(db, clock: clock);
    sources = DriftSourceRepository(db, clock: clock);
    await sources.ensureBuiltinSources();
    await settings.set(settingsKeyLocalRoot, fixture.root.path);
    service = LocalLibraryService(
      source: LocalSource(settingsRepository: settings),
      library: library,
      chapters: chapters,
      settings: settings,
      sources: sources,
      paths: DataPaths(dataDir),
      clock: clock,
      ids: ids,
    );
  });

  tearDown(() async {
    await fixture.dispose();
    await dataDir.delete(recursive: true);
    await db.close();
  });

  group('scanForBrowse', () {
    test('returns every series on disk without adding anything', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      await fixture.addLooseChapter('Beta', 'Chapter 1', <String>['001.png']);

      final result = await service.scanForBrowse();

      expect(result.series.map((s) => s.key), <String>['Alpha', 'Beta']);
      expect(await library.watchLibrary().first, isEmpty);
    });

    test('throws when no root is configured', () async {
      await settings.remove(settingsKeyLocalRoot);

      await expectLater(
        service.scanForBrowse(),
        throwsA(isA<LocalRootUnavailableException>()),
      );
    });
  });

  group('findPossibleDuplicates', () {
    test('matches on the normalised title and names the sources', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      final existing = await library.add(
        LibraryAddition(
          title: 'ALPHA!',
          sourceId: 'mangadex',
          sourceMangaKey: 'md-alpha',
        ),
      );

      final hints = await service.findPossibleDuplicates('Alpha');

      expect(hints, hasLength(1));
      expect(hints.single.mangaId, existing.manga.id);
      expect(hints.single.title, 'ALPHA!');
      expect(hints.single.sourceNames, <String>['MangaDex']);
    });

    test('is read-only: no link, entry or chapter is written', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      await library.add(
        LibraryAddition(
          title: 'Alpha',
          sourceId: 'mangadex',
          sourceMangaKey: 'md-alpha',
        ),
      );

      await service.findPossibleDuplicates('Alpha');

      expect(await library.watchLibrary().first, hasLength(1));
      expect(await library.watchLinkedKeys('local').first, isEmpty);
    });

    test('returns nothing when no title matches', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );

      expect(await service.findPossibleDuplicates('Alpha'), isEmpty);
    });

    test('lists every link of a matching title in link order', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      final existing = await library.add(
        LibraryAddition(
          title: 'Alpha',
          sourceId: 'local',
          sourceMangaKey: 'Elsewhere',
        ),
      );
      await library.linkSource(
        SourceLinkAddition(
          mangaId: existing.manga.id,
          sourceId: 'mangadex',
          sourceMangaKey: 'md-alpha',
        ),
      );

      final hints = await service.findPossibleDuplicates('Alpha');
      expect(hints, hasLength(1));
      expect(hints.single.sourceNames, <String>['Local Files', 'MangaDex']);
    });
  });
}
