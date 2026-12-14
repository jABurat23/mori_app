import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/theme/app_theme.dart';
import 'package:mori/core/l10n/mori_strings.dart';
import 'package:mori/shared/icons/mori_icons.dart';
import 'package:mori/shared/widgets/mori_button.dart';
import 'package:mori/shared/widgets/mori_page.dart';

import 'browse_harness.dart';
import 'library_harness.dart';

/// The width a [MoriButton] takes when nothing forces it wider.
///
/// Measured, not computed: the button is rendered in a loose slot (`Align`
/// hands out `0..maxWidth`) and its width read back. Comparing the empty-state
/// action against this is what proves the slot no longer stretches it — no
/// hardcoded padding arithmetic that could drift from the button's own tokens.
Future<double> looseButtonWidth(WidgetTester tester, String label) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: MoriTheme.light(),
      darkTheme: MoriTheme.dark(),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: MoriButton(label: label, onPressed: () {}),
        ),
      ),
    ),
  );
  await tester.pump();
  return tester.getSize(find.widgetWithText(MoriButton, label)).width;
}

/// Asserts the empty state's action is sized like the loose button — never
/// stretched to the slot — and horizontally centred.
///
/// The reference is measured after the screen is pumped so it inherits the
/// test's text scale; the screen's geometry is captured first because pumping
/// the reference replaces the tree.
Future<void> expectActionSizedToLabel(
  WidgetTester tester, {
  required String label,
  required Future<void> Function() pumpScreen,
}) async {
  await pumpScreen();

  final button = find.widgetWithText(MoriButton, label);
  expect(button, findsOneWidget);

  final width = tester.getSize(button).width;
  final centre = tester.getCenter(button).dx;
  final slot = find.byType(MoriEmptyState);
  final slotWidth = tester.getSize(slot).width;
  final slotCentre = tester.getCenter(slot).dx;

  final loose = await looseButtonWidth(tester, label);

  expect(
    width,
    moreOrLessEquals(math.max(120, loose), epsilon: 0.5),
    reason:
        'the "$label" action must shrink to its label (or the 120px floor), '
        'not stretch to the empty-state slot',
  );
  expect(
    width,
    lessThan(slotWidth),
    reason: 'a stretched action is the regression this guards',
  );
  expect(
    centre,
    moreOrLessEquals(slotCentre, epsilon: 0.5),
    reason: 'the action must be centred in the empty state',
  );
}

/// Runs [body] with the platform brightness pinned, then restores it.
Future<void> withBrightness(
  WidgetTester tester,
  Brightness brightness,
  Future<void> Function() body,
) async {
  tester.binding.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(
    tester.binding.platformDispatcher.clearPlatformBrightnessTestValue,
  );
  await body();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'Library empty state: action is label-sized at 150% (${brightness.name})',
      (tester) async {
        await withBrightness(tester, brightness, () async {
          await expectActionSizedToLabel(
            tester,
            label: MoriStrings.goToBrowse,
            pumpScreen: () => LibraryHarness().pump(tester, textScale: 1.5),
          );
        });
      },
    );

    testWidgets('Browse empty state: Choose folder is label-sized at 150% '
        '(${brightness.name})', (tester) async {
      await withBrightness(tester, brightness, () async {
        await expectActionSizedToLabel(
          tester,
          label: MoriStrings.chooseFolder,
          pumpScreen: () =>
              BrowseHarness(folder: null).pump(tester, textScale: 1.5),
        );
      });
    });
  }

  testWidgets('a short action keeps the 120px floor and stays centred', (
    tester,
  ) async {
    await expectActionSizedToLabel(
      tester,
      label: 'OK',
      pumpScreen: () async {
        await tester.pumpWidget(
          MaterialApp(
            theme: MoriTheme.light(),
            home: Scaffold(
              body: MoriEmptyState(
                icon: MoriIcons.library,
                title: 'Nothing here',
                message: 'Nothing to see yet.',
                action: MoriButton(label: 'OK', onPressed: () {}),
              ),
            ),
          ),
        );
        await tester.pump();
      },
    );
  });

  testWidgets('a longer label grows past the floor without stretching', (
    tester,
  ) async {
    const label = 'Another folder';
    await expectActionSizedToLabel(
      tester,
      label: label,
      pumpScreen: () async {
        await tester.pumpWidget(
          MaterialApp(
            theme: MoriTheme.light(),
            home: Scaffold(
              body: MoriEmptyState(
                icon: MoriIcons.folderOpen,
                title: 'Nothing here',
                message: 'Nothing to see yet.',
                action: MoriButton(label: label, onPressed: () {}),
              ),
            ),
          ),
        );
        await tester.pump();
      },
    );
  });
}
