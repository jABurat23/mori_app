import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/core/l10n/mori_strings.dart';
import 'package:mori/data/sources/local/local_scan_result.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/exceptions/library_entry_exists_exception.dart';
import 'package:mori/features/browse/presentation/browse_screen.dart';
import 'package:mori/features/browse/presentation/widgets/add_series_sheet.dart';
import 'package:mori/features/browse/presentation/widgets/browse_series_card.dart';
import 'package:mori/shared/widgets/mori_button.dart';

import 'browse_harness.dart';

void main() {
  /// The Add button inside the sheet (the card overlay has the same label).
  Finder sheetAdd() => find.descendant(
    of: find.byType(AddSeriesSheet),
    matching: find.widgetWithText(MoriButton, MoriStrings.browseAddToLibrary),
  );

  Finder sheetButton(String label) => find.descendant(
    of: find.byType(AddSeriesSheet),
    matching: find.widgetWithText(MoriButton, label),
  );

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byType(BrowseSeriesCard));
    await tester.pumpAndSettle();
    expect(find.byType(AddSeriesSheet), findsOneWidget);
  }

  BrowseHarness harnessWith(FakeLocalLibraryService service) {
    return BrowseHarness(
      series: <LocalSeriesScan>[browseSeries('Alpha')],
      service: service,
    );
  }

  group('Browse add flow', () {
    testWidgets('double-tapping Add imports the series exactly once', (
      tester,
    ) async {
      final service = FakeLocalLibraryService();
      final gate = Completer<void>();
      service.addGate = gate;
      await harnessWith(service).pump(tester);
      await openSheet(tester);

      await tester.tap(sheetAdd());
      await tester.pump();
      // The first import is still in flight (the gate has not completed):
      // a second tap must not start another one.
      await tester.tap(sheetAdd());
      await tester.pump();

      expect(service.addCalls, hasLength(1));
      expect(service.addCalls.single.key, 'Alpha');

      gate.complete();
      await tester.pumpAndSettle();

      expect(find.byType(AddSeriesSheet), findsNothing);
      expect(service.addCalls, hasLength(1));
    });

    testWidgets(
      'success closes the sheet and its View in Library action navigates',
      (tester) async {
        final service = FakeLocalLibraryService();
        final router = GoRouter(
          initialLocation: '/browse',
          routes: <RouteBase>[
            GoRoute(
              path: '/browse',
              builder: (_, _) => const Scaffold(body: BrowseScreen()),
            ),
            GoRoute(
              path: '/library',
              builder: (_, _) =>
                  const Scaffold(body: Text('Library destination')),
            ),
          ],
        );
        addTearDown(router.dispose);
        await harnessWith(service).pump(tester, router: router);
        await openSheet(tester);

        // Choose a non-default shelf so the test proves it is persisted.
        await tester.tap(sheetButton('Shelf: Plan to read'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(MoriStrings.readingTab));
        await tester.pumpAndSettle();
        expect(find.text('Shelf: Reading'), findsOneWidget);

        await tester.tap(sheetAdd());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(service.addCalls, hasLength(1));
        expect(service.addCalls.single.status, LibraryStatus.reading);
        expect(find.byType(AddSeriesSheet), findsNothing);
        expect(
          find.text(
            MoriStrings.browseAdded
                .replaceAll('{title}', 'Alpha')
                .replaceAll('{shelf}', 'Reading'),
          ),
          findsOneWidget,
        );
        expect(find.text(MoriStrings.browseViewInLibrary), findsOneWidget);

        await tester.tap(find.text(MoriStrings.browseViewInLibrary));
        await tester.pumpAndSettle();

        expect(find.text('Library destination'), findsOneWidget);
        expect(find.byType(BrowseScreen), findsNothing);
      },
    );

    testWidgets(
      'an existing entry is reported and the card flips to In library',
      (tester) async {
        final service = FakeLocalLibraryService()
          ..addError = const LibraryEntryExistsException('manga-alpha');
        final linkedController = StreamController<Set<String>>();
        addTearDown(linkedController.close);
        linkedController.add(const <String>{});
        await BrowseHarness(
          series: <LocalSeriesScan>[browseSeries('Alpha')],
          service: service,
          linkedStream: linkedController.stream,
        ).pump(tester);
        await openSheet(tester);

        await tester.tap(sheetAdd());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text(MoriStrings.browseAlreadyInLibrary), findsOneWidget);
        expect(find.byType(AddSeriesSheet), findsNothing);
        expect(find.text(MoriStrings.browseInLibrary), findsNothing);

        // The linked-keys stream is what flips the badge in the real app:
        // the add landed through another path, so the key now arrives.
        linkedController.add(const <String>{'Alpha'});
        await tester.pump();
        await tester.pump();

        expect(find.text(MoriStrings.browseInLibrary), findsOneWidget);
        expect(find.text(MoriStrings.browseAddToLibrary), findsNothing);
        expect(find.text(MoriStrings.browseViewInLibrary), findsOneWidget);
      },
    );

    testWidgets(
      'a generic failure logs, shows the error, and leaves the sheet usable',
      (tester) async {
        final records = <LogRecord>[];
        final subscription = Logger.root.onRecord.listen(records.add);
        addTearDown(subscription.cancel);

        final service = FakeLocalLibraryService()
          ..addError = StateError('disk exploded');
        await harnessWith(service).pump(tester);
        await openSheet(tester);

        await tester.tap(sheetAdd());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text(MoriStrings.browseAddFailed), findsOneWidget);
        expect(
          records.any(
            (record) =>
                record.level == Level.SEVERE &&
                record.message.contains('Adding Alpha to the library failed'),
          ),
          isTrue,
          reason: 'the failure is logged at severe with the series key',
        );
        // The sheet is still there, shelf choice and buttons intact.
        expect(find.byType(AddSeriesSheet), findsOneWidget);
        expect(find.text('Shelf: Plan to read'), findsOneWidget);
        expect(sheetAdd(), findsOneWidget);

        // Let the error SnackBar leave, fix the cause, and retry from the
        // same sheet: the retry succeeds and closes it.
        await tester.pump(const Duration(seconds: 5));
        service.addError = null;
        await tester.tap(sheetAdd());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(service.addCalls, hasLength(2));
        expect(find.byType(AddSeriesSheet), findsNothing);
        expect(
          find.textContaining(
            MoriStrings.browseAdded
                .replaceAll('{title}', 'Alpha')
                .replaceAll('{shelf}', 'Plan to read'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('Escape closes the sheet and focus returns to the card', (
      tester,
    ) async {
      await harnessWith(FakeLocalLibraryService()).pump(tester);
      await openSheet(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      // `showMoriSheet` restores focus again on the next frame to win the
      // dialog-teardown race.
      await tester.pump();

      expect(find.byType(AddSeriesSheet), findsNothing);
      final focusContext = tester.binding.focusManager.primaryFocus?.context;
      expect(
        focusContext?.findAncestorWidgetOfExactType<BrowseSeriesCard>(),
        isNotNull,
        reason: 'focus is back on the card that opened the sheet',
      );
    });
  });
}
