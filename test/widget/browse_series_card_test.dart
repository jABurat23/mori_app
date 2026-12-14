import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/theme/app_theme.dart';
import 'package:mori/core/l10n/mori_strings.dart';
import 'package:mori/data/local/series_cover_loader.dart';
import 'package:mori/features/browse/presentation/widgets/browse_series_card.dart';

import 'browse_harness.dart';

void main() {
  /// Pumps one card in a 140x240 cell — the grid's cell size — and records
  /// how many times [onActivate] ran.
  Future<int Function()> pumpCard(
    WidgetTester tester, {
    bool inLibrary = false,
  }) async {
    var activations = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: MoriTheme.light(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 140,
              height: 240,
              child: BrowseSeriesCard(
                series: browseSeries('Alpha', chapters: 3),
                inLibrary: inLibrary,
                coverLoader: SeriesCoverLoader(reader: (_) async => null),
                onActivate: () => activations++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return () => activations;
  }

  group('BrowseSeriesCard', () {
    testWidgets('shows the title and the chapter count', (tester) async {
      await pumpCard(tester);

      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('3 chapters'), findsOneWidget);
    });

    testWidgets('reveals Add to library on hover', (tester) async {
      await pumpCard(tester);

      // The overlay is always built but fades in, so a hover is what makes it
      // visible and clickable.
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        0,
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byType(BrowseSeriesCard)));
      await tester.pumpAndSettle();

      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        1,
      );
      expect(find.text(MoriStrings.browseAddToLibrary), findsOneWidget);
    });

    testWidgets('activates on tap and on Enter', (tester) async {
      final activations = await pumpCard(tester);

      await tester.tap(find.byType(BrowseSeriesCard));
      await tester.pump();
      expect(activations(), 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(activations(), 2);
      // The tap above gave the card focus, so Enter reached it; the ring is a
      // keyboard affordance and must be visible now.
      expect(find.text(MoriStrings.browseAddToLibrary), findsOneWidget);
    });

    testWidgets('a linked series offers View in Library, never a second add', (
      tester,
    ) async {
      final activations = await pumpCard(tester, inLibrary: true);

      expect(find.text(MoriStrings.browseInLibrary), findsOneWidget);
      expect(find.text(MoriStrings.browseViewInLibrary), findsOneWidget);
      expect(
        find.text(MoriStrings.browseAddToLibrary),
        findsNothing,
        reason: 'a linked series must not invite a duplicate entry',
      );

      await tester.tap(find.byType(BrowseSeriesCard));
      await tester.pump();
      expect(activations(), 1);
    });
  });
}
