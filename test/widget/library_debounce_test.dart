import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'library_harness.dart';

/// The production debounce is a `Future.delayed`, which `testWidgets` runs in its
/// fake-async zone, so `tester.pump(Duration)` drives it exactly. No real time,
/// no `runAsync`: the fake repository answers with an already-completed future,
/// so there is no clock to race.
void main() {
  testWidgets(
    'search debounce: no search before 250 ms, one after, retype resets',
    (tester) async {
      final harness = LibraryHarness(
        items: [
          libraryItem(id: 'm1', title: 'Quiet Engine'),
          libraryItem(id: 'm2', title: 'Hollow Lantern'),
        ],
      );
      await harness.pump(tester);

      final field = find.byType(TextField);
      expect(field, findsOneWidget);

      await tester.enterText(field, 'Qui');
      await tester.pump();
      expect(
        harness.repository.callsTo('search'),
        isEmpty,
        reason: 'typing alone must not search',
      );

      // 249 ms of fake time: still inside the window.
      await tester.pump(const Duration(milliseconds: 249));
      expect(
        harness.repository.callsTo('search'),
        isEmpty,
        reason: 'must not search before 250 ms',
      );

      // One more fake millisecond crosses the window.
      await tester.pump(const Duration(milliseconds: 1));
      final first = harness.repository.callsTo('search');
      expect(first, hasLength(1), reason: 'one search after the window');
      expect(first.single.arguments['query'], 'Qui');

      // Typing again starts a new window instead of searching immediately.
      await tester.enterText(field, 'Quiet');
      await tester.pump();
      expect(harness.repository.callsTo('search'), hasLength(1));

      await tester.pump(const Duration(milliseconds: 249));
      expect(
        harness.repository.callsTo('search'),
        hasLength(1),
        reason: 'retype resets the timer',
      );

      await tester.pump(const Duration(milliseconds: 1));
      final second = harness.repository.callsTo('search');
      expect(second, hasLength(2), reason: 'one search after the reset');
      expect(second.last.arguments['query'], 'Quiet');
    },
  );
}
