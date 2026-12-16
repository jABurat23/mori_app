import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/providers/data_providers.dart';
import 'package:mori/app/theme/app_theme.dart';
import 'package:mori/core/database/connection.dart';
import 'package:mori/data/local/local_library_service.dart';
import 'package:mori/data/local/series_cover_loader.dart';
import 'package:mori/data/sources/local/local_scan_result.dart';
import 'package:mori/data/sources/local/local_source.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/read_models/add_series_result.dart';
import 'package:mori/domain/read_models/duplicate_hint.dart';
import 'package:mori/domain/repositories/settings_repository.dart';
import 'package:mori/domain/sources/folder_picker.dart';
import 'package:mori/domain/sources/remote_chapter.dart';
import 'package:mori/domain/sources/series_details.dart';
import 'package:mori/features/browse/application/browse_providers.dart';
import 'package:mori/features/browse/presentation/browse_screen.dart';

import '../support/repository_support.dart';
import 'library_harness.dart';

/// One scanned series with [chapters] real chapter entries, for Browse tests.
LocalSeriesScan browseSeries(String key, {String? title, int chapters = 2}) {
  return LocalSeriesScan(
    key: key,
    folderPath: '/library/$key',
    details: SeriesDetails(key: key, title: title ?? key),
    chapters: <LocalChapterScan>[
      for (var index = 1; index <= chapters; index++)
        LocalChapterScan(
          key: 'Chapter $index.cbz',
          absolutePath: '/library/$key/Chapter $index.cbz',
          isArchive: true,
          name: 'Chapter $index',
          pageCount: 1,
          publishedAt: null,
          remote: RemoteChapter(
            key: 'ch-$index',
            name: 'Chapter $index',
            numberDisplay: '$index',
            number: index.toDouble(),
          ),
        ),
    ],
  );
}

/// A scan result over [series].
LocalScanResult browseScan(
  List<LocalSeriesScan> series, {
  int ignoredFiles = 0,
}) {
  return LocalScanResult(
    series: series,
    problems: const <LocalProblem>[],
    ignoredFiles: ignoredFiles,
  );
}

/// The whole Browse controller, replaced at the `build` boundary.
///
/// The screen's contract is "render this snapshot"; the real controller is
/// exercised end to end against a database in
/// `test/features/browse/browse_controller_test.dart`, so a widget test does
/// not need a database to see the grid.
class FakeBrowseController extends BrowseController {
  FakeBrowseController({
    this.snapshot,
    this.pending = false,
    this.error,
    this.refreshResult,
    this.changeResult = BrowseFolderChange.cancelled,
  });

  final BrowseSnapshot? snapshot;
  final bool pending;
  final Object? error;
  final BrowseRefreshOutcome? refreshResult;
  final BrowseFolderChange changeResult;

  int refreshCalls = 0;
  int changeFolderCalls = 0;

  @override
  Future<BrowseSnapshot> build() {
    if (pending) {
      return Completer<BrowseSnapshot>().future;
    }
    final failure = error;
    if (failure != null) {
      return Future<BrowseSnapshot>.error(failure, StackTrace.current);
    }
    return Future<BrowseSnapshot>.value(
      snapshot ??
          BrowseSnapshot(
            result: const LocalScanResult(
              series: <LocalSeriesScan>[],
              problems: <LocalProblem>[],
              ignoredFiles: 0,
            ),
            scannedAt: DateTime.utc(2026, 12, 7, 9, 30),
          ),
    );
  }

  @override
  Future<BrowseRefreshOutcome?> refresh() async {
    refreshCalls++;
    return refreshResult;
  }

  @override
  Future<BrowseFolderChange> changeFolder() async {
    changeFolderCalls++;
    return changeResult;
  }
}

/// A [FolderPicker] that answers with [path] (or cancels when null).
class FakeFolderPicker implements FolderPicker {
  FakeFolderPicker({this.path});

  String? path;
  int calls = 0;

  @override
  Future<String?> pickDirectory({String? initialDirectory}) async {
    calls++;
    return path;
  }
}

/// An in-memory [SettingsRepository] for fakes that need one to exist.
class FakeSettingsRepository implements SettingsRepository {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> get(String key) async => values[key];

  @override
  Future<void> set(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }

  @override
  Stream<String?> watch(String key) => Stream<String?>.value(values[key]);
}

/// A recording [LocalLibraryService] for the Browse add-flow tests.
///
/// Only the two calls the screen makes are overridden; the rest of the
/// service is never reached because the controller is faked too. [addGate]
/// holds an import open so a test can tap Add a second time mid-flight;
/// [addError] makes the import fail (after the gate) with the given error.
class FakeLocalLibraryService extends LocalLibraryService {
  FakeLocalLibraryService()
    : super(
        source: LocalSource(settingsRepository: _settings),
        library: FakeLibraryRepository(),
        chapters: FakeChapterRepository(),
        settings: _settings,
        sources: FakeSourceRepository(),
        paths: DataPaths(Directory.systemTemp),
        clock: FixedClock(DateTime.utc(2026, 12, 7, 9, 30)),
        ids: SequentialIdGenerator(prefix: 'fake-service'),
      );

  static final FakeSettingsRepository _settings = FakeSettingsRepository();

  List<DuplicateHint> duplicatesResult = const <DuplicateHint>[];
  Object? duplicatesError;

  final List<({String key, LibraryStatus status})> addCalls =
      <({String key, LibraryStatus status})>[];
  Completer<void>? addGate;
  Object? addError;

  @override
  Future<List<DuplicateHint>> findPossibleDuplicates(String seriesKey) async {
    final error = duplicatesError;
    if (error != null) throw error;
    return duplicatesResult;
  }

  @override
  Future<AddSeriesResult> addSeries(
    String seriesKey, {
    LibraryStatus status = LibraryStatus.planToRead,
  }) async {
    addCalls.add((key: seriesKey, status: status));
    final gate = addGate;
    if (gate != null) await gate.future;
    final error = addError;
    if (error != null) throw error;
    return AddSeriesResult(mangaId: 'manga-$seriesKey');
  }
}

/// Pumps [BrowseScreen] with fixed data and a replaceable controller.
class BrowseHarness {
  BrowseHarness({
    List<LocalSeriesScan> series = const <LocalSeriesScan>[],
    this.linked = const <String>{},
    this.folder = r'C:\Manga',
    int ignoredFiles = 0,
    bool pending = false,
    bool refreshing = false,
    Object? error,
    BrowseRefreshOutcome? refreshResult,
    this.service,
    this.linkedStream,
  }) : controller = FakeBrowseController(
         snapshot: BrowseSnapshot(
           result: browseScan(series, ignoredFiles: ignoredFiles),
           scannedAt: DateTime.utc(2026, 12, 7, 9, 30),
           isRefreshing: refreshing,
         ),
         pending: pending,
         error: error,
         refreshResult: refreshResult,
       );

  final FakeBrowseController controller;
  final FakeFolderPicker picker = FakeFolderPicker();
  final String? folder;
  final Set<String> linked;

  /// When given, [FakeLocalLibraryService] backs the add flow.
  final FakeLocalLibraryService? service;

  /// When given, replaces the fixed linked-keys set so a test can emit the
  /// badge update a real `watchLinkedKeys` stream would produce after an add.
  final Stream<Set<String>>? linkedStream;

  /// Pumps the screen at 1440x900 (or [size]).
  ///
  /// The pending frame is deliberate: the first pump builds the tree, the
  /// second delivers the fake snapshot and the folder/link streams.
  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    GoRouter? router,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    tester.binding.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(
      tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
    );
    tester.binding.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(
      tester.binding.platformDispatcher.clearPlatformBrightnessTestValue,
    );

    final overrides = [
      browseFolderPathProvider.overrideWith(
        (ref) => Stream<String?>.value(folder),
      ),
      browseControllerProvider.overrideWith(() => controller),
      browseLinkedKeysProvider.overrideWith(
        (ref) => linkedStream ?? Stream<Set<String>>.value(linked),
      ),
      browseCoverLoaderProvider.overrideWithValue(
        SeriesCoverLoader(reader: (_) async => null),
      ),
      browseFolderPickerProvider.overrideWithValue(picker),
      if (service != null)
        localLibraryServiceProvider.overrideWithValue(service!),
    ];

    final child = router != null
        ? MaterialApp.router(
            routerConfig: router,
            theme: MoriTheme.light(),
            darkTheme: MoriTheme.dark(),
          )
        : MaterialApp(
            theme: MoriTheme.light(),
            darkTheme: MoriTheme.dark(),
            home: const Scaffold(body: BrowseScreen()),
          );

    // A fresh key per pump: reusing a ProviderScope across pumps in one
    // test would keep the first pump's overrides instead of applying the
    // new ones (the both-themes sweep pumps many states in one test).
    await tester.pumpWidget(
      ProviderScope(key: UniqueKey(), overrides: overrides, child: child),
    );
    await tester.pump();
    await tester.pump();
  }
}
