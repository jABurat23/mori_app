import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/theme/app_theme.dart';
import 'package:mori/domain/entities/library_entry.dart';
import 'package:mori/domain/entities/manga.dart';
import 'package:mori/domain/read_models/continue_entry.dart';
import 'package:mori/domain/read_models/library_card_stats.dart';
import 'package:mori/domain/read_models/library_item.dart';
import 'package:mori/features/library/presentation/widgets/continue_reading_card.dart';
import 'package:mori/features/library/presentation/widgets/library_card.dart';

/// Step 0a regression (0.6.3 review): progress bars must be determinate.
///
/// A `null` value on a progress indicator is *indeterminate* to Material and
/// animates forever, which lies about a chapter that was opened but never
/// scrolled. The two `CircularProgressIndicator`s elsewhere (button loading,
/// sources loading) are genuine spinners and stay indeterminate by design.
void main() {
  final now = DateTime.utc(2026, 12, 7);

  LibraryItem item(String id) => LibraryItem(
    manga: Manga(id: id, title: 'Title $id', createdAt: now, updatedAt: now),
    entry: LibraryEntry(mangaId: id, addedAt: now),
  );

  Widget wrap(Widget child) => MaterialApp(
    theme: MoriTheme.light(),
    home: Scaffold(body: SizedBox(width: 320, child: child)),
  );

  testWidgets('library card progress bar is determinate at zero read', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        LibraryCard(
          item: item('m1'),
          stats: const LibraryCardStats(
            mangaId: 'm1',
            totalChapters: 4,
            readChapters: 0,
          ),
          onOpen: () {},
          onMenuAction: (ctx, item, action, [status]) {},
        ),
      ),
    );

    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 0.0);
  });

  testWidgets('library card progress bar reflects the read fraction', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        LibraryCard(
          item: item('m1'),
          stats: const LibraryCardStats(
            mangaId: 'm1',
            totalChapters: 4,
            readChapters: 2,
          ),
          onOpen: () {},
          onMenuAction: (ctx, item, action, [status]) {},
        ),
      ),
    );

    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 0.5);
  });

  testWidgets('continue reading bar is zero (not indeterminate) with no saved '
      'fraction', (tester) async {
    await tester.pumpWidget(
      wrap(
        ContinueReadingCard(
          entry: ContinueEntry(
            mangaId: 'm1',
            mangaTitle: 'Title m1',
            chapterId: 'c1',
            mangaSourceId: 'ms1',
            chapterNumberDisplay: '3',
            isNext: false,
            readAt: now,
          ),
          onTap: () {},
        ),
      ),
    );

    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 0.0);
  });
}
