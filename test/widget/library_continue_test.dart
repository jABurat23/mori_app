import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/theme/mori_colors.dart';
import 'package:mori/domain/read_models/continue_entry.dart';
import 'package:mori/domain/read_models/library_card_stats.dart';
import 'package:mori/features/library/application/library_providers.dart';
import 'package:mori/features/library/presentation/widgets/continue_reading_card.dart';

class _Recorder implements ReaderNavigator {
  final calls = <({String mangaId, String chapterId, int? pageIndex})>[];

  @override
  void openChapter({
    required String mangaId,
    required String chapterId,
    int? pageIndex,
  }) {
    calls.add((mangaId: mangaId, chapterId: chapterId, pageIndex: pageIndex));
  }
}

ContinueEntry _entry({
  required String mangaId,
  required String title,
  required String chapterId,
  required String display,
  bool isNext = false,
  int? page,
  double? fraction,
  String? cover,
}) => ContinueEntry(
  mangaId: mangaId,
  mangaTitle: title,
  coverPath: cover,
  chapterId: chapterId,
  mangaSourceId: 'src',
  chapterNumberDisplay: display,
  resumePageIndex: page,
  progressFraction: fraction,
  isNext: isNext,
  readAt: DateTime.utc(2026),
);

void main() {
  testWidgets('continue card shows the resume page and the next/unread label', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [MoriColors.light]),
        home: Scaffold(
          body: Row(
            children: [
              ContinueReadingCard(
                entry: _entry(
                  mangaId: 'm1',
                  title: 'Resume Tale',
                  chapterId: 'c48',
                  display: '48',
                  page: 11,
                  fraction: 0.4,
                ),
                onTap: () {},
              ),
              ContinueReadingCard(
                entry: _entry(
                  mangaId: 'm2',
                  title: 'Next Tale',
                  chapterId: 'c8',
                  display: '8',
                  isNext: true,
                ),
                stats: const LibraryCardStats(
                  mangaId: 'm2',
                  totalChapters: 19,
                  readChapters: 7,
                ),
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Ch. 48 · page 12'), findsOneWidget);
    expect(find.text('Next: Ch. 8 · 12 unread'), findsOneWidget);
    // The next entry has no saved position: its bar is hidden.
    expect(
      find.descendant(
        of: find.textContaining('Next: Ch. 8'),
        matching: find.byType(LinearProgressIndicator),
      ),
      findsNothing,
    );
  });

  testWidgets(
    'continue card shows Oneshot and Extra 1 labels without Ch. prefix',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: const [MoriColors.light]),
          home: Scaffold(
            body: Row(
              children: [
                ContinueReadingCard(
                  entry: _entry(
                    mangaId: 'm3',
                    title: 'Oneshot Tale',
                    chapterId: 'c1',
                    display: 'Oneshot',
                    page: 0,
                  ),
                  onTap: () {},
                ),
                ContinueReadingCard(
                  entry: _entry(
                    mangaId: 'm4',
                    title: 'Extra Tale',
                    chapterId: 'c2',
                    display: 'Extra 1',
                    page: 3,
                  ),
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Oneshot · page 1'), findsOneWidget);
      expect(find.text('Extra 1 · page 4'), findsOneWidget);
    },
  );

  testWidgets('continue row activation passes the entry ids and page', (
    tester,
  ) async {
    final recorder = _Recorder();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [readerNavigatorProvider.overrideWithValue(recorder)],
        child: MaterialApp(
          theme: ThemeData(extensions: const [MoriColors.light]),
          home: Scaffold(
            body: ContinueReadingCard(
              entry: _entry(
                mangaId: 'm9',
                title: 'Activation Tale',
                chapterId: 'c42',
                display: '42',
                page: 7,
                fraction: 0.2,
              ),
              onTap: () => recorder.openChapter(
                mangaId: 'm9',
                chapterId: 'c42',
                pageIndex: 7,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(ContinueReadingCard));
    await tester.pump();
    expect(recorder.calls, hasLength(1));
    expect(recorder.calls.single.mangaId, 'm9');
    expect(recorder.calls.single.chapterId, 'c42');
    expect(recorder.calls.single.pageIndex, 7);
  });
}
