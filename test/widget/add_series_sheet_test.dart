import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/theme/app_theme.dart';
import 'package:mori/core/l10n/mori_strings.dart';
import 'package:mori/data/local/series_cover_loader.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/read_models/duplicate_hint.dart';
import 'package:mori/features/browse/presentation/widgets/add_series_sheet.dart';
import 'package:mori/shared/widgets/mori_button.dart';
import 'package:mori/shared/widgets/mori_sheet.dart';

import 'browse_harness.dart';

void main() {
  /// Pumps a host screen with one button that opens the add sheet.
  ///
  /// [onClosed] receives the sheet's result, which is how the caller (the
  /// Browse screen) decides whether to import the series.
  Future<void> pumpSheet(
    WidgetTester tester, {
    List<DuplicateHint> duplicates = const <DuplicateHint>[],
    String title = 'Alpha',
    void Function(LibraryStatus?)? onClosed,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: MoriTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => MoriButton(
              label: 'Open sheet',
              onPressed: () async {
                final result = await showMoriSheet<LibraryStatus?>(
                  context,
                  (_) => AddSeriesSheet(
                    series: browseSeries('Alpha', title: title, chapters: 4),
                    duplicates: duplicates,
                    coverLoader: SeriesCoverLoader(reader: (_) async => null),
                  ),
                );
                onClosed?.call(result);
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
  }

  DuplicateHint hint(String title, List<String> sources) =>
      DuplicateHint(mangaId: 'm-$title', title: title, sourceNames: sources);

  group('AddSeriesSheet', () {
    testWidgets('names the series, its chapter count and the source', (
      tester,
    ) async {
      await pumpSheet(tester, title: 'Hollow Lantern');

      expect(find.text('Hollow Lantern'), findsOneWidget);
      expect(find.text('4 chapters · Local files'), findsOneWidget);
      expect(
        find.widgetWithText(MoriButton, MoriStrings.browseAddToLibrary),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(MoriButton, MoriStrings.cancel),
        findsOneWidget,
      );
    });

    testWidgets(
      'warns about a duplicate and says a separate entry is created',
      (tester) async {
        await pumpSheet(
          tester,
          duplicates: <DuplicateHint>[
            hint('Alpha Prime', <String>['MangaDex']),
          ],
        );

        expect(find.textContaining('Alpha Prime'), findsOneWidget);
        expect(find.textContaining('MangaDex'), findsOneWidget);
        expect(find.textContaining('separate entry'), findsOneWidget);
        // With a warning up, Cancel takes the initial focus so Enter cannot
        // confirm a duplicate by accident.
        expect(
          tester
              .widget<MoriButton>(
                find.widgetWithText(MoriButton, MoriStrings.cancel),
              )
              .autofocus,
          isTrue,
        );
        expect(
          tester
              .widget<MoriButton>(
                find.widgetWithText(MoriButton, MoriStrings.browseAddToLibrary),
              )
              .autofocus,
          isFalse,
        );
      },
    );

    testWidgets('shows no warning when nothing matches', (tester) async {
      await pumpSheet(tester);

      expect(find.textContaining('separate entry'), findsNothing);
      expect(find.textContaining('already in your library'), findsNothing);
      // No warning: the primary Add button takes the initial focus.
      expect(
        tester
            .widget<MoriButton>(
              find.widgetWithText(MoriButton, MoriStrings.browseAddToLibrary),
            )
            .autofocus,
        isTrue,
      );
    });

    testWidgets('lists every source once across several matches', (
      tester,
    ) async {
      await pumpSheet(
        tester,
        duplicates: <DuplicateHint>[
          hint('Alpha Prime', <String>['MangaDex', 'Local files']),
          hint('Alpha', <String>['Local files']),
        ],
      );

      expect(find.textContaining('MangaDex, Local files'), findsOneWidget);
    });

    testWidgets('the shelf defaults to Plan to read and can be changed', (
      tester,
    ) async {
      LibraryStatus? added;
      await pumpSheet(tester, onClosed: (value) => added = value);

      expect(find.text('Shelf: Plan to read'), findsOneWidget);

      await tester.tap(find.widgetWithText(MoriButton, 'Shelf: Plan to read'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(MoriStrings.readingTab));
      await tester.pumpAndSettle();

      expect(find.text('Shelf: Reading'), findsOneWidget);

      await tester.tap(
        find.widgetWithText(MoriButton, MoriStrings.browseAddToLibrary),
      );
      await tester.pumpAndSettle();
      expect(added, LibraryStatus.reading);
    });

    testWidgets('Add resolves the shelf and Cancel resolves nothing', (
      tester,
    ) async {
      LibraryStatus? cancelled = LibraryStatus.reading;
      await pumpSheet(tester, onClosed: (value) => cancelled = value);
      await tester.tap(find.widgetWithText(MoriButton, MoriStrings.cancel));
      await tester.pumpAndSettle();
      expect(cancelled, isNull);

      LibraryStatus? added = LibraryStatus.dropped;
      await pumpSheet(tester, onClosed: (value) => added = value);
      await tester.tap(
        find.widgetWithText(MoriButton, MoriStrings.browseAddToLibrary),
      );
      await tester.pumpAndSettle();
      expect(added, LibraryStatus.planToRead);
    });

    testWidgets('Escape closes the sheet and resolves nothing', (tester) async {
      var calls = 0;
      LibraryStatus? result = LibraryStatus.reading;
      await pumpSheet(
        tester,
        onClosed: (value) {
          calls++;
          result = value;
        },
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(calls, 1);
      expect(result, isNull);
      expect(find.text(MoriStrings.browseAddToLibrary), findsNothing);
    });
  });
}
