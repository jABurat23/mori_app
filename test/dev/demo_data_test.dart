import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/core/database/connection.dart';
import 'package:mori/data/repositories/drift_history_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_settings_repository.dart';
import 'package:mori/dev/demo_data.dart';
import 'package:mori/domain/read_models/library_card_stats.dart';
import 'package:mori/domain/repositories/settings_repository.dart';
import 'package:path/path.dart' as p;

import '../support/repository_support.dart';

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late SequentialIdGenerator ids;

  setUp(() {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
    ids = SequentialIdGenerator(prefix: 'demo');
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'seeds the ten titles once and leaves one copy on a second run',
    () async {
      expect(await seedDemoDatabase(db, clock: clock, ids: ids), isTrue);
      expect(await seedDemoDatabase(db, clock: clock, ids: ids), isFalse);

      final library = DriftLibraryRepository(db, ids: ids, clock: clock);
      final items = await library.watchLibrary().first;
      expect(items, hasLength(10));
      expect(items.where((item) => item.entry.isFavorite), hasLength(3));

      final links =
          await (db.select(db.mangaSources)..where(
                (t) => t.mangaId.equals(
                  items
                      .firstWhere(
                        (item) => item.manga.title == 'Paper Tigers of Lowtide',
                      )
                      .manga
                      .id,
                ),
              ))
              .get();
      expect(links, hasLength(2));
    },
  );

  test('card stats and continue reading are sensible for the seeded library', () async {
    await seedDemoDatabase(db, clock: clock, ids: ids);

    final library = DriftLibraryRepository(db, ids: ids, clock: clock);
    final items = await library.watchLibrary().first;
    final stats = await library.watchCardStats().first;

    LibraryCardStats statsFor(String title) =>
        stats[items.firstWhere((item) => item.manga.title == title).manga.id]!;

    expect(statsFor('Hollow Lantern').totalChapters, 42);
    expect(statsFor('Hollow Lantern').readChapters, 12);
    expect(statsFor('Salt & Static').totalChapters, 120);
    expect(statsFor('Salt & Static').readChapters, 120);
    expect(statsFor('The Ninth Orchard').totalChapters, 18);
    expect(statsFor('The Ninth Orchard').readChapters, 0);
    // The primary link has 36 chapters; the second has 12, so the total is 36.
    expect(statsFor('Paper Tigers of Lowtide').totalChapters, 36);

    final history = DriftHistoryRepository(db);
    final continueEntries = await history.watchContinueReading().first;
    expect(continueEntries, isNotEmpty);
    expect(continueEntries.length, lessThanOrEqualTo(20));
    expect(continueEntries.first.mangaId, isNotEmpty);
  });

  test('demo local library seeds six series with real PNG pages', () async {
    final temp = await Directory.systemTemp.createTemp('mori_demo_local_');
    addTearDown(() => temp.delete(recursive: true));
    final paths = DataPaths(temp);

    final root = await seedDemoLocalLibrary(db, paths: paths, clock: clock);
    expect(root, p.join(temp.path, demoLocalLibraryFolderName));

    final seriesDirs = Directory(root!)
        .listSync()
        .whereType<Directory>()
        .toList();
    expect(seriesDirs, hasLength(6));
    expect(
      await File(p.join(root, 'The Ninth Orchard', 'ComicInfo.xml')).exists(),
      isTrue,
    );
    expect(
      await File(p.join(root, 'Paper Tide', 'cover.jpg')).exists(),
      isTrue,
    );
    expect(
      await File(p.join(root, 'Hollow Lantern', 'Chapter 1.cbz')).exists(),
      isTrue,
    );

    // PNG header check: signature plus 400x600 IHDR dimensions.
    final pageFile = File(
      p.join(root, 'Salt & Static', 'Chapter 1', '001.png'),
    );
    final png = await pageFile.readAsBytes();
    expect(png.sublist(0, 8), <int>[137, 80, 78, 71, 13, 10, 26, 10]);
    int u32(int offset) =>
        (png[offset] << 24) |
        (png[offset + 1] << 16) |
        (png[offset + 2] << 8) |
        png[offset + 3];
    expect(u32(16), 400);
    expect(u32(20), 600);

    // Pixel check: inflate IDAT and confirm filter-0 rows of one solid colour.
    final idat = BytesBuilder();
    var offset = 8;
    while (offset < png.length) {
      final length = u32(offset);
      final type = String.fromCharCodes(png.sublist(offset + 4, offset + 8));
      if (type == 'IDAT') {
        idat.add(png.sublist(offset + 8, offset + 8 + length));
      }
      offset += 12 + length;
    }
    final raw = ZLibDecoder().convert(idat.toBytes());
    expect(raw, hasLength(600 * (1 + 400 * 4)));
    expect(raw[0], 0);
    expect(raw.sublist(1, 5), raw.sublist(raw.length - 4));
    for (var y = 0; y < 600; y++) {
      expect(raw[y * (1 + 400 * 4)], 0);
    }

    // The demo database preselects the folder as the local root.
    final settings = DriftSettingsRepository(db, clock: clock);
    expect(await settings.get(settingsKeyLocalRoot), root);

    // Idempotent: a second seed changes nothing on disk.
    final before = await pageFile.readAsBytes();
    expect(await seedDemoLocalLibrary(db, paths: paths, clock: clock), root);
    expect(await pageFile.readAsBytes(), before);
  });
}
