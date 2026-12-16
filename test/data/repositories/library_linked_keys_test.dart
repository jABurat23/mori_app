import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';

import '../../support/repository_support.dart';

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late DriftLibraryRepository library;

  setUp(() async {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));
    library = DriftLibraryRepository(
      db,
      ids: SequentialIdGenerator(),
      clock: clock,
    );
    await DriftSourceRepository(db, clock: clock).ensureBuiltinSources();
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> addTitle(
    String key, {
    String sourceId = 'local',
    String title = 'Title',
  }) async {
    final item = await library.add(
      LibraryAddition(
        title: '$title $key',
        sourceId: sourceId,
        sourceMangaKey: key,
      ),
    );
    return item.manga.id;
  }

  group('watchLinkedKeys', () {
    test('starts empty when nothing is linked', () async {
      expect(await library.watchLinkedKeys('local').first, isEmpty);
    });

    test('contains the key of an added title', () async {
      await addTitle('Alpha');

      expect(await library.watchLinkedKeys('local').first, <String>{'Alpha'});
    });

    test('drops the key again after the link is unlinked', () async {
      final mangaId = await addTitle('Alpha');
      final emissions = <Set<String>>[];
      final subscription = library
          .watchLinkedKeys('local')
          .listen(emissions.add);

      await pumpEventQueue();
      expect(emissions.last, <String>{'Alpha'});

      final link = (await library.watchLinks(mangaId).first).single;
      await library.unlinkSource(link.id);
      await pumpEventQueue();

      expect(emissions.last, isEmpty);
      await subscription.cancel();
    });

    test('ignores keys linked through another source', () async {
      await addTitle('Alpha');
      await addTitle('md-one', sourceId: 'mangadex');

      expect(await library.watchLinkedKeys('local').first, <String>{'Alpha'});
      expect(await library.watchLinkedKeys('mangadex').first, <String>{
        'md-one',
      });
    });

    test('re-emits when a title is removed', () async {
      final mangaId = await addTitle('Alpha');
      final emissions = <Set<String>>[];
      final subscription = library
          .watchLinkedKeys('local')
          .listen(emissions.add);

      await pumpEventQueue();
      await library.remove(mangaId);
      await pumpEventQueue();

      expect(emissions.last, isEmpty);
      await subscription.cancel();
    });
  });
}
