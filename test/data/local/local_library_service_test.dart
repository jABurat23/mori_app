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
import 'package:mori/data/sources/local/local_scan_result.dart';
import 'package:mori/data/sources/local/local_source.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/enums/manga_source_status.dart';
import 'package:mori/domain/exceptions/library_entry_exists_exception.dart';
import 'package:mori/domain/repositories/settings_repository.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';
import 'package:path/path.dart' as p;

import '../../support/local_fixture.dart';
import '../../support/repository_support.dart';

final class _CountingSource extends LocalSource {
  _CountingSource({required super.settingsRepository});

  int scanCount = 0;

  @override
  Future<LocalScanResult> scan() {
    scanCount++;
    return super.scan();
  }
}

void main() {
  late LocalFixture fixture;
  late Directory dataDir;
  late AppDatabase db;
  late FixedClock clock;
  late DriftLibraryRepository library;
  late DriftChapterRepository chapters;
  late DriftSettingsRepository settings;
  late LocalLibraryService service;

  setUp(() async {
    fixture = await LocalFixture.create();
    dataDir = await Directory.systemTemp.createTemp('mori_data_test_');
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));
    final ids = SequentialIdGenerator();
    library = DriftLibraryRepository(db, ids: ids, clock: clock);
    chapters = DriftChapterRepository(db, ids: ids, clock: clock);
    settings = DriftSettingsRepository(db, clock: clock);
    await DriftSourceRepository(db, clock: clock).ensureBuiltinSources();
    await settings.set(settingsKeyLocalRoot, fixture.root.path);
    service = LocalLibraryService(
      source: LocalSource(settingsRepository: settings),
      library: library,
      chapters: chapters,
      settings: settings,
      sources: DriftSourceRepository(db, clock: clock),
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

  Future<String> linkIdOf(String mangaId) async {
    final links = await library.watchLinks(mangaId).first;
    return links.single.id;
  }

  Future<void> seedAlphaWithTwoChapters() async {
    await fixture.writeSeriesComicInfo('Alpha', '''
<ComicInfo>
  <Series>Alpha EX</Series>
  <Summary>Quiet engines.</Summary>
  <Writer>Jane Doe</Writer>
  <Penciller>John Roe</Penciller>
  <Genre>Drama, Sci-Fi</Genre>
  <Year>2020</Year>
</ComicInfo>
''');
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null, '002.jpg': null},
    );
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 2.cbz',
      <String, List<int>?>{'001.jpg': null},
    );
  }

  group('addSeries', () {
    test('snapshots metadata, chapters and the cover file', () async {
      await seedAlphaWithTwoChapters();
      await fixture.addCover('Alpha', 'cover.jpg', <int>[9, 9, 9]);

      final result = await service.addSeries('Alpha');

      final item = await library.find(result.mangaId);
      expect(item, isNotNull);
      expect(item!.manga.title, 'Alpha');
      expect(item.manga.altTitles, <String>['Alpha EX']);
      expect(item.manga.description, 'Quiet engines.');
      expect(item.manga.author, 'Jane Doe');
      expect(item.manga.artist, 'John Roe');
      expect(item.manga.genres, <String>['Drama', 'Sci-Fi']);
      expect(item.manga.year, 2020);

      // The cover is copied into covers/ under the manga id and attached.
      final coverFile = File(
        p.join(dataDir.path, 'covers', '${result.mangaId}.jpg'),
      );
      expect(await coverFile.exists(), isTrue);
      expect(await coverFile.readAsBytes(), <int>[9, 9, 9]);
      expect(item.manga.coverPath, coverFile.path);

      final linkId = await linkIdOf(result.mangaId);
      final stored = await chapters.chaptersFor(linkId);
      expect(stored.map((c) => c.sourceChapterKey), <String>[
        'Chapter 1.cbz',
        'Chapter 2.cbz',
      ]);
      expect(stored.map((c) => c.number), <double?>[1, 2]);
      expect(stored.first.pageCount, 2);
    });

    test('a first-page cover is extracted into covers/', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{
          '001.png': <int>[7, 7],
        },
      );

      final result = await service.addSeries('Alpha');

      final coverFile = File(
        p.join(dataDir.path, 'covers', '${result.mangaId}.png'),
      );
      expect(await coverFile.exists(), isTrue);
      expect(await coverFile.readAsBytes(), <int>[7, 7]);
    });

    test(
      'adding the same series twice throws LibraryEntryExistsException',
      () async {
        await fixture.addArchiveChapter(
          'Alpha',
          'Chapter 1.cbz',
          <String, List<int>?>{'001.jpg': null},
        );
        await service.addSeries('Alpha');

        expect(
          () => service.addSeries('Alpha'),
          throwsA(isA<LibraryEntryExistsException>()),
        );
      },
    );

    test('possibleDuplicateIds reports existing titles with the same '
        'normalised title, and the add still proceeds', () async {
      final existing = await library.add(
        const LibraryAddition(
          title: 'hollow-lantern!',
          sourceId: 'mangadex',
          sourceMangaKey: 'md-1',
        ),
      );
      await fixture.addArchiveChapter(
        'Hollow Lantern',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );

      final result = await service.addSeries('Hollow Lantern');

      expect(result.possibleDuplicateIds, <String>[existing.manga.id]);
      expect(await library.find(result.mangaId), isNotNull);
    });
  });

  group('refresh', () {
    test('inserts a chapter that appeared on disk', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      final added = await service.addSeries('Alpha');
      final linkId = await linkIdOf(added.mangaId);

      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 2.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      final result = await service.refresh();

      expect(result.updatedSeries, 1);
      expect(result.insertedChapters, 1);
      final stored = await chapters.chaptersFor(linkId);
      expect(stored.map((c) => c.sourceChapterKey), <String>[
        'Chapter 1.cbz',
        'Chapter 2.cbz',
      ]);
    });

    test('an unchanged chapter keeps its id and its progress', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null, '002.jpg': null},
      );
      final added = await service.addSeries('Alpha');
      final linkId = await linkIdOf(added.mangaId);
      final before = (await chapters.chaptersFor(linkId)).single;
      await chapters.saveProgress(
        before.id,
        isRead: false,
        progress: ReadingProgress(pageIndex: 1, fraction: 0.5),
      );

      await service.refresh();

      final after = (await chapters.chaptersFor(linkId)).single;
      expect(after.id, before.id);
      final progress = await chapters.progressFor(after.id);
      expect(progress, isNotNull);
      expect(progress!.progress.pageIndex, 1);
      expect(progress.progress.fraction, 0.5);
    });

    test('a chapter removed from disk is kept with its progress', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      final added = await service.addSeries('Alpha');
      final linkId = await linkIdOf(added.mangaId);
      final chapter = (await chapters.chaptersFor(linkId)).single;
      await chapters.saveProgress(
        chapter.id,
        isRead: false,
        progress: ReadingProgress(pageIndex: 0, fraction: 0.25),
      );
      await File(fixture.path('Alpha/Chapter 1.cbz')).delete();

      final result = await service.refresh();

      expect(result.updatedSeries, 1);
      final stored = await chapters.chaptersFor(linkId);
      expect(stored.single.id, chapter.id);
      final progress = await chapters.progressFor(chapter.id);
      expect(progress!.progress.fraction, 0.25);
    });

    test('a removed series folder marks the link unavailable, and restoring '
        'it marks it ok again', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      final added = await service.addSeries('Alpha');
      final linkId = await linkIdOf(added.mangaId);

      await Directory(fixture.path('Alpha')).delete(recursive: true);
      var result = await service.refresh();
      expect(result.unavailableSeries, 1);
      var links = await library.watchLinks(added.mangaId).first;
      expect(links.single.status, MangaSourceStatus.unavailable);

      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      result = await service.refresh();
      expect(result.updatedSeries, 1);
      links = await library.watchLinks(added.mangaId).first;
      expect(links.single.status, MangaSourceStatus.ok);
      expect(await chapters.chaptersFor(linkId), hasLength(1));
    });

    test('a missing root throws and changes nothing', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      final added = await service.addSeries('Alpha');
      final linkId = await linkIdOf(added.mangaId);
      await settings.set(
        settingsKeyLocalRoot,
        '${dataDir.path}/does-not-exist',
      );

      await expectLater(
        service.refresh(),
        throwsA(isA<LocalRootUnavailableException>()),
      );

      final links = await library.watchLinks(added.mangaId).first;
      expect(links.single.status, MangaSourceStatus.ok);
      expect(await chapters.chaptersFor(linkId), hasLength(1));
    });

    test('two concurrent refreshes are single-flight', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      final counting = _CountingSource(settingsRepository: settings);
      final countingService = LocalLibraryService(
        source: counting,
        library: library,
        chapters: chapters,
        settings: settings,
        sources: DriftSourceRepository(db, clock: clock),
        paths: DataPaths(dataDir),
        clock: clock,
        ids: SequentialIdGenerator(),
      );
      await countingService.addSeries('Alpha');
      counting.scanCount = 0;

      final first = countingService.refresh();
      final second = countingService.refresh();
      expect(identical(first, second), isTrue);
      await Future.wait(<Future<Object?>>[first, second]);
      expect(counting.scanCount, 1);
    });
  });

  group('refreshInBackground', () {
    test('does nothing when no root is configured', () async {
      await settings.remove(settingsKeyLocalRoot);
      final counting = _CountingSource(settingsRepository: settings);
      final countingService = LocalLibraryService(
        source: counting,
        library: library,
        chapters: chapters,
        settings: settings,
        sources: DriftSourceRepository(db, clock: clock),
        paths: DataPaths(dataDir),
        clock: clock,
        ids: SequentialIdGenerator(),
      );

      await countingService.refreshInBackground();

      expect(counting.scanCount, 0);
    });

    test('swallows errors instead of throwing', () async {
      await settings.set(
        settingsKeyLocalRoot,
        '${dataDir.path}/does-not-exist',
      );

      await expectLater(service.refreshInBackground(), completes);
    });
  });
}
