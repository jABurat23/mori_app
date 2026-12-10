import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_history_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/dev/demo_data.dart';
import 'package:mori/domain/read_models/library_card_stats.dart';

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
}
