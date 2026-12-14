import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/shell/shell_providers.dart';
import 'package:mori/app/shell/title_bar/mori_caption_button.dart';
import 'package:mori/app/shell/title_bar/mori_title_bar.dart';
import 'package:mori/app/shell/window_material.dart';
import 'package:mori/app/theme/app_theme.dart';
import 'package:mori/app/theme/mori_colors.dart';
import 'package:mori/app/theme/spacing.dart';
import 'package:mori/domain/read_models/continue_entry.dart';
import 'package:mori/features/library/application/library_providers.dart';
import 'package:mori/features/library/presentation/widgets/continue_reading_card.dart';
import 'package:mori/features/library/presentation/widgets/library_card.dart';
import 'package:mori/features/library/presentation/widgets/library_cover.dart';
import 'package:mori/shared/widgets/mori_page.dart';
import 'package:mori/shared/widgets/mori_segmented_control.dart';
import 'package:mori/shared/widgets/mori_surface.dart';

import 'library_harness.dart';

Widget _themedApp(Widget home, {ThemeData? darkTheme}) {
  return MaterialApp(
    theme: MoriTheme.light(),
    darkTheme: darkTheme ?? MoriTheme.dark(),
    home: Scaffold(body: home),
  );
}

void main() {
  group('MORI_DEBUG_CAPTION switch (0.8.1 step 2b)', () {
    test('parsing: none/segoe honoured, anything else paints', () {
      expect(parseMoriCaptionGlyphStyle('none'), MoriCaptionGlyphStyle.none);
      expect(parseMoriCaptionGlyphStyle('segoe'), MoriCaptionGlyphStyle.segoe);
      expect(
        parseMoriCaptionGlyphStyle(' SEGOE '),
        MoriCaptionGlyphStyle.segoe,
      );
      expect(
        parseMoriCaptionGlyphStyle('painted'),
        MoriCaptionGlyphStyle.painted,
      );
      expect(parseMoriCaptionGlyphStyle(''), MoriCaptionGlyphStyle.painted);
      expect(
        parseMoriCaptionGlyphStyle('bogus'),
        MoriCaptionGlyphStyle.painted,
      );
    });

    test('segoe codepoints match the Windows icon font', () {
      expect(segoeCaptionGlyph(MoriCaptionGlyph.minimize).runes.single, 0xE921);
      expect(segoeCaptionGlyph(MoriCaptionGlyph.maximize).runes.single, 0xE922);
      expect(segoeCaptionGlyph(MoriCaptionGlyph.restore).runes.single, 0xE923);
      expect(segoeCaptionGlyph(MoriCaptionGlyph.close).runes.single, 0xE8BB);
    });

    testWidgets('none paints no glyph but stays clickable', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _themedApp(
          MoriCaptionButton(
            glyph: MoriCaptionGlyph.close,
            tooltip: 'Close',
            glyphStyle: MoriCaptionGlyphStyle.none,
            onPressed: () => taps++,
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(Text), findsNothing);
      expect(find.byTooltip('Close'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pump();
      expect(taps, 1, reason: 'none must keep the button clickable');
    });

    testWidgets('segoe draws the icon-font glyph', (tester) async {
      await tester.pumpWidget(
        _themedApp(
          MoriCaptionButton(
            glyph: MoriCaptionGlyph.restore,
            tooltip: 'Restore',
            glyphStyle: MoriCaptionGlyphStyle.segoe,
            onPressed: () {},
          ),
        ),
      );
      await tester.pump();

      final text = tester.widget<Text>(
        find.text(segoeCaptionGlyph(MoriCaptionGlyph.restore)),
      );
      expect(text.style?.fontFamily, 'Segoe Fluent Icons');
      expect(text.style?.fontFamilyFallback, contains('Segoe MDL2 Assets'));
    });

    testWidgets('painted is the default in tests (no define)', (tester) async {
      await tester.pumpWidget(
        _themedApp(
          MoriCaptionButton(
            glyph: MoriCaptionGlyph.maximize,
            tooltip: 'Maximise',
            onPressed: () {},
          ),
        ),
      );
      await tester.pump();
      expect(moriCaptionGlyphStyle, MoriCaptionGlyphStyle.painted);
      expect(
        find.text(segoeCaptionGlyph(MoriCaptionGlyph.maximize)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(MoriCaptionButton),
          matching: find.byType(CustomPaint),
        ),
        findsWidgets,
      );
    });

    test('state-to-glyph mapping still holds', () {
      expect(captionGlyphForMaximized(false), MoriCaptionGlyph.maximize);
      expect(captionGlyphForMaximized(true), MoriCaptionGlyph.restore);
    });
  });

  group('top strip colour (0.8.1 step 3)', () {
    for (final (name, mode, colors) in [
      ('light', ThemeMode.light, MoriColors.light),
      ('dark', ThemeMode.dark, MoriColors.dark),
    ]) {
      testWidgets('strip equals the page token in $name even over Mica', (
        tester,
      ) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              windowMaterialProvider.overrideWithValue(WindowMaterial.mica),
            ],
            child: MaterialApp(
              theme: MoriTheme.light(),
              darkTheme: MoriTheme.dark(),
              themeMode: mode,
              home: const Scaffold(body: MoriTitleBar()),
            ),
          ),
        );
        await tester.pump();

        // MoriTitleBar is a constructor tear-off in the tree as a Container
        // root; its colour must be the opaque page token, never transparent.
        final container = tester.widget<Container>(
          find
              .descendant(
                of: find.byType(MoriTitleBar),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(container.color, colors.surface);
        expect(container.color, isNot(Colors.transparent));
      });
    }
  });

  group('gutter alignment (0.8.1 step 4)', () {
    Future<void> pumpLibrary(WidgetTester tester, {required bool dark}) async {
      if (dark) {
        tester.binding.platformDispatcher.platformBrightnessTestValue =
            Brightness.dark;
        addTearDown(
          () => tester.binding.platformDispatcher
              .clearPlatformBrightnessTestValue(),
        );
      }
      final harness = LibraryHarness(
        items: [
          libraryItem(id: 'a', title: 'Alpha'),
          libraryItem(id: 'b', title: 'Beta'),
        ],
        continueEntries: [
          continueEntry(
            mangaId: 'a',
            title: 'Alpha',
            chapterId: 'c1',
            chapterDisplay: '1',
          ),
          continueEntry(
            mangaId: 'b',
            title: 'Beta',
            chapterId: 'c2',
            chapterDisplay: '2',
            isNext: true,
          ),
        ],
      );
      await harness.pump(tester);
      expect(find.byType(ContinueReadingCard), findsWidgets);
    }

    for (final dark in [false, true]) {
      testWidgets(
        'visual left edges align at the gutter (${dark ? 'dark' : 'light'})',
        (tester) async {
          await pumpLibrary(tester, dark: dark);

          double dxOf(Finder finder) => tester.getTopLeft(finder).dx;

          final title = find.descendant(
            of: find.byType(MoriPageHeader),
            matching: find.text('Library'),
          );
          final label = find.text('CONTINUE READING');
          final surface = find.descendant(
            of: find.byType(ContinueReadingCard).first,
            matching: find.byType(MoriSurface),
          );
          final track = find
              .descendant(
                of: find.byType(MoriSegmentedControl<LibraryTab>),
                matching: find.byType(DecoratedBox),
              )
              .first;
          final cover = find.descendant(
            of: find.byType(LibraryCard).first,
            matching: find.byType(LibraryCover),
          );

          for (final (name, finder) in [
            ('page title', title),
            ('section label', label),
            ('continue surface', surface),
            ('segmented track', track),
            ('first cover', cover),
          ]) {
            expect(finder, findsOneWidget, reason: name);
            expect(
              dxOf(finder),
              closeTo(MoriSpacing.pageSide, 0.01),
              reason: '$name left edge must sit on the page gutter',
            );
          }
        },
      );
    }
  });

  group('continue row (0.8.1 step 5)', () {
    List<ContinueEntry> entries(int count) => [
      for (var i = 0; i < count; i++)
        continueEntry(
          mangaId: 'm$i',
          title: 'Title $i',
          chapterId: 'c$i',
          chapterDisplay: '${i + 1}',
        ),
    ];

    testWidgets('focus brings a clipped card fully into view', (tester) async {
      final harness = LibraryHarness(continueEntries: entries(8));
      await harness.pump(tester, size: const Size(1100, 680));
      await tester.pump();

      final row = find.byType(ListView).first;
      final rowRect = tester.getRect(row);
      // The fourth card (index 3) is built but starts clipped at this width
      // (the fifth is beyond the scroll cache and not yet built).
      final card = find.byType(ContinueReadingCard).at(3);
      expect(card, findsOneWidget);
      expect(
        tester.getTopLeft(card).dx + 260,
        greaterThan(rowRect.right),
        reason: 'precondition: the card starts clipped',
      );

      // Track this exact card by its element: after the scroll, positional
      // finders match later cards that moved into its screen slot.
      final cardElement = tester.element(card);
      final focusedCard = find.byElementPredicate(
        (element) => identical(element, cardElement),
      );

      // Focus.of searches ancestors, so start from an element inside the
      // card's own Focus subtree.
      final inner = find.descendant(of: card, matching: find.text('Title 3'));
      Focus.of(tester.element(inner)).requestFocus();
      await tester.pumpAndSettle();

      final rect = tester.getRect(focusedCard);
      expect(rect.left, greaterThanOrEqualTo(rowRect.left - 0.5));
      expect(rect.right, lessThanOrEqualTo(rowRect.right + 0.5));
    });

    // Two separate tests: pumping a second harness into the same tree reuses
    // the first tree's element/state, which muddies the comparison.
    testWidgets('fade shows when the row overflows', (tester) async {
      final overflowing = LibraryHarness(continueEntries: entries(8));
      await overflowing.pump(tester, size: const Size(1100, 680));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('continue-row-fade')),
        findsOneWidget,
      );
    });

    testWidgets('no fade when the row fits', (tester) async {
      final fitting = LibraryHarness(continueEntries: entries(2));
      await fitting.pump(tester);
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('continue-row-fade')),
        findsNothing,
      );
    });

    testWidgets('mouse wheel scrolls the row horizontally', (tester) async {
      // Enough cards that the page itself also overflows, so the
      // "page must not scroll too" assertion below is meaningful.
      final harness = LibraryHarness(
        items: [
          for (var i = 0; i < 12; i++)
            libraryItem(id: 'lib$i', title: 'Title $i'),
        ],
        continueEntries: entries(8),
      );
      await harness.pump(tester, size: const Size(1100, 680));
      await tester.pump();

      final row = find.byType(ListView).first;
      final rowScrollable = tester.state<ScrollableState>(
        find.descendant(of: row, matching: find.byType(Scrollable)).first,
      );
      // The page is the outermost vertical scrollable.
      final pageScrollable = tester.state<ScrollableState>(
        find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .first,
      );

      final first = find.byType(ContinueReadingCard).first;
      final before = tester.getTopLeft(first).dx;
      final pageBefore = pageScrollable.position.pixels;
      final centre = tester.getCenter(row);

      await tester.sendEventToBinding(
        PointerScrollEvent(position: centre, scrollDelta: const Offset(0, 240)),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(first).dx,
        lessThan(before - 50),
        reason: 'a vertical wheel tick must scroll the row sideways',
      );
      expect(
        pageScrollable.position.pixels,
        pageBefore,
        reason: 'the row claims the tick, so the page must not scroll too',
      );
      expect(
        rowScrollable.position.pixels,
        greaterThan(0),
        reason: 'the row itself is the scrollable that moved',
      );
    });
  });
}
