import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/app/mori_app.dart';
import 'package:mori/app/shell/mori_destination.dart';
import 'package:mori/app/shell/sidebar/mori_sidebar.dart';
import 'package:mori/app/theme/spacing.dart';
import 'package:mori/domain/read_models/continue_entry.dart';
import 'package:mori/domain/read_models/library_card_stats.dart';
import 'package:mori/domain/read_models/library_item.dart';
import 'package:mori/features/library/application/library_providers.dart';

/// Pumps the whole app at a given logical window size.
///
/// The size matters: `docs/DESIGN.md` §3.4 force-collapses the sidebar below 1200
/// logical pixels, and the default 800×600 test surface is below it.
Future<void> _pumpApp(
  WidgetTester tester, {
  Size size = const Size(1440, 900),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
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

double _sidebarWidth(WidgetTester tester) =>
    tester.getSize(find.byType(MoriSidebar)).width;

void main() {
  testWidgets('shell renders the title bar and every destination', (
    tester,
  ) async {
    await _pumpApp(tester);

    expect(find.text('MORI'), findsOneWidget);
    for (final destination in MoriDestination.primary) {
      expect(
        find.descendant(
          of: find.byType(MoriSidebar),
          matching: find.text(destination.label),
        ),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(
        of: find.byType(MoriSidebar),
        matching: find.text(MoriDestination.secondary.label),
      ),
      findsOneWidget,
    );
  });

  testWidgets('window caption buttons are present with labels', (tester) async {
    await _pumpApp(tester);

    // They are disabled under `flutter test` because there is no native window, but
    // they must still exist — a missing caption button would be an unclosable window.
    expect(find.byTooltip('Minimize'), findsOneWidget);
    expect(find.byTooltip('Maximize'), findsOneWidget);
    expect(find.byTooltip('Close'), findsOneWidget);
  });

  testWidgets('sidebar starts expanded at the design width', (tester) async {
    await _pumpApp(tester);

    expect(_sidebarWidth(tester), MoriSpacing.sidebarExpanded);
  });

  testWidgets('Ctrl+B collapses and re-expands the sidebar', (tester) async {
    await _pumpApp(tester);
    expect(_sidebarWidth(tester), MoriSpacing.sidebarExpanded);

    await _pressControl(tester, LogicalKeyboardKey.keyB);
    expect(_sidebarWidth(tester), MoriSpacing.sidebarCollapsed);
    // A collapsed rail is icon-only, so the label has to be recoverable on hover.
    expect(find.byTooltip('Library  ·  Ctrl+2'), findsOneWidget);

    await _pressControl(tester, LogicalKeyboardKey.keyB);
    expect(_sidebarWidth(tester), MoriSpacing.sidebarExpanded);
  });

  testWidgets('Ctrl+2 opens the library section', (tester) async {
    await _pumpApp(tester);

    await _pressControl(tester, LogicalKeyboardKey.digit2);

    expect(find.text('Your library is empty'), findsOneWidget);
  });

  testWidgets('Ctrl+comma opens settings', (tester) async {
    await _pumpApp(tester);

    await _pressControl(tester, LogicalKeyboardKey.comma);

    expect(find.text('Settings are not built yet'), findsOneWidget);
  });

  testWidgets('a narrow window force-collapses the sidebar', (tester) async {
    await _pumpApp(tester, size: const Size(1100, 680));

    expect(_sidebarWidth(tester), MoriSpacing.sidebarCollapsed);
  });

  testWidgets('a narrow window ignores Ctrl+B instead of pretending', (
    tester,
  ) async {
    await _pumpApp(tester, size: const Size(1100, 680));

    await _pressControl(tester, LogicalKeyboardKey.keyB);

    expect(_sidebarWidth(tester), MoriSpacing.sidebarCollapsed);
  });

  testWidgets('tapping a destination switches section', (tester) async {
    await _pumpApp(tester);

    await tester.tap(find.text(MoriDestination.history.label));
    await tester.pumpAndSettle();

    expect(find.text('No reading history yet'), findsOneWidget);
  });
}
