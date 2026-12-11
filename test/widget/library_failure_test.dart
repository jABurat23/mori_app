import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/core/l10n/mori_strings.dart';
import 'package:mori/domain/entities/manga_source.dart';
import 'package:mori/domain/entities/source.dart';
import 'package:mori/domain/read_models/library_item.dart';
import 'package:mori/features/library/presentation/library_dialogs.dart';
import 'package:mori/features/library/presentation/library_screen.dart';
import 'package:mori/features/library/presentation/widgets/library_card.dart';

import 'library_harness.dart';

/// Action failures must surface as the generic error SnackBar and leave the
/// screen usable. Each case makes the fake throw, then proves the tree still
/// responds to a second gesture.
void main() {
  Future<void> openCardMenu(WidgetTester tester) async {
    await tester.tapAt(tester.getCenter(find.byType(LibraryCard)), buttons: 2);
    await tester.pumpAndSettle();
  }

  testWidgets('remove failure shows the error SnackBar and stays responsive', (
    tester,
  ) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Hollow Lantern')],
    );
    harness.repository.failRemove = true;
    await harness.pump(tester);

    await openCardMenu(tester);
    await tester.tap(find.text(MoriStrings.removeFromLibrary));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('confirm-confirm')));
    await tester.pumpAndSettle();

    expect(harness.repository.callsTo('remove'), hasLength(1));
    expect(
      harness.repository.callsTo('remove').single.arguments['mangaId'],
      'm1',
    );
    expect(find.text(MoriStrings.actionFailed), findsOneWidget);
    expect(find.byType(LibraryScreen), findsOneWidget);

    // A second menu proves the caught exception did not wedge the screen.
    await openCardMenu(tester);
    expect(find.text(MoriStrings.sources), findsOneWidget);
  });

  testWidgets('unlink failure shows the error SnackBar and keeps the dialog', (
    tester,
  ) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Hollow Lantern')],
      links: <String, List<MangaSource>>{
        'm1': <MangaSource>[
          sourceLink(
            id: 'link-a',
            mangaId: 'm1',
            sourceId: 'source-a',
            sourceMangaKey: 'a',
            chapterCount: 4,
          ),
        ],
      },
      sources: <Source>[installedSource(id: 'source-a')],
    );
    harness.repository.failUnlink = true;
    await harness.pump(tester);

    await openCardMenu(tester);
    await tester.tap(find.text(MoriStrings.sources));
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();

    await tester.tap(find.text(MoriStrings.unlinkAction));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('confirm-confirm')));
    await tester.pumpAndSettle();

    expect(harness.repository.callsTo('unlinkSource'), hasLength(1));
    expect(
      harness.repository
          .callsTo('unlinkSource')
          .single
          .arguments['mangaSourceId'],
      'link-a',
    );
    expect(find.text(MoriStrings.actionFailed), findsOneWidget);
    expect(find.byType(SourcesDialog), findsOneWidget);

    // Closing the dialog still works after the failed write.
    await tester.tap(find.text(MoriStrings.cancel));
    await tester.pumpAndSettle();
    expect(find.byType(SourcesDialog), findsNothing);
    expect(find.text('Hollow Lantern'), findsOneWidget);
  });
}
