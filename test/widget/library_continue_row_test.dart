import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/l10n/mori_strings.dart';
import 'package:mori/domain/read_models/continue_entry.dart';
import 'package:mori/domain/read_models/library_card_stats.dart';
import 'package:mori/domain/read_models/library_item.dart';
import 'package:mori/features/library/presentation/widgets/continue_reading_card.dart';

import 'library_harness.dart';

/// Screen-level Continue Reading coverage: the rail is built by the Library
/// screen from the harness's fixed [ContinueEntry] list, and activating a card
/// must hand the reader the entry's own ids and position.
void main() {
  testWidgets('continue row shows a resume card with the saved page', (
    tester,
  ) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Hollow Lantern')],
      stats: <String, LibraryCardStats>{
        'm1': cardStats('m1', total: 5, read: 2),
      },
      continueEntries: <ContinueEntry>[
        continueEntry(
          mangaId: 'm1',
          title: 'Hollow Lantern',
          chapterId: 'c2',
          chapterDisplay: '2',
          pageIndex: 2,
          progressFraction: 0.4,
        ),
      ],
    );

    await harness.pump(tester);

    expect(find.byType(ContinueReadingCard), findsOneWidget);
    // resumePageIndex 2 is the third page in one-based UI copy.
    expect(find.text('Ch. 2 · page 3'), findsOneWidget);
  });

  testWidgets('continue row shows the next chapter with the unread count', (
    tester,
  ) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Hollow Lantern')],
      stats: <String, LibraryCardStats>{
        'm1': cardStats('m1', total: 8, read: 3),
      },
      continueEntries: <ContinueEntry>[
        continueEntry(
          mangaId: 'm1',
          title: 'Hollow Lantern',
          chapterId: 'c5',
          chapterDisplay: '5',
          isNext: true,
        ),
      ],
    );

    await harness.pump(tester);

    // Eight chapters, three read: five unread.
    expect(find.text('Next: Ch. 5 · 5 unread'), findsOneWidget);
  });

  testWidgets('continue row is hidden when there is nothing to resume', (
    tester,
  ) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Hollow Lantern')],
    );

    await harness.pump(tester);

    expect(find.byType(ContinueReadingCard), findsNothing);
    expect(
      find.text(MoriStrings.continueReadingHeading.toUpperCase()),
      findsNothing,
    );
    // The grid still renders, so "hidden" is the rail, not the screen.
    expect(find.text('Hollow Lantern'), findsOneWidget);
  });

  testWidgets('continue card opens the saved chapter and page', (tester) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Hollow Lantern')],
      continueEntries: <ContinueEntry>[
        continueEntry(
          mangaId: 'm1',
          title: 'Hollow Lantern',
          chapterId: 'c7',
          chapterDisplay: '7',
          pageIndex: 4,
        ),
      ],
    );

    await harness.pump(tester);
    await tester.tap(find.byType(ContinueReadingCard));
    await tester.pump();

    expect(harness.reader.calls, hasLength(1));
    expect(harness.reader.calls.single.mangaId, 'm1');
    expect(harness.reader.calls.single.chapterId, 'c7');
    expect(harness.reader.calls.single.pageIndex, 4);
  });

  testWidgets('next-chapter card opens the chapter without a page', (
    tester,
  ) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Hollow Lantern')],
      stats: <String, LibraryCardStats>{
        'm1': cardStats('m1', total: 8, read: 3),
      },
      continueEntries: <ContinueEntry>[
        continueEntry(
          mangaId: 'm1',
          title: 'Hollow Lantern',
          chapterId: 'c5',
          chapterDisplay: '5',
          isNext: true,
        ),
      ],
    );

    await harness.pump(tester);
    await tester.tap(find.byType(ContinueReadingCard));
    await tester.pump();

    expect(harness.reader.calls, hasLength(1));
    expect(harness.reader.calls.single.mangaId, 'm1');
    expect(harness.reader.calls.single.chapterId, 'c5');
    expect(harness.reader.calls.single.pageIndex, isNull);
  });
}
