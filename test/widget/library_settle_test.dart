import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/providers/data_providers.dart';
import 'package:mori/app/theme/app_theme.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/read_models/continue_entry.dart';
import 'package:mori/domain/read_models/library_card_stats.dart';
import 'package:mori/domain/read_models/library_item.dart';
import 'package:mori/features/library/presentation/library_screen.dart';
import 'package:mori/features/library/presentation/widgets/continue_reading_card.dart';
import 'package:mori/features/library/presentation/widgets/library_card.dart';

import '../support/repository_support.dart';
import 'library_harness.dart';

/// 0.6.3 step 1: why the Library harness hung, one hypothesis at a time.
///
/// Each case prints `hasScheduledFrame` after a second of fake time, so the
/// report can quote raw evidence. The cases double as regression coverage for
/// the one product bug found: a continue card with no saved fraction rendered
/// an *indeterminate* progress bar, whose animation never stops and blocks
/// `pumpAndSettle` forever.
///
/// `pumpAndSettle` here always carries a short timeout, so a regression is a
/// readable "pumpAndSettle timed out" failure instead of a hung test run.
const _settleBudget = Duration(seconds: 2);

Future<void> _report(WidgetTester tester, String label) async {
  await tester.pump(const Duration(seconds: 1));
  debugPrint(
    'DIAGNOSIS $label: hasScheduledFrame=${tester.binding.hasScheduledFrame}',
  );
}

Future<void> _settleOrFail(WidgetTester tester, String label) async {
  final frames = await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    _settleBudget,
  );
  debugPrint('DIAGNOSIS $label: pumpAndSettle frames=$frames');
}

void main() {
  testWidgets('A: fixed provider data leaves no scheduled frame', (
    tester,
  ) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Hollow Lantern')],
      stats: <String, LibraryCardStats>{
        'm1': cardStats('m1', total: 5, read: 2),
      },
      continueEntries: <ContinueEntry>[
        continueEntry(
          mangaId: 'm1',
          title: 'Hollow Lantern',
          chapterId: 'c2',
          chapterDisplay: '2',
          pageIndex: 3,
          progressFraction: 0.2,
        ),
      ],
    );

    await harness.pump(tester);
    await _report(tester, 'A fixed data');
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(find.text('Hollow Lantern'), findsWidgets);
    await _settleOrFail(tester, 'A');
  });

  testWidgets('B: a focused search field does not block settling', (
    tester,
  ) async {
    // The cursor blinks while the field has focus. That schedules frames
    // between blink timers, but never a *pending* one, so settling still ends.
    EditableText.debugDeterministicCursor = false;
    addTearDown(() => EditableText.debugDeterministicCursor = false);

    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Hollow Lantern')],
    );
    await harness.pump(tester);
    await tester.tap(find.byType(TextField));
    await _report(tester, 'B focused field');
    await _settleOrFail(tester, 'B');

    // Deterministic cursor is the harness fix for tests that need a quiet tree.
    EditableText.debugDeterministicCursor = true;
    await _settleOrFail(tester, 'B deterministic cursor');
  });

  testWidgets('C: a resume card with no saved fraction settles', (
    tester,
  ) async {
    final harness = LibraryHarness(
      items: <LibraryItem>[libraryItem(id: 'm1', title: 'Hollow Lantern')],
      stats: <String, LibraryCardStats>{
        'm1': cardStats('m1', total: 5, read: 2),
      },
      continueEntries: <ContinueEntry>[
        // Exactly what `saveProgress(progress: ReadingProgress.none())` stores:
        // a chapter that was opened but never scrolled.
        continueEntry(
          mangaId: 'm1',
          title: 'Hollow Lantern',
          chapterId: 'c2',
          chapterDisplay: '2',
        ),
      ],
    );

    await harness.pump(tester);
    expect(find.text('Ch. 2 · page 1'), findsOneWidget);

    final barFinder = find.descendant(
      of: find.byType(ContinueReadingCard),
      matching: find.byType(LinearProgressIndicator),
    );
    final bar = tester.widget<LinearProgressIndicator>(barFinder);
    // A null value means *indeterminate* to LinearProgressIndicator: it repeats
    // its animation forever. No position saved is zero progress, not "loading".
    debugPrint('DIAGNOSIS C progress bar value=${bar.value}');
    await _report(tester, 'C null fraction');
    // Before the fix this call times out: the indeterminate bar never settles.
    await _settleOrFail(tester, 'C');
    expect(tester.widget<LinearProgressIndicator>(barFinder).value, 0.0);
  });

  testWidgets('D: real Drift streams settle when pumped inside runAsync', (
    tester,
  ) async {
    // The Drift query uses real async work, so the whole interaction runs
    // inside runAsync — the same convention the existing Library tests use.
    await tester.runAsync(() async {
      final db = createTestDatabase();
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator();
      await DriftSourceRepository(db, clock: clock).ensureBuiltinSources();
      await DriftLibraryRepository(db, ids: ids, clock: clock).add(
        LibraryAddition(
          title: 'Drift Tale',
          sourceId: 'local',
          sourceMangaKey: 'drift',
          libraryStatus: LibraryStatus.reading,
          chapters: const <ChapterDraft>[
            ChapterDraft(sourceChapterKey: 'c1', numberDisplay: '1', number: 1),
          ],
        ),
      );

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 900);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(clock),
            idGeneratorProvider.overrideWithValue(ids),
          ],
          child: MaterialApp(
            theme: MoriTheme.light(),
            home: const Scaffold(body: LibraryScreen()),
          ),
        ),
      );

      await _report(tester, 'D real Drift providers');
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      debugPrint(
        'DIAGNOSIS D cards=${find.byType(LibraryCard).evaluate().length} '
        'texts=${tester.allWidgets.whereType<Text>().map((t) => t.data).take(30).toList()}',
      );
      expect(find.text('Drift Tale'), findsOneWidget);
      await _settleOrFail(tester, 'D');

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));
}
