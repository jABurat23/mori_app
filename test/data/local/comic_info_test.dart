import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mori/data/sources/local/comic_info_parser.dart';
import 'package:mori/data/sources/local/local_scanner.dart';

import '../../support/local_fixture.dart';

const String _seriesComicInfo = '''
<ComicInfo>
  <Series>Hollow Lantern</Series>
  <Summary>A quiet horror story.</Summary>
  <Writer>Jane Doe</Writer>
  <Penciller>John Roe</Penciller>
  <Genre>Horror, Mystery</Genre>
  <Year>2021</Year>
</ComicInfo>
''';

void main() {
  late LocalFixture fixture;
  const scanner = LocalScanner();

  setUp(() async {
    fixture = await LocalFixture.create();
  });

  tearDown(() async {
    await fixture.dispose();
  });

  test('a valid series ComicInfo.xml maps onto the details', () async {
    await fixture.writeSeriesComicInfo('Hollow Lantern', _seriesComicInfo);
    await fixture.addArchiveChapter(
      'Hollow Lantern',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );

    final result = await scanner.scanRoot(fixture.root.path);
    final details = result.series.single.details;

    expect(details.title, 'Hollow Lantern');
    expect(details.description, 'A quiet horror story.');
    expect(details.author, 'Jane Doe');
    expect(details.artist, 'John Roe');
    expect(details.genres, <String>['Horror', 'Mystery']);
    expect(details.year, 2021);
    // Series equals the folder name, so no alt title is invented.
    expect(details.altTitles, isEmpty);
  });

  test('a differing ComicInfo Series becomes an alt title', () async {
    await fixture.writeSeriesComicInfo(
      'Hollow Lantern',
      _seriesComicInfo.replaceAll(
        '<Series>Hollow Lantern</Series>',
        '<Series>Utsuro no Andon</Series>',
      ),
    );
    await fixture.addArchiveChapter(
      'Hollow Lantern',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );

    final result = await scanner.scanRoot(fixture.root.path);

    expect(result.series.single.details.title, 'Hollow Lantern');
    expect(result.series.single.details.altTitles, <String>['Utsuro no Andon']);
  });

  test(
    'malformed ComicInfo.xml is ignored and the scan still succeeds',
    () async {
      await fixture.writeSeriesComicInfo(
        'Hollow Lantern',
        '<ComicInfo><Series>broken',
      );
      await fixture.addArchiveChapter(
        'Hollow Lantern',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );

      final result = await scanner.scanRoot(fixture.root.path);
      final details = result.series.single.details;

      expect(details.description, isNull);
      expect(details.author, isNull);
      expect(result.series.single.chapters, hasLength(1));
    },
  );

  test('a ComicInfo.xml over 1 MiB is ignored', () async {
    final oversized =
        '<ComicInfo><Summary>${'x' * (1024 * 1024)}</Summary></ComicInfo>';
    await fixture.writeSeriesComicInfo('Hollow Lantern', oversized);
    await fixture.addArchiveChapter(
      'Hollow Lantern',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );

    final result = await scanner.scanRoot(fixture.root.path);

    expect(result.series.single.details.description, isNull);
  });

  test(
    'series metadata falls back to the first chapter archive ComicInfo',
    () async {
      await fixture.addArchiveChapter(
        'Hollow Lantern',
        'Chapter 1.cbz',
        <String, List<int>?>{
          'ComicInfo.xml': _seriesComicInfo.codeUnits,
          '001.jpg': null,
        },
      );

      final result = await scanner.scanRoot(fixture.root.path);
      final details = result.series.single.details;

      expect(details.description, 'A quiet horror story.');
      expect(details.year, 2021);
    },
  );

  test(
    'chapter ComicInfo overrides title, number, volume and language',
    () async {
      const chapterComicInfo = '''
<ComicInfo>
  <Title>The Return</Title>
  <Number>12.5</Number>
  <Volume>3</Volume>
  <LanguageISO>ja</LanguageISO>
</ComicInfo>
''';
      await fixture.addArchiveChapter(
        'Hollow Lantern',
        'Chapter 99.cbz',
        <String, List<int>?>{
          'ComicInfo.xml': chapterComicInfo.codeUnits,
          '001.jpg': null,
        },
      );

      final result = await scanner.scanRoot(fixture.root.path);
      final chapter = result.series.single.chapters.single.remote;

      expect(chapter.number, 12.5);
      expect(chapter.numberDisplay, '12.5');
      expect(chapter.title, 'The Return');
      expect(chapter.volume, '3');
      expect(chapter.lang, 'ja');
    },
  );

  test('parseComicInfoBytes never throws on garbage', () {
    expect(
      parseComicInfoBytes(Uint8List.fromList(<int>[0, 1, 2, 3, 255])),
      isNull,
    );
    expect(parseComicInfoBytes(Uint8List(0)), isNull);
  });
}
