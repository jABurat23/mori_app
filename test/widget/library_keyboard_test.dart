import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/core/l10n/mori_strings.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/read_models/continue_entry.dart';
import 'package:mori/domain/read_models/library_item.dart';
import 'package:mori/features/library/presentation/widgets/library_card.dart';

import 'library_harness.dart';

/// Keyboard-only paths through the grid: reaching a card, activating it,
/// moving between cards with arrows, and the context menu keyboard shortcut.
void main() {
  Finder cardFor(String title) =>
      find.ancestor(of: find.text(title), matching: find.byType(LibraryCard));

  /// True when the primary focus lives inside [card].
  ///
  /// Comparing the ancestor [LibraryCard] widget instance handles the two
  /// cards in the grid without guessing which internal [Focus] owns the node.
  bool cardHasFocus(WidgetTester tester, Finder card) {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    return context.findAncestorWidgetOfExactType<LibraryCard>() ==
        tester.widget<LibraryCard>(card);
  }

  Future<void> tabToCard(WidgetTester tester, Finder card) async {
    for (var i = 0; i < 25 && !cardHasFocus(tester, card); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
  }

  testWidgets('Tab reaches a grid card', (tester) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Alpha')],
      firstUnread: <String, Chapter>{'m1': chapter(id: 'c1')},
    );
    await harness.pump(tester);

    await tabToCard(tester, cardFor('Alpha'));

    expect(cardHasFocus(tester, cardFor('Alpha')), isTrue);
  });

  testWidgets('Enter on a focused card resumes its continue entry', (
    tester,
  ) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Alpha')],
      continueEntries: <ContinueEntry>[
        continueEntry(
          mangaId: 'm1',
          title: 'Alpha',
          chapterId: 'c7',
          chapterDisplay: '7',
          pageIndex: 4,
        ),
      ],
    );
    await harness.pump(tester);
    await tabToCard(tester, cardFor('Alpha'));

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(harness.reader.calls, hasLength(1));
    expect(harness.reader.calls.single.mangaId, 'm1');
    expect(harness.reader.calls.single.chapterId, 'c7');
    expect(harness.reader.calls.single.pageIndex, 4);
  });

  testWidgets('arrow keys move focus between grid cards', (tester) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[
        libraryItem(id: 'm1', title: 'Alpha'),
        libraryItem(id: 'm2', title: 'Beta'),
      ],
      firstUnread: <String, Chapter>{
        'm1': chapter(id: 'c1'),
        'm2': chapter(id: 'c2'),
      },
    );
    await harness.pump(tester);
    await tabToCard(tester, cardFor('Alpha'));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();

    expect(cardHasFocus(tester, cardFor('Beta')), isTrue);

    // Enter on the newly focused card proves the move was real, not just a
    // paint artifact.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(harness.reader.calls.single.mangaId, 'm2');
    expect(harness.reader.calls.single.chapterId, 'c2');
  });

  testWidgets('Shift+F10 opens the menu and Esc closes it back onto the card', (
    tester,
  ) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Alpha')],
      firstUnread: <String, Chapter>{'m1': chapter(id: 'c1')},
    );
    await harness.pump(tester);
    await tabToCard(tester, cardFor('Alpha'));

    await sendShiftF10(tester);
    await tester.pumpAndSettle();
    expect(find.text(MoriStrings.sources), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text(MoriStrings.sources), findsNothing);
    expect(cardHasFocus(tester, cardFor('Alpha')), isTrue);

    // Focus restored means Enter still activates the card.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(harness.reader.calls, hasLength(1));
    expect(harness.reader.calls.single.chapterId, 'c1');
  });
}
