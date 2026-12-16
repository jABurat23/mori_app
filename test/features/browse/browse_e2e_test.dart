import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/app/providers/data_providers.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/core/database/connection.dart';
import 'package:mori/data/local/series_cover_loader.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/exceptions/library_entry_exists_exception.dart';
import 'package:mori/domain/sources/folder_picker.dart';
import 'package:mori/features/browse/application/browse_providers.dart';
import 'package:mori/features/library/application/library_providers.dart';

import '../../support/local_fixture.dart';
import '../../support/repository_support.dart';

/// A [FolderPicker] that answers with one fixed path and records its hint.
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
  late _FakeFolderPicker picker;

  setUp(() async {
    fixture = await LocalFixture.create();
    dataDir = await Directory.systemTemp.createTemp('mori_browse_e2e_');
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));
    await DriftSourceRepository(db, clock: clock).ensureBuiltinSources();
    picker = _FakeFolderPicker(null);
  });

  tearDown(() async {
    await fixture.dispose();
    await dataDir.delete(recursive: true);
    await db.close();
  });

  /// The real provider graph over the in-memory database: real repositories,
  /// real `LocalSource`/`LocalLibraryService`, a fake folder picker, and a
  /// synchronous cover-reader override (covers are not under test here).
  ProviderContainer container() {
    final result = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        dataPathsProvider.overrideWithValue(DataPaths(dataDir)),
        clockProvider.overrideWithValue(clock),
        browseFolderPickerProvider.overrideWithValue(picker),
        browseCoverLoaderProvider.overrideWithValue(
          SeriesCoverLoader(reader: (_) async => null),
        ),
      ],
    );
    addTearDown(result.dispose);
    // Hold listeners for the test's lifetime: Riverpod 3 disposes a
    // listener-less provider after a bare read, and a stream provider
    // disposed while loading never completes `.future`.
    final controllerSub = result.listen(
      browseControllerProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    final linkedSub = result.listen(
      browseLinkedKeysProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    final itemsSub = result.listen(
      libraryItemsProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    final statsSub = result.listen(
      cardStatsProvider,
      (previous, next) {},
      fireImmediately: true,
    );
    addTearDown(controllerSub.close);
    addTearDown(linkedSub.close);
    addTearDown(itemsSub.close);
    addTearDown(statsSub.close);
    return result;
  }

  /// Polls [read] until it yields a value satisfying [ready].
  Future<T> poll<T>(
    T? Function() read,
    bool Function(T value) ready,
    String what,
  ) async {
    for (var attempt = 0; attempt < 200; attempt++) {
      final value = read();
      if (value != null && ready(value)) return value;
      await pumpEventQueue(times: 5);
    }
    fail('timed out waiting for $what');
  }

  test(
    'pick folder -> list -> add Reading -> library stats -> linked keys -> '
    'second add refused -> refresh reports the new chapter and stats move',
    () async {
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 1.cbz',
        <String, List<int>?>{'001.jpg': null, '002.jpg': null},
      );
      await fixture.addLooseChapter('Beta', 'Chapter 1', <String>['001.png']);
      picker.path = fixture.root.path;

      final provider = container();
      final controller = provider.read(browseControllerProvider.notifier);
      await provider.read(browseControllerProvider.future);

      // Pick: the folder is persisted and the grid lists both series.
      expect(await controller.changeFolder(), BrowseFolderChange.saved);
      expect(picker.calls, 1);
      final snapshot = await poll(
        () => provider.read(browseControllerProvider).value,
        (value) => value.result.series.length == 2,
        'the picked folder to list in Browse',
      );
      expect(snapshot.result.series.map((series) => series.key), <String>[
        'Alpha',
        'Beta',
      ]);
      expect(
        snapshot.result.series.firstWhere((s) => s.key == 'Alpha').chapters,
        hasLength(1),
      );

      // Add Alpha on the Reading shelf through the real service.
      final service = provider.read(localLibraryServiceProvider);
      final added = await service.addSeries(
        'Alpha',
        status: LibraryStatus.reading,
      );

      // The Library provider holds it on Reading, not the default shelf.
      final items = await poll(
        () => provider.read(libraryItemsProvider).value,
        (value) => value.isNotEmpty,
        'the added title to reach the Library provider',
      );
      expect(items, hasLength(1));
      final item = items.single;
      expect(item.manga.id, added.mangaId);
      expect(item.manga.title, 'Alpha');
      expect(item.entry.status, LibraryStatus.reading);
      final counts = await poll(
        () => provider.read(libraryTabCountsProvider),
        (value) => value[LibraryTab.reading] == 1,
        'the Reading tab count to include the added title',
      );
      expect(counts[LibraryTab.planToRead], 0);

      // Chapter stats: one archive chapter, nothing read yet.
      final stats = await poll(
        () => provider.read(cardStatsProvider).value,
        (value) => value.containsKey(item.manga.id),
        'card stats for the added title',
      );
      expect(stats[item.manga.id]!.totalChapters, 1);
      expect(stats[item.manga.id]!.readChapters, 0);
      expect(stats[item.manga.id]!.unreadChapters, 1);

      // The Browse badge source now contains the series key.
      final linked = await poll(
        () => provider.read(browseLinkedKeysProvider).value,
        (value) => value.contains('Alpha'),
        'the linked keys to contain Alpha',
      );
      expect(linked, contains('Alpha'));

      // A second add of the same series is refused, not duplicated.
      await expectLater(
        service.addSeries('Alpha', status: LibraryStatus.reading),
        throwsA(isA<LibraryEntryExistsException>()),
      );
      final afterRefusal = await poll(
        () => provider.read(libraryItemsProvider).value,
        (value) => value.isNotEmpty,
        'the library to stay settled after the refused add',
      );
      expect(afterRefusal, hasLength(1));

      // A new chapter file appears; Refresh reports it and stats move.
      await fixture.addArchiveChapter(
        'Alpha',
        'Chapter 2.cbz',
        <String, List<int>?>{'001.jpg': null},
      );
      final outcome = await controller.refresh();
      expect(outcome, isNotNull);
      expect(outcome!.refresh.linkedSeries, 1);
      expect(outcome.refresh.insertedChapters, 1);
      expect(
        outcome.scan.series
            .firstWhere((series) => series.key == 'Alpha')
            .chapters,
        hasLength(2),
      );

      final updatedStats = await poll(
        () => provider.read(cardStatsProvider).value,
        (value) => value[item.manga.id]?.totalChapters == 2,
        'card stats to count the refreshed chapter',
      );
      expect(updatedStats[item.manga.id]!.totalChapters, 2);
      expect(updatedStats[item.manga.id]!.unreadChapters, 2);

      // Still the same single Reading entry; Beta was never added.
      final finalItems = provider.read(libraryItemsProvider).value;
      expect(finalItems, hasLength(1));
      expect(finalItems!.single.entry.status, LibraryStatus.reading);
    },
  );
}
