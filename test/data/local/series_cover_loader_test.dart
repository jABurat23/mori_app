import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mori/data/local/series_cover_loader.dart';
import 'package:mori/data/sources/local/local_scan_result.dart';
import 'package:mori/data/sources/local/local_scanner.dart';
import 'package:mori/domain/sources/series_details.dart';

import '../../support/local_fixture.dart';

LocalSeriesScan _series(String key) => LocalSeriesScan(
  key: key,
  folderPath: '/fixture/$key',
  details: SeriesDetails(key: key, title: key),
  chapters: const <LocalChapterScan>[],
);

void main() {
  group('SeriesCoverLoader', () {
    test('reads each cover once and serves repeat loads from memory', () async {
      final reads = <String>[];
      final loader = SeriesCoverLoader(
        reader: (series) async {
          reads.add(series.key);
          return Uint8List.fromList(<int>[1, 2, 3]);
        },
      );

      await loader.load(_series('Alpha'));
      await loader.load(_series('Alpha'));

      expect(reads, <String>['Alpha']);
      expect(loader.cachedCount, 1);
    });

    test('does not read anything until a card asks for a cover', () async {
      var reads = 0;
      final loader = SeriesCoverLoader(
        reader: (_) async {
          reads++;
          return null;
        },
      );

      expect(reads, 0);
      expect(loader.cachedCount, 0);
      expect(loader.isCached('Alpha'), isFalse);
    });

    test('evicts the least recently used entry at capacity', () async {
      final reads = <String>[];
      final loader = SeriesCoverLoader(
        reader: (series) async {
          reads.add(series.key);
          return null;
        },
        capacity: 2,
      );

      await loader.load(_series('A'));
      await loader.load(_series('B'));
      // Touch A so B becomes the least recently used entry.
      await loader.load(_series('A'));
      await loader.load(_series('C'));

      expect(loader.isCached('A'), isTrue);
      expect(loader.isCached('B'), isFalse);
      expect(loader.isCached('C'), isTrue);
      expect(reads, <String>['A', 'B', 'C']);
    });

    test('passes a null cover through as the fallback signal', () async {
      final loader = SeriesCoverLoader(reader: (_) async => null);
      expect(await loader.load(_series('Alpha')), isNull);
    });

    test('keeps the requested thumbnail width at 300 px', () {
      expect(SeriesCoverLoader.decodeWidth, 300);
    });
  });

  group('readSeriesCoverOffThread', () {
    late LocalFixture fixture;

    setUp(() async {
      fixture = await LocalFixture.create();
    });

    tearDown(() async {
      await fixture.dispose();
    });

    test('reads a loose cover file', () async {
      await fixture.addCover('Alpha', 'cover.jpg', <int>[9, 8, 7]);
      final scan = const LocalScanner().scanSeries(fixture.root.path, 'Alpha')!;

      expect(await readSeriesCoverOffThread(scan), <int>[9, 8, 7]);
    });

    test('falls back to the first page of the first archive', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null, '002.jpg': null},
      );
      final scan = const LocalScanner().scanSeries(fixture.root.path, 'Alpha')!;

      expect(await readSeriesCoverOffThread(scan), LocalFixture.tinyPng);
    });

    test('returns null when the series has no pages at all', () async {
      await fixture.seriesDir('Alpha');
      final scan = const LocalScanner().scanSeries(fixture.root.path, 'Alpha')!;

      expect(await readSeriesCoverOffThread(scan), isNull);
    });
  });
}
