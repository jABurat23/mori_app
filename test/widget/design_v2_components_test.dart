import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/mori_app.dart';
import 'package:mori/app/shell/mori_destination.dart';
import 'package:mori/app/shell/sidebar/mori_sidebar.dart';
import 'package:mori/app/shell/title_bar/mori_caption_button.dart';
import 'package:mori/app/theme/app_theme.dart';
import 'package:mori/app/theme/spacing.dart';
import 'package:mori/app/theme/theme_mode.dart';
import 'package:mori/core/l10n/mori_strings.dart';
import 'package:mori/domain/read_models/continue_entry.dart';
import 'package:mori/domain/read_models/library_card_stats.dart';
import 'package:mori/domain/read_models/library_item.dart';
import 'package:mori/features/library/application/library_providers.dart';
import 'package:mori/shared/widgets/mori_button.dart';
import 'package:mori/shared/widgets/mori_focus_ring.dart';
import 'package:mori/shared/widgets/mori_page.dart';
import 'package:mori/shared/widgets/mori_search_field.dart';
import 'package:mori/shared/widgets/mori_segmented_control.dart';
import 'package:mori/shared/widgets/mori_sheet.dart';

/// A theme controller pinned to one mode, so both themes can be pumped in
/// the same test run regardless of the host platform brightness.
class _FixedThemeMode extends ThemeModeController {
  _FixedThemeMode(this._mode);

  final ThemeMode _mode;

  @override
  ThemeMode build() => _mode;
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required ThemeMode mode,
  Size size = const Size(1440, 900),
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  tester.binding.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.binding.platformDispatcher.clearTextScaleFactorTestValue);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        themeModeProvider.overrideWith(() => _FixedThemeMode(mode)),
        libraryItemsProvider.overrideWith(
          (ref) => Stream.value(const <LibraryItem>[]),
        ),
        cardStatsProvider.overrideWith(
          (ref) => Stream.value(const <String, LibraryCardStats>{}),
        ),
        continueReadingProvider.overrideWith(
          (ref) => Stream.value(const <ContinueEntry>[]),
        ),
      ],
      child: const MoriApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pressControl(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

/// Whether the segment labelled [label] is the checked radio.
bool _checked(WidgetTester tester, String label) {
  final data = tester
      .getSemantics(find.bySemanticsLabel(label))
      .getSemanticsData();
  expect(data.label, label);
  return data.flagsCollection.isChecked.toString().endsWith('.isTrue');
}

Widget _themedApp(Widget home) {
  return MaterialApp(
    theme: MoriTheme.light(),
    darkTheme: MoriTheme.dark(),
    home: Scaffold(body: home),
  );
}

void main() {
  group('window caption glyphs (step 0b)', () {
    test('maximized state shows restore, windowed state shows maximize', () {
      expect(
        captionGlyphForMaximized(false),
        MoriCaptionGlyph.maximize,
        reason: 'a windowed app must offer maximise, not restore',
      );
      expect(
        captionGlyphForMaximized(true),
        MoriCaptionGlyph.restore,
        reason: 'a maximized app must offer restore',
      );
    });

    testWidgets('every caption button carries its tooltip', (tester) async {
      await tester.pumpWidget(
        _themedApp(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MoriCaptionButton(
                glyph: MoriCaptionGlyph.minimize,
                tooltip: MoriStrings.minimizeWindow,
                onPressed: () {},
              ),
              MoriCaptionButton(
                glyph: MoriCaptionGlyph.maximize,
                tooltip: MoriStrings.maximizeWindow,
                onPressed: () {},
              ),
              MoriCaptionButton(
                glyph: MoriCaptionGlyph.restore,
                tooltip: MoriStrings.restoreWindow,
                onPressed: () {},
              ),
              MoriCaptionButton(
                glyph: MoriCaptionGlyph.close,
                tooltip: MoriStrings.closeWindow,
                onPressed: () {},
                destructive: true,
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(find.byTooltip('Minimise'), findsOneWidget);
      expect(find.byTooltip('Maximise'), findsOneWidget);
      expect(find.byTooltip('Restore'), findsOneWidget);
      expect(find.byTooltip('Close'), findsOneWidget);
      // The glyph is custom-painted inside every caption button, so
      // wordmark text can never stand in for a caption icon.
      expect(find.byType(MoriCaptionButton), findsNWidgets(4));
      for (final caption in find.byType(MoriCaptionButton).evaluate()) {
        expect(
          find.descendant(
            of: find.byWidget(caption.widget),
            matching: find.byType(CustomPaint),
          ),
          findsWidgets,
        );
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('MoriSegmentedControl', () {
    Future<String> pumpControl(
      WidgetTester tester, {
      required String selected,
      bool middleDisabled = false,
    }) async {
      late String current;
      current = selected;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => _themedApp(
            Center(
              child: MoriSegmentedControl<String>(
                semanticLabel: 'Shelf',
                segments: [
                  MoriSegment(value: 'one', label: 'One', count: 3),
                  MoriSegment(
                    value: 'two',
                    label: 'Two',
                    count: 5,
                    enabled: !middleDisabled,
                    tooltip: middleDisabled ? 'Unavailable' : null,
                  ),
                  const MoriSegment(value: 'three', label: 'Three'),
                ],
                value: current,
                onChanged: (value) => setState(() => current = value),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return current;
    }

    Future<void> focusControl(WidgetTester tester) async {
      await tester.tap(find.text('One'));
      await tester.pump();
    }

    testWidgets('arrow keys move selection and wrap at the ends', (
      tester,
    ) async {
      await pumpControl(tester, selected: 'one');
      await focusControl(tester);

      final handle = tester.ensureSemantics();

      // Assert every step: one -> two -> three -> wraps to one. (Asserting
      // only the wrap would also pass if arrows did nothing at all.)
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_checked(tester, 'Two, 5'), isTrue, reason: 'one Right -> Two');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(
        _checked(tester, 'Three'),
        isTrue,
        reason: 'second Right -> Three',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      // Wrapped back to one.
      expect(_checked(tester, 'One, 3'), isTrue, reason: 'wrapped to One');
      expect(_checked(tester, 'Two, 5'), isFalse);
      expect(_checked(tester, 'Three'), isFalse);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('Home and End jump to the first and last enabled segment', (
      tester,
    ) async {
      await pumpControl(tester, selected: 'two');
      await tester.tap(find.text('Two'));
      await tester.pump();

      final handle = tester.ensureSemantics();

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(_checked(tester, 'Three'), isTrue, reason: 'End -> Three');

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(_checked(tester, 'One, 3'), isTrue, reason: 'Home -> One');
      expect(_checked(tester, 'Three'), isFalse);
      handle.dispose();
    });

    testWidgets('disabled segments are skipped and explain themselves', (
      tester,
    ) async {
      await pumpControl(tester, selected: 'one', middleDisabled: true);
      await focusControl(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      // Selection must have skipped the disabled middle segment and landed
      // on Three: One loses its checked state.
      final handle = tester.ensureSemantics();
      expect(_checked(tester, 'Three'), isTrue);
      expect(_checked(tester, 'One, 3'), isFalse);
      expect(_checked(tester, 'Two, 5'), isFalse);
      expect(find.byTooltip('Unavailable'), findsOneWidget);

      // Tapping the disabled segment must not select it.
      await tester.tap(find.text('Two'));
      await tester.pump();
      expect(_checked(tester, 'Three'), isTrue);
      expect(tester.takeException(), isNull);
      handle.dispose();
    });

    testWidgets('segments expose radio-group semantics with counts', (
      tester,
    ) async {
      await pumpControl(tester, selected: 'two');
      final handle = tester.ensureSemantics();

      final two = tester.getSemantics(find.bySemanticsLabel('Two, 5'));
      expect(two.getSemanticsData().label, 'Two, 5');
      expect(_checked(tester, 'Two, 5'), isTrue);
      expect(
        two.getSemanticsData().flagsCollection.isInMutuallyExclusiveGroup,
        isTrue,
      );
      expect(_checked(tester, 'One, 3'), isFalse);
      handle.dispose();
    });

    testWidgets('the whole control is a single tab stop', (tester) async {
      await tester.pumpWidget(
        _themedApp(
          Column(
            children: [
              TextButton(onPressed: () {}, child: const Text('Before')),
              MoriSegmentedControl<String>(
                segments: const [
                  MoriSegment(value: 'a', label: 'A'),
                  MoriSegment(value: 'b', label: 'B'),
                  MoriSegment(value: 'c', label: 'C'),
                ],
                value: 'a',
                onChanged: (_) {},
              ),
              TextButton(onPressed: () {}, child: const Text('After')),
            ],
          ),
        ),
      );
      await tester.pump();

      // Mouse taps do not focus buttons here; a keyboard user tabs to
      // Before first, so focus it the keyboard way.
      Focus.of(tester.element(find.text('Before'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final controlFocus = find.descendant(
        of: find.byType(MoriSegmentedControl<String>),
        matching: find.byType(Focus),
      );
      expect(
        tester.widget<Focus>(controlFocus.first).focusNode!.hasFocus,
        isTrue,
        reason: 'one Tab from Before must land on the control',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        Focus.of(tester.element(find.text('After'))).hasFocus,
        isTrue,
        reason: 'the next Tab must leave the control — one stop, not three',
      );
    });
  });

  group('MoriSearchField', () {
    testWidgets('clear button, Esc and focus ring behave', (tester) async {
      final controller = TextEditingController();
      final focusNode = FocusNode();
      var clears = 0;
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        _themedApp(
          MoriSearchField(
            controller: controller,
            focusNode: focusNode,
            onChanged: (_) {},
            onClear: () {
              clears++;
              controller.clear();
            },
          ),
        ),
      );
      await tester.pump();

      MoriFocusRing ring() =>
          tester.widget<MoriFocusRing>(find.byType(MoriFocusRing));
      expect(ring().visible, isFalse);

      await tester.enterText(find.byType(TextField), 'dune');
      await tester.pump();
      expect(ring().visible, isTrue, reason: 'typing implies focus');
      expect(find.byTooltip(MoriStrings.searchClearTooltip), findsOneWidget);

      await tester.tap(find.byTooltip(MoriStrings.searchClearTooltip));
      await tester.pump();
      expect(controller.text, isEmpty);
      expect(clears, 1);

      await tester.enterText(find.byType(TextField), 'dune');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(controller.text, isEmpty, reason: 'Esc in the field clears it');
      expect(clears, 2);
    });
  });

  group('showMoriSheet', () {
    late Future<int?> result;
    final secondNode = FocusNode();

    Future<void> pumpHost(
      WidgetTester tester, {
      bool dismissible = true,
      bool useInitialFocus = false,
      bool reducedMotion = false,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: MoriTheme.light(),
          darkTheme: MoriTheme.dark(),
          builder: reducedMotion
              ? (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: true),
                  child: child!,
                )
              : null,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () {
                    result = showMoriSheet<int>(
                      context,
                      (sheetContext) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Sheet title'),
                          MoriButton(
                            key: const ValueKey('sheet-first'),
                            label: 'First',
                            autofocus: true,
                            onPressed: () {},
                          ),
                          MoriButton(
                            key: const ValueKey('sheet-second'),
                            label: 'Answer',
                            focusNode: useInitialFocus ? secondNode : null,
                            onPressed: () => Navigator.of(sheetContext).pop(42),
                          ),
                        ],
                      ),
                      barrierDismissible: dismissible,
                      initialFocus: useInitialFocus ? secondNode : null,
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('Esc closes a dismissible sheet and restores focus', (
      tester,
    ) async {
      await pumpHost(tester);
      // A mouse tap alone does not focus a button; a keyboard user tabs to
      // it first (Enter opens the sheet), so focus it the keyboard way.
      Focus.of(tester.element(find.text('Open'))).requestFocus();
      await tester.pump();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Sheet title'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text('Sheet title'), findsNothing);
      expect(await result, isNull);
      expect(
        Focus.of(tester.element(find.text('Open'))).hasFocus,
        isTrue,
        reason: 'focus returns to the control that opened the sheet',
      );
    });

    testWidgets('a non-dismissible sheet ignores Esc and scrim taps', (
      tester,
    ) async {
      await pumpHost(tester, dismissible: false);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Sheet title'), findsOneWidget);

      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      expect(find.text('Sheet title'), findsOneWidget);
    });

    testWidgets('focus is trapped inside while the sheet is open', (
      tester,
    ) async {
      await pumpHost(tester);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      for (var i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }

      expect(
        Focus.of(tester.element(find.text('Open'))).hasFocus,
        isFalse,
        reason: 'Tab must never escape back to the host screen',
      );
      final firstFocused = Focus.of(
        tester.element(find.byKey(const ValueKey('sheet-first'))),
      ).hasFocus;
      final secondFocused = Focus.of(
        tester.element(find.byKey(const ValueKey('sheet-second'))),
      ).hasFocus;
      expect(
        firstFocused || secondFocused,
        isTrue,
        reason: 'focus stays on a sheet control',
      );
    });

    testWidgets('initial focus is honoured and the pop result is returned', (
      tester,
    ) async {
      await pumpHost(tester, useInitialFocus: true);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(
        Focus.of(tester.element(find.byKey(const ValueKey('sheet-second'))))
            .hasFocus,
        isTrue,
      );

      await tester.tap(find.text('Answer'));
      await tester.pumpAndSettle();
      expect(await result, 42);
    });

    testWidgets('reduced motion shows the sheet with no enter animation', (
      tester,
    ) async {
      await pumpHost(tester, reducedMotion: true);
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Sheet title'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('Sheet title'),
          matching: find.byType(Opacity),
        ),
        findsNothing,
        reason: 'the fade/slide wrapper must not exist under reduced motion',
      );
    });
  });

  group('MoriButton variants', () {
    testWidgets('tones render, loading disables, sizes are 32 and 40', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _themedApp(
          Wrap(
            children: [
              MoriButton(
                label: 'Go',
                tone: MoriButtonTone.primary,
                onPressed: () => taps++,
              ),
              const MoriButton(
                label: 'Quiet',
                tone: MoriButtonTone.ghost,
                onPressed: null,
              ),
              MoriButton(
                label: 'Delete',
                tone: MoriButtonTone.destructive,
                size: MoriButtonSize.small,
                onPressed: () => taps++,
              ),
              MoriButton(
                label: 'Working',
                isLoading: true,
                onPressed: () => taps++,
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Go'));
      await tester.pump();
      expect(taps, 1);

      await tester.tap(find.text('Working'));
      await tester.pump();
      expect(taps, 1, reason: 'a loading button must not activate');
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      final small = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.widgetWithText(MoriButton, 'Delete'),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      expect(small.constraints?.minHeight, MoriButtonSize.small.height);
      final regular = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.widgetWithText(MoriButton, 'Go'),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      expect(regular.constraints?.minHeight, MoriButtonSize.regular.height);
    });
  });

  group('page headers', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        'every screen header shares the content left edge (${mode.name})',
        (tester) async {
          await _pumpApp(tester, mode: mode);
          final sidebarWidth = tester.getSize(find.byType(MoriSidebar)).width;

          final offsets = <double>{};
          for (final destination in MoriDestination.values) {
            await tester.tap(
              find.descendant(
                of: find.byType(MoriSidebar),
                matching: find.text(destination.label),
              ),
            );
            await tester.pumpAndSettle();

            final headerTitle = find.descendant(
              of: find.byType(MoriPageHeader),
              matching: find.text(destination.label),
            );
            expect(
              headerTitle,
              findsOneWidget,
              reason: '${destination.label} must use MoriPageHeader',
            );
            final dx = tester.getTopLeft(headerTitle).dx;
            expect(dx - sidebarWidth, MoriSpacing.pageSide);
            offsets.add(dx - sidebarWidth);
          }
          expect(
            offsets,
            hasLength(1),
            reason: 'all screens share one header left edge',
          );
        },
      );
    }
  });

  group('small window at large text', () {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('every screen fits 1100px at 150% text (${mode.name})', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          mode: mode,
          size: const Size(1100, 680),
          textScale: 1.5,
        );
        expect(tester.takeException(), isNull);

        const shortcuts = [
          LogicalKeyboardKey.digit2,
          LogicalKeyboardKey.digit3,
          LogicalKeyboardKey.digit4,
          LogicalKeyboardKey.digit5,
          LogicalKeyboardKey.comma,
          LogicalKeyboardKey.digit1,
        ];
        for (final key in shortcuts) {
          await _pressControl(tester, key);
          expect(
            tester.takeException(),
            isNull,
            reason: 'overflow after $key in ${mode.name}',
          );
        }
      });
    }
  });
}
