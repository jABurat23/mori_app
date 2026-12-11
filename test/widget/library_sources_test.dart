import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/core/l10n/mori_strings.dart';
import 'package:mori/domain/entities/manga_source.dart';
import 'package:mori/domain/entities/source.dart';
import 'package:mori/domain/read_models/library_item.dart';
import 'package:mori/features/library/presentation/library_dialogs.dart';
import 'package:mori/features/library/presentation/widgets/library_card.dart';

import 'library_harness.dart';

/// The Sources dialog and the destructive Unlink flow, driven through the real
/// context menu. The fake records the repository call so the assertion is about
/// *which link id* the screen chose, not just that something happened.
void main() {
  Future<void> openSources(WidgetTester tester) async {
    await tester.tapAt(tester.getCenter(find.byType(LibraryCard)), buttons: 2);
    await tester.pumpAndSettle();
    await tester.tap(find.text(MoriStrings.sources));
    // One pump starts the dialog, the next delivers the installed-source
    // future and the link stream.
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
  }

  Future<void> openUnlinkConfirmation(
    WidgetTester tester, {
    int row = 0,
  }) async {
    await tester.tap(find.text(MoriStrings.unlinkAction).at(row));
    await tester.pumpAndSettle();
  }

  LibraryHarness harnessWithLinks() => LibraryHarness(
    items: <LibraryItem>[libraryItem(id: 'm1', title: 'Hollow Lantern')],
    links: <String, List<MangaSource>>{
      'm1': <MangaSource>[
        sourceLink(
          id: 'link-a',
          mangaId: 'm1',
          sourceId: 'source-a',
          sourceMangaKey: 'a',
          chapterCount: 7,
        ),
        sourceLink(
          id: 'link-b',
          mangaId: 'm1',
          sourceId: 'source-b',
          sourceMangaKey: 'b',
          chapterCount: 3,
        ),
      ],
    },
    sources: <Source>[
      installedSource(id: 'source-a'),
      installedSource(id: 'source-b', displayName: 'Fan Site'),
    ],
  );

  testWidgets('sources dialog lists each link with name, chapters and status', (
    tester,
  ) async {
    final harness = harnessWithLinks();
    await harness.pump(tester);
    await openSources(tester);

    expect(find.text(MoriStrings.sourcesTitle), findsOneWidget);
    expect(find.text('Local Files'), findsOneWidget);
    expect(find.text('7 chapters · OK'), findsOneWidget);
    expect(find.text('Fan Site'), findsOneWidget);
    expect(find.text('3 chapters · OK'), findsOneWidget);
  });

  testWidgets('Unlink opens a destructive confirmation', (tester) async {
    final harness = harnessWithLinks();
    await harness.pump(tester);
    await openSources(tester);
    await openUnlinkConfirmation(tester);

    expect(
      find.text(
        MoriStrings.unlink
            .replaceAll('{source}', 'Local Files')
            .replaceAll('{title}', 'Hollow Lantern'),
      ),
      findsOneWidget,
    );
    expect(
      find.text(MoriStrings.unlinkConfirmBody.replaceAll('{n}', '7')),
      findsOneWidget,
    );
  });

  testWidgets('Cancel has focus first, so Enter changes nothing', (
    tester,
  ) async {
    final harness = harnessWithLinks();
    await harness.pump(tester);
    await openSources(tester);
    await openUnlinkConfirmation(tester);

    // No pointer, no Tab: if Enter activates anything it is the autofocused
    // cancel button. That is exactly the "Cancel focused first" contract.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('confirm-confirm')), findsNothing);
    expect(find.byType(SourcesDialog), findsOneWidget);
    expect(harness.repository.callsTo('unlinkSource'), isEmpty);
  });

  testWidgets('Esc cancels the confirmation without touching the library', (
    tester,
  ) async {
    final harness = harnessWithLinks();
    await harness.pump(tester);
    await openSources(tester);
    await openUnlinkConfirmation(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('confirm-confirm')), findsNothing);
    expect(find.byType(SourcesDialog), findsOneWidget);
    expect(harness.repository.callsTo('unlinkSource'), isEmpty);
  });

  testWidgets('Confirm unlinks exactly the chosen link and reports it', (
    tester,
  ) async {
    final harness = harnessWithLinks();
    await harness.pump(tester);
    await openSources(tester);

    // Row 0 is Local Files (7 chapters), row 1 is Fan Site (3 chapters). The
    // second row's button must unlink link-b, not the first link or the title.
    await openUnlinkConfirmation(tester, row: 1);
    await tester.tap(find.byKey(const ValueKey<String>('confirm-confirm')));
    await tester.pumpAndSettle();

    final calls = harness.repository.callsTo('unlinkSource').toList();
    expect(calls, hasLength(1));
    expect(calls.single.arguments['mangaSourceId'], 'link-b');
    expect(find.text('Unlinked Fan Site'), findsOneWidget);
  });
}
