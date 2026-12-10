import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/startup_failure_app.dart';
import 'package:mori/app/startup_result.dart';
import 'package:mori/app/theme/app_theme.dart';
import 'package:mori/core/l10n/mori_strings.dart';
import 'package:mori/shared/widgets/mori_button.dart';
import 'package:mori/shared/widgets/mori_focus_ring.dart';

const String _path = r'C:\Users\test\AppData\Local\MORI\mori.sqlite';

StartupFailure _failure(StartupFailureKind kind) => StartupFailure(
  kind: kind,
  message: switch (kind) {
    StartupFailureKind.databaseTooNew =>
      MoriStrings.startupDatabaseTooNewMessage,
    StartupFailureKind.cannotOpen => MoriStrings.startupCannotOpenMessage,
  },
  databasePath: _path,
);

Widget _host(StartupFailure failure, {double textScale = 1.0}) => MaterialApp(
  theme: MoriTheme.light(),
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
    child: StartupFailureScreen(failure: failure, onQuit: () {}),
  ),
);

Future<void> _pump(
  WidgetTester tester,
  StartupFailure failure, {
  double textScale = 1.0,
  Size size = const Size(1100, 680),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_host(failure, textScale: textScale));
  await tester.pumpAndSettle();
}

void main() {
  for (final kind in StartupFailureKind.values) {
    testWidgets('${kind.name} renders the copy, path and both buttons', (
      tester,
    ) async {
      await _pump(tester, _failure(kind));

      expect(find.text(MoriStrings.startupFailureTitle), findsOneWidget);
      expect(find.text(_failure(kind).message), findsOneWidget);
      expect(find.text(_path), findsOneWidget);
      expect(
        find.widgetWithText(MoriButton, MoriStrings.copyPath),
        findsOneWidget,
      );
      expect(find.widgetWithText(MoriButton, MoriStrings.quit), findsOneWidget);
    });
  }

  testWidgets('the buttons are keyboard focusable with the focus ring', (
    tester,
  ) async {
    await _pump(tester, _failure(StartupFailureKind.cannotOpen));

    var ringVisible = false;
    for (var press = 0; press < 4 && !ringVisible; press++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      ringVisible = tester
          .widgetList<MoriFocusRing>(find.byType(MoriFocusRing))
          .any((ring) => ring.visible);
    }

    expect(ringVisible, isTrue);
  });

  testWidgets('does not overflow at 1100 px and 150% text scale', (
    tester,
  ) async {
    await _pump(
      tester,
      _failure(StartupFailureKind.databaseTooNew),
      textScale: 1.5,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('does not overflow at 1100 px and 100% text scale', (
    tester,
  ) async {
    await _pump(tester, _failure(StartupFailureKind.cannotOpen));

    expect(tester.takeException(), isNull);
  });
}
