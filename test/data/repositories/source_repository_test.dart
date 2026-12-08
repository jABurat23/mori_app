import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/entities/source.dart';
import 'package:mori/domain/enums/source_kind.dart';
import 'package:mori/domain/exceptions/entity_not_found_exception.dart';
import 'package:mori/domain/exceptions/source_in_use_exception.dart';

import '../../support/repository_support.dart';

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late DriftSourceRepository sources;

  setUp(() {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));
    sources = DriftSourceRepository(db, clock: clock);
  });

  tearDown(() async {
    await db.close();
  });

  group('upsert and find', () {
    test('round-trips every field including JSON config', () async {
      final source = Source(
        id: 'local',
        displayName: 'Local Files',
        version: '2.1.0',
        kind: SourceKind.local,
        lang: 'en',
        enabled: false,
        config: const <String, Object?>{
          'root': r'C:\Manga',
          'recursive': true,
          'depth': 3,
        },
        installedAt: DateTime.utc(2026, 1, 2),
        updatedAt: DateTime.utc(2026, 3, 4),
      );

      await sources.upsert(source);

      final found = await sources.find('local');
      expect(found, isNotNull);
      expect(found!.displayName, 'Local Files');
      expect(found.version, '2.1.0');
      expect(found.kind, SourceKind.local);
      expect(found.lang, 'en');
      expect(found.enabled, isFalse);
      expect(found.config['root'], r'C:\Manga');
      expect(found.config['recursive'], isTrue);
      expect(found.config['depth'], 3);
      expect(found.installedAt, DateTime.utc(2026, 1, 2));
      expect(found.updatedAt, DateTime.utc(2026, 3, 4));
    });

    test('upsert replaces an existing row', () async {
      await sources.upsert(testSource());
      await sources.upsert(testSource(displayName: 'Renamed'));

      final all = await db.select(db.sources).get();
      expect(all, hasLength(1));
      expect(all.single.displayName, 'Renamed');
    });

    test('upsert does not resurrect or re-enable a disabled source', () async {
      await sources.upsert(testSource());
      await sources.setEnabled('local', enabled: false);

      clock.advance(const Duration(hours: 1));
      await sources.upsert(
        Source(
          id: 'local',
          displayName: 'Renamed',
          version: '2.0.0',
          kind: SourceKind.local,
          config: const <String, Object?>{'token': 'abc'},
          installedAt: DateTime.utc(2027),
          updatedAt: clock.now(),
        ),
      );

      final found = await sources.find('local');
      expect(found?.displayName, 'Renamed');
      expect(found?.version, '2.0.0');
      expect(found?.config['token'], 'abc');
      expect(found?.enabled, isFalse);
      expect(found?.installedAt, DateTime.utc(2026));
      expect(found?.updatedAt, clock.now());
    });

    test('ensureBuiltinSources installs local and mangadex once', () async {
      await sources.ensureBuiltinSources();

      final first = await db.select(db.sources).get();
      expect(first.map((row) => row.id).toSet(), <String>{'local', 'mangadex'});
      expect(first.every((row) => row.lang == 'all'), isTrue);
      expect(first.every((row) => row.enabled), isTrue);
      final installedAt = <String, int>{
        for (final row in first) row.id: row.installedAt,
      };

      clock.advance(const Duration(days: 1));
      await sources.ensureBuiltinSources();

      final second = await db.select(db.sources).get();
      expect(second, hasLength(2));
      for (final row in second) {
        expect(row.installedAt, installedAt[row.id]);
      }
    });

    test('ensureBuiltinSources leaves a disabled mangadex disabled', () async {
      await sources.ensureBuiltinSources();
      await sources.setEnabled('mangadex', enabled: false);

      clock.advance(const Duration(days: 1));
      await sources.ensureBuiltinSources();

      expect((await sources.find('mangadex'))?.enabled, isFalse);
      expect((await sources.find('local'))?.enabled, isTrue);
    });

    test('watchInstalled sorts by display name', () async {
      await sources.upsert(testSource(id: 'z', displayName: 'Zeta'));
      await sources.upsert(
        testSource(id: 'a', displayName: 'Alpha', kind: SourceKind.builtin),
      );

      final installed = await sources.watchInstalled().first;
      expect(installed.map((source) => source.id), <String>['a', 'z']);
    });

    test('find returns null for an unknown source', () async {
      expect(await sources.find('missing'), isNull);
    });
  });

  group('setEnabled', () {
    test('disabling hides the source without touching library data', () async {
      await sources.upsert(testSource());
      final library = DriftLibraryRepository(
        db,
        ids: SequentialIdGenerator(),
        clock: clock,
      );
      await library.add(
        const LibraryAddition(
          title: 'Solo Leveling',
          sourceId: 'local',
          sourceMangaKey: 'solo',
        ),
      );

      await sources.setEnabled('local', enabled: false);

      expect((await sources.find('local'))?.enabled, isFalse);
      expect(await db.select(db.mangaSources).get(), hasLength(1));
      expect(await db.select(db.libraryEntries).get(), hasLength(1));
      expect(await db.select(db.chapters).get(), isEmpty);
    });

    test('throws for an unknown source', () async {
      await expectLater(
        sources.setEnabled('missing', enabled: true),
        throwsA(isA<EntityNotFoundException>()),
      );
    });
  });

  group('remove', () {
    test('refuses to delete a source with library titles', () async {
      await sources.upsert(testSource());
      final library = DriftLibraryRepository(
        db,
        ids: SequentialIdGenerator(),
        clock: clock,
      );
      await library.add(
        const LibraryAddition(
          title: 'Solo Leveling',
          sourceId: 'local',
          sourceMangaKey: 'solo',
        ),
      );

      await expectLater(
        sources.remove('local'),
        throwsA(isA<SourceInUseException>()),
      );

      expect(await sources.find('local'), isNotNull);
      expect(await db.select(db.mangaSources).get(), hasLength(1));
      expect(await db.select(db.libraryEntries).get(), hasLength(1));
    });

    test('deletes an unreferenced source', () async {
      await sources.upsert(testSource());

      await sources.remove('local');

      expect(await sources.find('local'), isNull);
    });

    test('throws for an unknown source', () async {
      await expectLater(
        sources.remove('missing'),
        throwsA(isA<EntityNotFoundException>()),
      );
    });
  });
}
