import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mori/data/sources/local/local_scanner.dart';

import '../../support/local_fixture.dart';

void main() {
  late LocalFixture fixture;
  const scanner = LocalScanner();

  setUp(() async {
    fixture = await LocalFixture.create();
  });

  tearDown(() async {
    await fixture.dispose();
  });

  test('scan finds series and chapters in cbz, zip, image folder and '
      'mixed-case layouts', () async {
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null, '002.jpg': null},
    );
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 2.ZIP',
      <String, List<int>?>{'001.png': null},
    );
    await fixture.addLooseChapter('Alpha', 'Chapter 3', <String>[
      '001.jpg',
      '002.JPG',
    ]);
    await fixture.addArchiveChapter('Beta', 'c001.cbz', <String, List<int>?>{
      'p1.webp': null,
    });

    final result = await scanner.scanRoot(fixture.root.path);

    expect(result.problems, isEmpty);
    expect(result.series.map((s) => s.key), <String>['Alpha', 'Beta']);

    final alpha = result.series.first;
    expect(alpha.chapters.map((c) => c.key), <String>[
      'Chapter 1.cbz',
      'Chapter 2.ZIP',
      'Chapter 3',
    ]);
    expect(alpha.chapters.map((c) => c.pageCount), <int>[2, 1, 2]);
    expect(alpha.chapters.map((c) => c.remote.number), <double?>[1, 2, 3]);

    expect(result.series.last.chapters.single.remote.number, 1);
  });

  test('scan ignores unsupported files and counts them', () async {
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );
    await fixture.writeText('Alpha/notes.txt', 'hello');
    await fixture.writeText('Alpha/Chapter 2.cbr', 'rar bytes');
    await fixture.writeText('Alpha/Chapter 3.pdf', 'pdf bytes');
    await fixture.writeText('Alpha/extras.avif', 'avif bytes');

    final result = await scanner.scanRoot(fixture.root.path);

    expect(result.series.single.chapters, hasLength(1));
    expect(result.ignoredFiles, 4);
  });

  test('hidden and system folders are skipped at every level', () async {
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );
    await fixture.addArchiveChapter(
      '.hidden',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );
    await fixture.addArchiveChapter(
      r'$RECYCLE.BIN',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );
    await fixture.addArchiveChapter(
      'System Volume Information',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );
    await fixture.addArchiveChapter(
      '@eaDir',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );
    await fixture.addArchiveChapter(
      'Alpha/.secret',
      'Chapter 9.cbz',
      <String, List<int>?>{'001.jpg': null},
    );

    final result = await scanner.scanRoot(fixture.root.path);

    expect(result.series.map((s) => s.key), <String>['Alpha']);
    expect(result.series.single.chapters.map((c) => c.key), <String>[
      'Chapter 1.cbz',
    ]);
  });

  test(
    'a corrupt archive becomes a problem and the rest still scans',
    () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      await fixture.addCorruptArchive('Alpha', 'Chapter 2.cbz');
      await fixture.addArchiveChapter(
        'Beta',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );

      final result = await scanner.scanRoot(fixture.root.path);

      expect(result.problems, hasLength(1));
      expect(result.problems.single.path, endsWith('Chapter 2.cbz'));
      expect(result.problems.single.reason, isNotEmpty);
      expect(result.series.map((s) => s.key), <String>['Alpha', 'Beta']);
      expect(result.series.first.chapters.map((c) => c.key), <String>[
        'Chapter 1.cbz',
      ]);
    },
  );

  test('directory symlinks are not followed', () async {
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );
    // A real series outside the root, linked in as if it were inside.
    final outside = await Directory.systemTemp.createTemp('mori_outside_');
    addTearDown(() => outside.delete(recursive: true));
    final outsideSeries = Directory('${outside.path}/Beta');
    await outsideSeries.create(recursive: true);
    await File('${outsideSeries.path}/Chapter 1.cbz')
        .writeAsBytes(LocalFixture.tinyPng);

    try {
      await Link('${fixture.root.path}/Beta').create(outsideSeries.path);
    } on FileSystemException catch (error) {
      // ignore: avoid_print — the skip reason must be visible in test output
      print('SKIP directory symlinks are not followed: $error');
      return;
    }

    final result = await scanner.scanRoot(fixture.root.path);

    expect(result.series.map((s) => s.key), <String>['Alpha']);
  });

  test('nested volume folders produce slash-separated chapter keys', () async {
    await fixture.addArchiveChapter(
      'Alpha',
      'Vol 1/Ch 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );
    await fixture.addArchiveChapter(
      'Alpha',
      'Vol 1/Ch 2.cbz',
      <String, List<int>?>{'001.jpg': null},
    );

    final result = await scanner.scanRoot(fixture.root.path);

    expect(result.series.single.chapters.map((c) => c.key), <String>[
      'Vol 1/Ch 1.cbz',
      'Vol 1/Ch 2.cbz',
    ]);
    expect(
      result.series.single.chapters.map((c) => c.remote.numberDisplay),
      <String>['1', '2'],
    );
  });

  test('chapter publishedAt is the file last-modified time', () async {
    final file = await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );
    final stamp = DateTime.utc(2024, 3, 5, 6, 7, 8);
    await file.setLastModified(stamp);

    final result = await scanner.scanRoot(fixture.root.path);

    expect(result.series.single.chapters.single.publishedAt, stamp);
  });
}
