import 'package:flutter_test/flutter_test.dart';
import 'package:mori/data/repositories/drift_settings_repository.dart';
import 'package:mori/data/sources/local/local_exceptions.dart';
import 'package:mori/data/sources/local/local_page_loader.dart';
import 'package:mori/data/sources/local/local_source.dart';
import 'package:mori/domain/repositories/settings_repository.dart';

import '../../support/local_fixture.dart';
import '../../support/repository_support.dart';

void main() {
  late LocalFixture fixture;
  late LocalSource source;

  setUp(() async {
    fixture = await LocalFixture.create();
    final db = createTestDatabase();
    addTearDown(db.close);
    final settings = DriftSettingsRepository(
      db,
      clock: FixedClock(DateTime.utc(2026)),
    );
    await settings.set(settingsKeyLocalRoot, fixture.root.path);
    source = LocalSource(settingsRepository: settings);
  });

  tearDown(() async {
    await fixture.dispose();
  });

  test('id is the local source id', () {
    expect(source.id, 'local');
  });

  test('listSeries returns one summary per series folder', () async {
    await fixture.addArchiveChapter(
      'Beta',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );

    final summaries = await source.listSeries();

    expect(summaries.map((s) => s.key), <String>['Alpha', 'Beta']);
    expect(summaries.map((s) => s.title), <String>['Alpha', 'Beta']);
  });

  test(
    'page list is natural-sorted and filtered (junk, hidden, non-images)',
    () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{
          '10.jpg': null,
          '2.jpg': null,
          '1.jpg': null,
          'notes.txt': 'x'.codeUnits,
          'Thumbs.db': <int>[0],
          '.hidden.jpg': null,
          '__MACOSX/._1.jpg': null,
          'sub/3.jpg': null,
        },
      );

      final pages = await source.pages('Alpha', 'Chapter 1.cbz');

      expect(pages.map((p) => p.pageIndex), <int>[0, 1, 2, 3]);
      expect(pages.map((p) => p.url), <String>[
        localArchivePageUrl(fixture.path('Alpha/Chapter 1.cbz'), '1.jpg'),
        localArchivePageUrl(fixture.path('Alpha/Chapter 1.cbz'), '2.jpg'),
        localArchivePageUrl(fixture.path('Alpha/Chapter 1.cbz'), '10.jpg'),
        localArchivePageUrl(fixture.path('Alpha/Chapter 1.cbz'), 'sub/3.jpg'),
      ]);
      expect(pages.every((p) => p.chapterId.isEmpty), isTrue);
    },
  );

  test('loose chapter pages are file URIs in natural order', () async {
    await fixture.addLooseChapter('Alpha', 'Chapter 1', <String>[
      '10.jpg',
      '2.jpg',
      '1.jpg',
    ]);

    final pages = await source.pages('Alpha', 'Chapter 1');

    expect(pages.map((p) => p.url), <String>[
      localFilePageUrl(fixture.path('Alpha/Chapter 1/1.jpg')),
      localFilePageUrl(fixture.path('Alpha/Chapter 1/2.jpg')),
      localFilePageUrl(fixture.path('Alpha/Chapter 1/10.jpg')),
    ]);
  });

  test('details throws for an unknown series', () async {
    expect(
      () => source.details('Nope'),
      throwsA(isA<LocalSeriesNotFoundException>()),
    );
  });

  test('pages throws for an unknown chapter', () async {
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );
    expect(
      () => source.pages('Alpha', 'Chapter 99.cbz'),
      throwsA(isA<LocalChapterNotFoundException>()),
    );
  });

  test('cover detection prefers cover files in the series folder', () async {
    await fixture.addCover('Alpha', 'Cover.PNG');
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );

    final details = await source.details('Alpha');

    expect(details.coverPath, fixture.path('Alpha/Cover.PNG'));
  });

  test('readCover returns the loose cover bytes and extension', () async {
    await fixture.addCover('Alpha', 'cover.webp', <int>[1, 2, 3]);
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );

    final cover = await source.readCover('Alpha');

    expect(cover, isNotNull);
    expect(cover!.extension, 'webp');
    expect(cover.bytes, <int>[1, 2, 3]);
  });

  test('readCover extracts the first page of the first chapter', () async {
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{
        '002.jpg': <int>[2],
        '001.jpg': <int>[1],
      },
    );

    final cover = await source.readCover('Alpha');

    expect(cover, isNotNull);
    expect(cover!.bytes, <int>[1]);
    expect(cover.extension, 'jpg');
  });

  test('chapters expose parsed numbers, names and page counts', () async {
    await fixture.addArchiveChapter(
      'Hollow Lantern',
      'Hollow Lantern - Ch. 7.cbz',
      <String, List<int>?>{'001.jpg': null, '002.jpg': null},
    );

    final chapters = await source.chapters('Hollow Lantern');

    expect(chapters, hasLength(1));
    expect(chapters.single.key, 'Hollow Lantern - Ch. 7.cbz');
    expect(chapters.single.number, 7);
    expect(chapters.single.numberDisplay, '7');
    expect(chapters.single.pageCount, 2);
  });
}
