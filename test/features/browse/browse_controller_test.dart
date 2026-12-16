import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/app/providers/data_providers.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/core/database/connection.dart';
import 'package:mori/data/repositories/drift_chapter_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_settings_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/data/sources/local/local_layout.dart';
import 'package:mori/domain/repositories/settings_repository.dart';
import 'package:mori/domain/sources/folder_picker.dart';
import 'package:mori/features/browse/application/browse_providers.dart';

import '../../support/local_fixture.dart';
import '../../support/repository_support.dart';

/// A [FolderPicker] that returns one fixed answer and records its hint.
class _FakeFolderPicker implements FolderPicker {
  _FakeFolderPicker(this.path);

  String? path;
  String? lastInitialDirectory;
  int calls = 0;

  @override
  Future<String?> pickDirectory({String? initialDirectory}) async {
    calls++;
    lastInitialDirectory = initialDirectory;
    return path;
  }
}

void main() {
  late LocalFixture fixture;
  late Directory dataDir;
  late AppDatabase db;
  late FixedClock clock;
  late DriftLibraryRepository library;
  late DriftChapterRepository chapters;
  late DriftSettingsRepository settings;
  late _FakeFolderPicker picker;

  setUp(() async {
    fixture = await LocalFixture.create();
    dataDir = await Directory.systemTemp.createTemp('mori_browse_ctl_');
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));
    final ids = SequentialIdGenerator();
    library = DriftLibraryRepository(db, ids: ids, clock: clock);
    chapters = DriftChapterRepository(db, ids: ids, clock: clock);
    settings = DriftSettingsRepository(db, clock: clock);
    await DriftSourceRepository(db, clock: clock).ensureBuiltinSources();
    picker = _FakeFolderPicker(null);
  });

  tearDown(() async {
    await fixture.dispose();
    await dataDir.delete(recursive: true);
    await db.close();
  });

  /// The provider graph the Browse screen runs on, over the real database and
  /// the real `LocalSource`, so these tests exercise scan → add → link → refresh
  /// end to end instead of against mocks (`AGENTS.md` §8).
  ProviderContainer container() {
    final result = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        dataPathsProvider.overrideWithValue(DataPaths(dataDir)),
        clockProvider.overrideWithValue(clock),
        browseFolderPickerProvider.overrideWithValue(picker),
      ],
    );
    addTearDown(result.dispose);
    // Riverpod 3 disposes a provider that has no listener once the current
    // read finishes, and a StreamProvider that is disposed while loading never
    // completes `.future`. Holding a listener for the test's lifetime is what
    // keeps the folder stream (and therefore the controller) alive.
    final subscription = result.listen(
      browseControllerProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    addTearDown(subscription.close);
    return result;
  }

  /// Waits until the controller's snapshot satisfies [ready].
  ///
  /// The folder setting flows through a Drift `watch` stream, so a write lands
  /// one or two event-loop turns later; polling keeps the test deterministic
  /// without an arbitrary sleep.
  Future<BrowseSnapshot> waitFor(
    ProviderContainer container,
    bool Function(BrowseSnapshot snapshot) ready,
  ) async {
    for (var attempt = 0; attempt < 200; attempt++) {
      final value = container.read(browseControllerProvider).value;
      if (value != null && ready(value)) return value;
      await pumpEventQueue(times: 5);
    }
    fail('the Browse snapshot never became ready');
  }

  group('BrowseController', () {
    test('reports an empty scan while no folder is configured', () async {
      final provider = container();

      final snapshot = await provider.read(browseControllerProvider.future);

      expect(snapshot.result.series, isEmpty);
      expect(snapshot.isRefreshing, isFalse);
      expect(snapshot.scannedAt, clock.now());
    });

    test('lists every series in the configured folder, read-only', () async {
      await settings.set(settingsKeyLocalRoot, fixture.root.path);
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      await fixture.addLooseChapter('Beta', 'Chapter 1', <String>['001.png']);
      final provider = container();

      final snapshot = await provider.read(browseControllerProvider.future);

      expect(snapshot.result.series.map((series) => series.key), <String>[
        'Alpha',
        'Beta',
      ]);
      expect(await library.watchLibrary().first, isEmpty);
    });

    test('changeFolder does nothing when the picker is cancelled', () async {
      final provider = container();
      await provider.read(browseControllerProvider.future);
      picker.path = null;

      final change = await provider
          .read(browseControllerProvider.notifier)
          .changeFolder();

      expect(change, BrowseFolderChange.cancelled);
      expect(picker.calls, 1);
      expect(await settings.get(settingsKeyLocalRoot), isNull);
    });

    test('changeFolder rejects a path that is not a directory', () async {
      final provider = container();
      await provider.read(browseControllerProvider.future);
      final file = File('${fixture.root.path}/not-a-folder.txt');
      await file.writeAsString('x');
      picker.path = file.path;

      final change = await provider
          .read(browseControllerProvider.notifier)
          .changeFolder();

      expect(change, BrowseFolderChange.invalid);
      expect(await settings.get(settingsKeyLocalRoot), isNull);
    });

    test('changeFolder persists a readable folder and rescans', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      final provider = container();
      await provider.read(browseControllerProvider.future);
      picker.path = fixture.root.path;

      final change = await provider
          .read(browseControllerProvider.notifier)
          .changeFolder();
      expect(change, BrowseFolderChange.saved);
      expect(await settings.get(settingsKeyLocalRoot), fixture.root.path);

      final snapshot = await waitFor(
        provider,
        (value) => value.result.series.isNotEmpty,
      );
      expect(snapshot.result.series.single.key, 'Alpha');
    });

    test('changeFolder passes the current folder as the picker hint', () async {
      await settings.set(settingsKeyLocalRoot, fixture.root.path);
      final provider = container();
      await provider.read(browseControllerProvider.future);
      picker.path = null;

      await provider.read(browseControllerProvider.notifier).changeFolder();

      expect(picker.lastInitialDirectory, fixture.root.path);
    });

    test('refresh is a no-op without a folder', () async {
      final provider = container();
      await provider.read(browseControllerProvider.future);

      final outcome = await provider
          .read(browseControllerProvider.notifier)
          .refresh();

      expect(outcome, isNull);
    });

    test('refresh scans and syncs the linked series', () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      await settings.set(settingsKeyLocalRoot, fixture.root.path);
      final provider = container();
      await provider.read(browseControllerProvider.future);
      final service = provider.read(localLibraryServiceProvider);
      await service.addSeries('Alpha');

      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 2.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      final outcome = await provider
          .read(browseControllerProvider.notifier)
          .refresh();

      expect(outcome, isNotNull);
      expect(outcome!.refresh.linkedSeries, 1);
      expect(outcome.refresh.updatedSeries, 1);
      expect(outcome.refresh.insertedChapters, 1);
      expect(outcome.scan.series.single.chapters, hasLength(2));
      // And the grid the user sees is the new scan, not the old one.
      final snapshot = provider.read(browseControllerProvider);
      expect(snapshot.value?.result.series.single.chapters, hasLength(2));
      expect(snapshot.value?.isRefreshing, isFalse);
    });

    test(
      'an added series appears in the linked keys used for the badge',
      () async {
        await fixture.addArchiveChapter(
          'Alpha',
          'Chapter 1.cbz',
          <String, List<int>?>{'001.jpg': null},
        );
        await settings.set(settingsKeyLocalRoot, fixture.root.path);
        final provider = container();
        await provider.read(browseControllerProvider.future);

        await provider.read(localLibraryServiceProvider).addSeries('Alpha');

        // A bare read drops the stream provider while it is still loading;
        // hold a listener so `.future` can complete.
        final subscription = provider.listen(
          browseLinkedKeysProvider,
          (previous, next) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);
        final keys = await provider.read(browseLinkedKeysProvider.future);
        expect(keys, contains('Alpha'));
        // The key is the source's own key, and it belongs to the local source.
        final link =
            (await library
                    .watchLinks(
                      (await library.watchLibrary().first).single.manga.id,
                    )
                    .first)
                .single;
        expect(link.sourceId, LocalLayout.sourceId);
        expect(link.sourceMangaKey, 'Alpha');
        // The chapters really landed, one per archive.
        expect(await chapters.chaptersFor(link.id), hasLength(1));
      },
    );
  });
}
