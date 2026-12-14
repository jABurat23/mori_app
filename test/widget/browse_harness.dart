import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/theme/app_theme.dart';
import 'package:mori/data/local/series_cover_loader.dart';
import 'package:mori/data/sources/local/local_scan_result.dart';
import 'package:mori/domain/sources/folder_picker.dart';
import 'package:mori/domain/sources/remote_chapter.dart';
import 'package:mori/domain/sources/series_details.dart';
import 'package:mori/features/browse/application/browse_providers.dart';
import 'package:mori/features/browse/presentation/browse_screen.dart';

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

  /// Pumps the screen at 1440x900 (or [size]).
  ///
  /// The pending frame is deliberate: the first pump builds the tree, the
  /// second delivers the fake snapshot and the folder/link streams.
  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
    double textScale = 1,
    Brightness brightness = Brightness.light,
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          browseFolderPathProvider.overrideWith(
            (ref) => Stream<String?>.value(folder),
          ),
          browseControllerProvider.overrideWith(() => controller),
          browseLinkedKeysProvider.overrideWith(
            (ref) => Stream<Set<String>>.value(linked),
          ),
          browseCoverLoaderProvider.overrideWithValue(
            SeriesCoverLoader(reader: (_) async => null),
          ),
          browseFolderPickerProvider.overrideWithValue(picker),
        ],
        child: MaterialApp(
          theme: MoriTheme.light(),
          darkTheme: MoriTheme.dark(),
          home: const Scaffold(body: BrowseScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }
}
