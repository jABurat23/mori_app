import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/core/l10n/mori_strings.dart';
import 'package:mori/data/sources/local/local_scan_result.dart';
import 'package:mori/domain/read_models/refresh_result.dart';
import 'package:mori/features/browse/application/browse_providers.dart';
import 'package:mori/features/browse/presentation/widgets/add_series_sheet.dart';
import 'package:mori/features/browse/presentation/widgets/browse_series_card.dart';
import 'package:mori/shared/widgets/mori_button.dart';
import 'package:mori/shared/widgets/mori_page.dart';

import 'browse_harness.dart';

void main() {
  group('BrowseScreen', () {
    testWidgets('offers to choose a folder before one is configured', (
      tester,
    ) async {
      await BrowseHarness(folder: null).pump(tester);

      expect(find.text(MoriStrings.browseNoFolderTitle), findsOneWidget);
      expect(find.text(MoriStrings.browseNoFolderMessage), findsOneWidget);
      expect(
        find.widgetWithText(MoriButton, MoriStrings.chooseFolder),
        findsOneWidget,
      );
      expect(find.byType(BrowseSeriesCard), findsNothing);
      // Refresh is pointless without a folder: it must be disabled, not hidden.
      expect(
        tester
            .widget<MoriButton>(
              find.widgetWithText(MoriButton, MoriStrings.refresh),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('shows one card per series and a folder chip with the count', (
      tester,
    ) async {
      await BrowseHarness(
        series: <LocalSeriesScan>[
          browseSeries('Alpha', title: 'Alpha', chapters: 3),
          browseSeries('Beta', title: 'Beta'),
        ],
      ).pump(tester);

      expect(find.byType(BrowseSeriesCard), findsNWidgets(2));
      expect(find.text('Alpha'), findsWidgets);
      expect(find.text('Beta'), findsWidgets);
      expect(find.text('3 chapters'), findsOneWidget);
      expect(
        find.textContaining(r'C:\Manga'),
        findsOneWidget,
        reason: 'the chip names the scanned folder',
      );
      expect(find.textContaining('2 series'), findsOneWidget);
    });

    testWidgets('filters the grid by the search text and explains no match', (
      tester,
    ) async {
      await BrowseHarness(
        series: <LocalSeriesScan>[browseSeries('Alpha'), browseSeries('Beta')],
      ).pump(tester);

      await tester.enterText(find.byType(TextField), 'bet');
      await tester.pump();

      expect(find.byType(BrowseSeriesCard), findsOneWidget);
      expect(find.text('Beta'), findsWidgets);

      await tester.enterText(find.byType(TextField), 'nothing-like-this');
      await tester.pump();

      expect(find.byType(BrowseSeriesCard), findsNothing);
      expect(
        find.text(
          MoriStrings.browseNoMatch.replaceAll('{query}', 'nothing-like-this'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows the scanning state while the first scan runs', (
      tester,
    ) async {
      await BrowseHarness(pending: true).pump(tester);

      expect(find.text(MoriStrings.browseScanning), findsOneWidget);
      expect(find.byType(BrowseSeriesCard), findsNothing);
    });

    testWidgets('shows the unavailable-folder state when the scan fails', (
      tester,
    ) async {
      await BrowseHarness(error: StateError('root is gone')).pump(tester);

      expect(
        find.text(MoriStrings.browseFolderUnavailableTitle),
        findsOneWidget,
      );
      expect(
        find.text(
          MoriStrings.browseFolderUnavailableMessage.replaceAll(
            '{folder}',
            r'C:\Manga',
          ),
        ),
        findsOneWidget,
        reason: 'the message names the folder that failed',
      );
      expect(
        find.widgetWithText(MoriButton, MoriStrings.changeFolder),
        findsNWidgets(2),
        reason: 'the toolbar and the empty state both offer a new folder',
      );
      expect(
        find.widgetWithText(MoriButton, MoriStrings.tryAgain),
        findsOneWidget,
        reason: 'the error state offers a retry as well as a new folder',
      );
    });

    testWidgets('mentions ignored files in the empty state', (tester) async {
      await BrowseHarness(ignoredFiles: 7).pump(tester);

      expect(find.text(MoriStrings.browseEmptyTitle), findsOneWidget);
      expect(find.textContaining('7 files were ignored'), findsOneWidget);
    });

    testWidgets('marks a linked series and offers View in Library', (
      tester,
    ) async {
      await BrowseHarness(
        series: <LocalSeriesScan>[browseSeries('Alpha')],
        linked: <String>{'Alpha'},
      ).pump(tester);

      expect(
        find.text(MoriStrings.browseInLibrary),
        findsOneWidget,
        reason: 'the cover carries the In library pill',
      );
      expect(find.text(MoriStrings.browseViewInLibrary), findsOneWidget);
      expect(find.text(MoriStrings.browseAddToLibrary), findsNothing);
    });

    testWidgets('offers Add to library for a series that is not linked', (
      tester,
    ) async {
      await BrowseHarness(series: <LocalSeriesScan>[browseSeries('Alpha')])
          .pump(tester);

      expect(find.text(MoriStrings.browseInLibrary), findsNothing);
      expect(find.text(MoriStrings.browseAddToLibrary), findsOneWidget);
      expect(find.text(MoriStrings.browseViewInLibrary), findsNothing);
    });

    testWidgets('Refresh asks the controller to run', (tester) async {
      final harness = BrowseHarness(
        series: <LocalSeriesScan>[browseSeries('Alpha')],
      );
      await harness.pump(tester);

      await tester.tap(find.widgetWithText(MoriButton, MoriStrings.refresh));
      await tester.pump();

      expect(harness.controller.refreshCalls, 1);
    });

    testWidgets('Refresh is disabled and shows a spinner while refreshing', (
      tester,
    ) async {
      await BrowseHarness(
        series: <LocalSeriesScan>[browseSeries('Alpha')],
        refreshing: true,
      ).pump(tester);

      final button = tester.widget<MoriButton>(
        find.widgetWithText(MoriButton, MoriStrings.refresh),
      );
      expect(button.isLoading, isTrue);
      // The grid stays on screen during a refresh: only the button changes.
      expect(find.byType(BrowseSeriesCard), findsOneWidget);
      expect(find.text(MoriStrings.browseScanning), findsNothing);
    });

    testWidgets('Change folder opens the picker through the controller', (
      tester,
    ) async {
      final harness = BrowseHarness(folder: null);
      await harness.pump(tester);

      await tester.tap(
        find.widgetWithText(MoriButton, MoriStrings.changeFolder),
      );
      await tester.pump();

      expect(harness.controller.changeFolderCalls, 1);
    });

    testWidgets('the MangaDex segment is disabled with a coming-soon tooltip', (
      tester,
    ) async {
      await BrowseHarness(series: <LocalSeriesScan>[browseSeries('Alpha')])
          .pump(tester);

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Tooltip && widget.message == MoriStrings.comingSoon,
        ),
        findsOneWidget,
      );

      // Tapping the disabled segment changes nothing: Local files stays shown.
      await tester.tap(find.text(MoriStrings.mangaDex));
      await tester.pump();

      expect(find.byType(BrowseSeriesCard), findsOneWidget);
      expect(find.text(MoriStrings.localFiles), findsOneWidget);
    });

    testWidgets('Refresh offers a Details sheet when the scan had problems', (
      tester,
    ) async {
      final outcome = BrowseRefreshOutcome(
        refresh: const RefreshResult(insertedChapters: 2),
        scan: LocalScanResult(
          series: <LocalSeriesScan>[browseSeries('Alpha')],
          problems: const <LocalProblem>[
            LocalProblem(
              path: r'C:\Manga\Broken\Chapter 1.cbz',
              reason: 'corrupt archive',
            ),
          ],
          ignoredFiles: 3,
        ),
      );
      await BrowseHarness(
        series: <LocalSeriesScan>[browseSeries('Alpha')],
        refreshResult: outcome,
      ).pump(tester);

      await tester.tap(find.widgetWithText(MoriButton, MoriStrings.refresh));
      await tester.pump();
      // Let the SnackBar finish sliding in before tapping its action.
      await tester.pumpAndSettle();

      expect(find.textContaining('Scanned 1 series'), findsOneWidget);
      expect(find.text(MoriStrings.browseDetailsAction), findsOneWidget);

      await tester.tap(find.text(MoriStrings.browseDetailsAction));
      await tester.pumpAndSettle();

      expect(find.text(MoriStrings.browseProblemsTitle), findsOneWidget);
      expect(find.textContaining('Chapter 1.cbz'), findsWidgets);
      expect(find.textContaining('corrupt archive'), findsOneWidget);
      expect(find.textContaining('3 files were ignored'), findsOneWidget);
    });

    testWidgets('renders at the minimum window width and 150% text', (
      tester,
    ) async {
      await BrowseHarness(
        series: <LocalSeriesScan>[
          browseSeries('Alpha'),
          browseSeries('Beta'),
          browseSeries('Gamma'),
        ],
      ).pump(tester, size: const Size(1100, 680), textScale: 1.5);

      expect(tester.takeException(), isNull);
      expect(find.byType(BrowseSeriesCard), findsNWidgets(3));
      expect(
        find.byType(MoriEmptyState),
        findsNothing,
        reason: 'a full grid must not be squeezed into an empty state',
      );
    });

    testWidgets(
      'every state renders without overflow in both themes at 1100px and '
      '150% text',
      (tester) async {
        const size = Size(1100, 680);
        final outcome = BrowseRefreshOutcome(
          refresh: const RefreshResult(insertedChapters: 1),
          scan: LocalScanResult(
            series: <LocalSeriesScan>[browseSeries('Alpha')],
            problems: const <LocalProblem>[
              LocalProblem(
                path: r'C:\Manga\Broken\Chapter 1.cbz',
                reason: 'corrupt archive',
              ),
            ],
            ignoredFiles: 2,
          ),
        );

        for (final brightness in <Brightness>[
          Brightness.light,
          Brightness.dark,
        ]) {
          final themeName = brightness == Brightness.light ? 'light' : 'dark';

          void expectClean(String state) {
            expect(
              tester.takeException(),
              isNull,
              reason: '$state state overflows in the $themeName theme',
            );
          }

          // No folder chosen.
          await BrowseHarness(folder: null)
              .pump(tester, size: size, textScale: 1.5, brightness: brightness);
          expect(find.text(MoriStrings.browseNoFolderTitle), findsOneWidget);
          expectClean('no folder');

          // Scanning (first load still running).
          await BrowseHarness(pending: true)
              .pump(tester, size: size, textScale: 1.5, brightness: brightness);
          expect(find.text(MoriStrings.browseScanning), findsOneWidget);
          expectClean('scanning');

          // Folder unavailable.
          await BrowseHarness(error: StateError('root is gone'))
              .pump(tester, size: size, textScale: 1.5, brightness: brightness);
          expect(
            find.text(MoriStrings.browseFolderUnavailableTitle),
            findsOneWidget,
          );
          expectClean('unavailable folder');

          // Empty folder.
          await BrowseHarness().pump(
            tester,
            size: size,
            textScale: 1.5,
            brightness: brightness,
          );
          expect(find.text(MoriStrings.browseEmptyTitle), findsOneWidget);
          expectClean('empty folder');

          // Loaded grid, then the add sheet over it.
          await BrowseHarness(
            series: <LocalSeriesScan>[
              browseSeries('Alpha'),
              browseSeries('Beta'),
            ],
            service: FakeLocalLibraryService(),
          ).pump(tester, size: size, textScale: 1.5, brightness: brightness);
          expect(find.byType(BrowseSeriesCard), findsNWidgets(2));
          expectClean('loaded');

          await tester.tap(find.byType(BrowseSeriesCard).first);
          await tester.pumpAndSettle();
          expect(find.byType(AddSeriesSheet), findsOneWidget);
          expectClean('add sheet');

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.byType(AddSeriesSheet), findsNothing);

          // Refresh result, then the Details sheet over the grid.
          await BrowseHarness(
            series: <LocalSeriesScan>[browseSeries('Alpha')],
            refreshResult: outcome,
          ).pump(tester, size: size, textScale: 1.5, brightness: brightness);
          await tester.tap(
            find.widgetWithText(MoriButton, MoriStrings.refresh),
          );
          await tester.pump();
          await tester.pumpAndSettle();
          expectClean('refresh result');

          await tester.tap(find.text(MoriStrings.browseDetailsAction));
          await tester.pumpAndSettle();
          expect(find.text(MoriStrings.browseProblemsTitle), findsOneWidget);
          expectClean('details sheet');

          // Flush the SnackBar timer before the next pump replaces the tree.
          await tester.pump(const Duration(seconds: 5));
        }
      },
    );
  });
}
