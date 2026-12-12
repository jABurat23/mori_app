import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/commands/source_link_addition.dart';
import 'package:mori/domain/enums/manga_source_status.dart';
import 'package:mori/domain/exceptions/entity_not_found_exception.dart';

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

  Future<String> addTitle(String key, {bool secondSource = false}) async {
    final item = await library.add(
      LibraryAddition(
        title: 'Title $key',
        sourceId: 'local',
        sourceMangaKey: key,
      ),
    );
    if (secondSource) {
      await library.linkSource(
        SourceLinkAddition(
          mangaId: item.manga.id,
          sourceId: 'mangadex',
          sourceMangaKey: 'md-$key',
        ),
      );
    }
    return item.manga.id;
  }

  group('watchLinks (step 0b: the Sources dialog method)', () {
    test('returns every link of the title in stable id order', () async {
      final mangaId = await addTitle('a', secondSource: true);
      final otherId = await addTitle('b');

      final links = await library.watchLinks(mangaId).first;

      expect(links, hasLength(2));
      expect(links.map((l) => l.sourceId), <String>['local', 'mangadex']);
      expect(
        links.map((l) => l.id).toList(),
        <String>[...links.map((l) => l.id)]..sort(),
      );
      expect(links.every((l) => l.mangaId == mangaId), isTrue);

      final otherLinks = await library.watchLinks(otherId).first;
      expect(otherLinks.single.sourceMangaKey, 'b');
    });

    test('re-emits when a link is added', () async {
      final mangaId = await addTitle('a');
      final emissions = <int>[];
      final subscription = library
          .watchLinks(mangaId)
          .listen((links) => emissions.add(links.length));

      await Future<void>.delayed(Duration.zero);
      await library.linkSource(
        SourceLinkAddition(
          mangaId: mangaId,
          sourceId: 'mangadex',
          sourceMangaKey: 'md-a',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      await subscription.cancel();

      expect(emissions, <int>[1, 2]);
    });
  });

  group('setLinkStatus', () {
    test('sets ok, stale and unavailable', () async {
      final mangaId = await addTitle('a');
      final linkId = (await library.watchLinks(mangaId).first).single.id;

      await library.setLinkStatus(linkId, MangaSourceStatus.unavailable);
      expect(
        (await library.watchLinks(mangaId).first).single.status,
        MangaSourceStatus.unavailable,
      );

      await library.setLinkStatus(linkId, MangaSourceStatus.stale);
      expect(
        (await library.watchLinks(mangaId).first).single.status,
        MangaSourceStatus.stale,
      );

      await library.setLinkStatus(linkId, MangaSourceStatus.ok);
      expect(
        (await library.watchLinks(mangaId).first).single.status,
        MangaSourceStatus.ok,
      );
    });

    test('throws EntityNotFoundException for an unknown link', () async {
      await expectLater(
        library.setLinkStatus('no-such-link', MangaSourceStatus.ok),
        throwsA(isA<EntityNotFoundException>()),
      );
    });
  });

  group('setCoverPath', () {
    test('sets and clears the snapshotted cover path', () async {
      final mangaId = await addTitle('a');

      await library.setCoverPath(mangaId, r'C:\covers\x.jpg');
      expect(
        (await library.find(mangaId))!.manga.coverPath,
        r'C:\covers\x.jpg',
      );

      await library.setCoverPath(mangaId, null);
      expect((await library.find(mangaId))!.manga.coverPath, isNull);
    });

    test('throws EntityNotFoundException for an unknown title', () async {
      await expectLater(
        library.setCoverPath('no-such-title', r'C:\covers\x.jpg'),
        throwsA(isA<EntityNotFoundException>()),
      );
    });
  });
}
