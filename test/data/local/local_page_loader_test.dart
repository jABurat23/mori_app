import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mori/data/repositories/drift_settings_repository.dart';
import 'package:mori/data/sources/local/local_exceptions.dart';
import 'package:mori/data/sources/local/local_page_loader.dart';
import 'package:mori/domain/repositories/settings_repository.dart';
import 'package:path/path.dart' as p;

import '../../support/local_fixture.dart';
import '../../support/repository_support.dart';

void main() {
  late LocalFixture fixture;
  late LocalPageLoader loader;

  setUp(() async {
    fixture = await LocalFixture.create();
    final db = createTestDatabase();
    addTearDown(db.close);
    final settings = DriftSettingsRepository(
      db,
      clock: FixedClock(DateTime.utc(2026)),
    );
    await settings.set(settingsKeyLocalRoot, fixture.root.path);
    loader = LocalPageLoader(settingsRepository: settings);
  });

  tearDown(() async {
    await fixture.dispose();
  });

  test('loads a loose image by its file URI', () async {
    await fixture.addLooseChapter('Alpha', 'Chapter 1', <String>['001.jpg']);

    final bytes = await loader.load(
      localFilePageUrl(fixture.path('Alpha/Chapter 1/001.jpg')),
    );

    expect(bytes, LocalFixture.tinyPng);
  });

  test('loads an archive entry by its mori-archive URL', () async {
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{
        '001.jpg': <int>[1, 2, 3],
        '002.jpg': <int>[4, 5, 6],
      },
    );

    final bytes = await loader.load(
      localArchivePageUrl(fixture.path('Alpha/Chapter 1.cbz'), '002.jpg'),
    );

    expect(bytes, <int>[4, 5, 6]);
  });

  test('rejects ../ traversal out of the root', () async {
    final outside = File('${fixture.root.parent.path}/outside_secret.png');
    await outside.writeAsBytes(<int>[0]);
    addTearDown(() async {
      if (await outside.exists()) {
        await outside.delete();
      }
    });

    final traversal = localFilePageUrl(
      p.join(fixture.root.path, '..', 'outside_secret.png'),
    );
    await expectLater(
      loader.load(traversal),
      throwsA(isA<LocalPageAccessException>()),
    );
  });

  test('rejects a file outside the root on another drive path', () async {
    final other = await Directory.systemTemp.createTemp('mori_other_root_');
    addTearDown(() => other.delete(recursive: true));
    final file = File('${other.path}/page.png');
    await file.writeAsBytes(<int>[0]);

    await expectLater(
      loader.load(localFilePageUrl(file.path)),
      throwsA(isA<LocalPageAccessException>()),
    );
  });

  test('rejects an archive outside the root', () async {
    final other = await Directory.systemTemp.createTemp('mori_other_zip_');
    addTearDown(() => other.delete(recursive: true));
    final archive = File('${other.path}/Chapter 1.cbz');
    await archive.writeAsBytes(<int>[0]);

    await expectLater(
      loader.load(localArchivePageUrl(archive.path, '001.jpg')),
      throwsA(isA<LocalPageAccessException>()),
    );
  });

  test('rejects an oversize loose page over the 64 MiB cap', () async {
    final big = File(fixture.path('Alpha/Chapter 1/big.jpg'));
    await big.parent.create(recursive: true);
    final raf = await big.open(mode: FileMode.write);
    await raf.truncate(LocalPageLoader.maxPageBytes + 1);
    await raf.close();

    await expectLater(
      loader.load(localFilePageUrl(big.path)),
      throwsA(isA<LocalPageTooLargeException>()),
    );
  });

  test('rejects an archive entry name with .. segments', () async {
    await fixture.addArchiveChapter(
      'Alpha',
      'Chapter 1.cbz',
      <String, List<int>?>{'001.jpg': null},
    );

    await expectLater(
      loader.load(
        localArchivePageUrl(fixture.path('Alpha/Chapter 1.cbz'), '../001.jpg'),
      ),
      throwsA(isA<LocalPageAccessException>()),
    );
  });
}
