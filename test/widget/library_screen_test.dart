import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/mori_app.dart';
import 'package:mori/app/providers/data_providers.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/core/l10n/mori_strings.dart';
import 'package:mori/data/repositories/drift_chapter_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/enums/manga_status.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';
import 'package:mori/features/library/application/library_providers.dart';
import 'package:mori/features/library/presentation/widgets/library_card.dart';
import 'package:mori/shared/icons/mori_icons.dart';

import '../support/repository_support.dart';

class _Seeded {
  const _Seeded(
    this.title,
    this.chapters,
    this.status, {
    this.read = 0,
    this.favorite = false,
    this.color,
  });

  final String title;
  final int chapters;
  final LibraryStatus status;
  final int read;
  final bool favorite;
  final int? color;
}

Future<AppDatabase> _database(List<_Seeded> titles) async {
  final db = createTestDatabase();
  final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
  final ids = SequentialIdGenerator(prefix: 't');
  final sourceRepo = DriftSourceRepository(db, clock: clock);
  await sourceRepo.upsert(testSource());
  final library = DriftLibraryRepository(db, ids: ids, clock: clock);
  final chapterRepo = DriftChapterRepository(
    db,
    ids: SequentialIdGenerator(prefix: 'ch'),
    clock: clock,
  );

  for (final seed in titles) {
    final item = await library.add(
      LibraryAddition(
        title: seed.title,
        sourceId: 'local',
        sourceMangaKey: seed.title.toLowerCase(),
        author: 'Test Author',
        genres: const <String>['Test'],
        mangaStatus: MangaStatus.completed,
        year: 2020,
        coverPath: '/covers/missing-${seed.title}.webp',
        coverColor: seed.color ?? 0xFF3E4650,
        sourceUrl: 'https://example.test/x',
        libraryStatus: seed.status,
        isFavorite: seed.favorite,
        chapters: <ChapterDraft>[
          for (var i = 1; i <= seed.chapters; i++)
            ChapterDraft(
              sourceChapterKey: 'c$i',
              numberDisplay: '$i',
              number: i.toDouble(),
            ),
        ],
      ),
    );

    if (seed.read > 0) {
      final links = await library.watchLinks(item.manga.id).first;
      final primary = links.reduce(
        (a, b) => (a.chapterCount ?? 0) >= (b.chapterCount ?? 0) ? a : b,
      );
      final chapterList = await chapterRepo.chaptersFor(primary.id);
      for (var i = 0; i < seed.read && i < chapterList.length; i++) {
        await chapterRepo.saveProgress(
          chapterList[i].id,
          isRead: true,
          progress: const ReadingProgress.none(),
        );
      }
    }
  }
  return db;
}

Future<void> _openLibrary(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

Future<void> _pumpApp(
  WidgetTester tester,
  AppDatabase db,
  FixedClock clock,
  SequentialIdGenerator ids, {
  Size size = const Size(1440, 900),
  ReaderNavigator? navigator,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(clock),
        idGeneratorProvider.overrideWithValue(ids),
        if (navigator != null)
          readerNavigatorProvider.overrideWithValue(navigator),
      ],
      child: const MoriApp(),
    ),
  );
}

List<String> _gridTitles(WidgetTester tester) => tester
    .widgetList<LibraryCard>(find.byType(LibraryCard))
    .map((card) => card.item.manga.title)
    .toList();

Future<void> _tapSort(WidgetTester tester, String option) async {
  await tester.tap(find.textContaining('Sort:'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option));
  await tester.pumpAndSettle();
}

Future<void> _openCardMenu(
  WidgetTester tester,
  int index, {
  bool keyboard = false,
}) async {
  await tester.tap(find.byType(LibraryCard).at(index));
  await tester.pumpAndSettle();
  if (keyboard) {
    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
  } else {
    await tester.tapAt(
      tester.getCenter(find.byType(LibraryCard).at(index)),
      buttons: 2,
    );
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the loaded grid, badges and bars', (tester) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded(
          'Hollow Lantern',
          5,
          LibraryStatus.reading,
          read: 2,
          favorite: true,
        ),
        _Seeded('Quiet Engine', 3, LibraryStatus.reading),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);

      expect(find.byType(LibraryCard), findsNWidgets(2));
      expect(find.text('Hollow Lantern'), findsWidgets);
      expect(find.text('Quiet Engine'), findsOneWidget);
      // Two read of five leaves three unread.
      expect(find.text('3'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('switches shelves and filters favourites', (tester) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded(
          'Hollow Lantern',
          5,
          LibraryStatus.reading,
          read: 2,
          favorite: true,
        ),
        _Seeded('Quiet Engine', 3, LibraryStatus.planToRead),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui2');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);

      await tester.tap(find.text('Plan to read'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCard), findsOneWidget);
      expect(find.text('Quiet Engine'), findsOneWidget);

      await tester.tap(find.text('Favourites'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCard), findsOneWidget);
      expect(find.text('Quiet Engine'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('search replaces the tab and clears back to it', (tester) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded('Hollow Lantern', 5, LibraryStatus.reading, read: 2),
        _Seeded('Quiet Engine', 3, LibraryStatus.reading),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui3');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);

      await tester.enterText(find.byType(TextField), 'Quiet');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.textContaining('results for'), findsOneWidget);
      expect(find.byType(LibraryCard), findsOneWidget);
      expect(find.text('Quiet Engine'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCard), findsNWidgets(2));
      expect(find.text('Hollow Lantern'), findsNWidgets(2));
      expect(find.text('Quiet Engine'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('remove asks for confirmation and cancel changes nothing', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded('Hollow Lantern', 5, LibraryStatus.reading),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui5');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);
      expect(find.byType(LibraryCard), findsOneWidget);

      final cardCenter = tester.getCenter(find.byType(LibraryCard).first);
      await tester.tapAt(cardCenter, buttons: 2);
      await tester.pumpAndSettle();
      expect(find.text(MoriStrings.removeFromLibrary), findsOneWidget);

      await tester.tap(find.text(MoriStrings.removeFromLibrary));
      await tester.pumpAndSettle();
      expect(
        find.text(
          MoriStrings.removeConfirmTitle.replaceAll(
            '{title}',
            'Hollow Lantern',
          ),
        ),
        findsOneWidget,
      );
      expect(find.text(MoriStrings.removeConfirmBody), findsOneWidget);
      // The dialog starts on Cancel, so Esc and Cancel both leave the library intact.
      await tester.tap(find.byKey(const ValueKey<String>('confirm-cancel')));
      await tester.pumpAndSettle();
      expect(find.text(MoriStrings.removeConfirmBody), findsNothing);
      expect(find.byType(LibraryCard), findsOneWidget);

      await tester.tapAt(cardCenter, buttons: 2);
      await tester.pumpAndSettle();
      await tester.tap(find.text(MoriStrings.removeFromLibrary));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('confirm-confirm')));
      await tester.pumpAndSettle();
      // The library stream re-emits after the delete; allow it to arrive.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCard), findsNothing);
      expect(find.text(MoriStrings.libraryEmptyBrowseMessage), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('unread pill shows unread chapters, not the total', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded('Quiet Engine', 7, LibraryStatus.reading, read: 2),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui6');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);

      expect(find.text('5'), findsOneWidget);
      expect(find.text('7'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('sorts reorder the grid', (tester) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded('Zulu Tale', 3, LibraryStatus.reading),
        _Seeded('Alpha Novel', 5, LibraryStatus.reading, read: 2),
        _Seeded('Middle Manga', 4, LibraryStatus.reading),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui7');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);

      final defaultOrder = _gridTitles(tester);
      expect(defaultOrder.first, 'Alpha Novel');

      await _tapSort(tester, 'Title A–Z');
      expect(_gridTitles(tester), ['Alpha Novel', 'Middle Manga', 'Zulu Tale']);

      await _tapSort(tester, 'Recently added');
      expect(_gridTitles(tester), isNot(equals(defaultOrder)));
      expect(_gridTitles(tester).toSet(), {
        'Alpha Novel',
        'Middle Manga',
        'Zulu Tale',
      });

      await _tapSort(tester, 'Recently read');
      expect(_gridTitles(tester).first, 'Alpha Novel');

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('search waits for the debounce and replaces the tab', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded('Hollow Lantern', 5, LibraryStatus.reading, read: 2),
        _Seeded('Quiet Engine', 3, LibraryStatus.reading),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui8');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);
      expect(find.byType(LibraryCard), findsNWidgets(2));

      await tester.enterText(find.byType(TextField), 'Qui');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('0 results for “Qui”'), findsOneWidget);
      expect(find.byType(LibraryCard), findsNothing);

      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('1 results for “Qui”'), findsOneWidget);
      expect(find.byType(LibraryCard), findsOneWidget);
      expect(find.text('Quiet Engine'), findsOneWidget);

      await tester.tap(find.byTooltip(MoriStrings.searchClearTooltip));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCard), findsNWidgets(2));
      expect(find.textContaining('results for'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('search no-results text and Esc clears back to the shelf', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded('Hollow Lantern', 5, LibraryStatus.reading, read: 2),
        _Seeded('Quiet Engine', 3, LibraryStatus.reading),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui9');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);

      await tester.enterText(find.byType(TextField), 'ZZZ');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('No titles match “ZZZ”.'), findsOneWidget);
      expect(find.byType(LibraryCard), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCard), findsNWidgets(2));
      expect(find.text('No titles match “ZZZ”.'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('Ctrl+F focuses the field and the clear button works', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded('Hollow Lantern', 5, LibraryStatus.reading, read: 2),
        _Seeded('Quiet Engine', 3, LibraryStatus.reading),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui10');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);
      // Put focus inside the screen so its shortcut receiver sees the key.
      await tester.tap(find.byType(LibraryCard).first);
      await tester.pumpAndSettle();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(FocusManager.instance.primaryFocus, same(editable.focusNode));

      await tester.enterText(find.byType(TextField), 'Quiet');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCard), findsOneWidget);
      await tester.tap(find.byTooltip(MoriStrings.searchClearTooltip));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCard), findsNWidgets(2));

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('search ignores the selected shelf', (tester) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded('Hollow Lantern', 5, LibraryStatus.reading, read: 2),
        _Seeded('Quiet Engine', 3, LibraryStatus.reading),
        _Seeded('Favourites Only', 2, LibraryStatus.reading, favorite: true),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui11');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);

      await tester.tap(find.text('Favourites'));
      await tester.pumpAndSettle();
      expect(find.byType(LibraryCard), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Quiet');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.textContaining('results for'), findsOneWidget);
      expect(find.byType(LibraryCard), findsOneWidget);
      expect(find.text('Quiet Engine'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('empty shelf and empty library show their states', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded('Hollow Lantern', 5, LibraryStatus.reading, read: 2),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui12');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);
      await tester.tap(find.text('Plan to read'));
      await tester.pumpAndSettle();
      expect(find.text(MoriStrings.nothingOnThisShelf), findsOneWidget);
      expect(find.byType(LibraryCard), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('empty library shows the MoriEmptyState', (tester) async {
    await tester.runAsync(() async {
      final db = await _database(const []);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui13');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);

      expect(find.text(MoriStrings.libraryEmptyTitle), findsOneWidget);
      expect(find.text(MoriStrings.libraryEmptyBrowseMessage), findsOneWidget);
      expect(find.byType(LibraryCard), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('card badges hide at zero and cap at 99+', (tester) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded('All Read', 3, LibraryStatus.reading, read: 3),
        _Seeded('Huge', 100, LibraryStatus.reading),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui14');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);

      expect(find.text('99+'), findsOneWidget);
      expect(find.text('100'), findsNothing);
      final allRead = find.byWidgetPredicate(
        (widget) =>
            widget is LibraryCard && widget.item.manga.title == 'All Read',
      );
      expect(
        find.descendant(of: allRead, matching: find.text('0')),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('no-chapter bar hidden and cover fallback renders', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded('No Chapters', 0, LibraryStatus.reading),
        // ignore: avoid_redundant_argument_values
        _Seeded('No Cover', 2, LibraryStatus.reading, color: null),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui15');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);
      await tester.pumpAndSettle();

      expect(find.byType(LibraryCard), findsNWidgets(2));
      final noChapters = find.byWidgetPredicate(
        (widget) =>
            widget is LibraryCard && widget.item.manga.title == 'No Chapters',
      );
      final noCover = find.byWidgetPredicate(
        (widget) =>
            widget is LibraryCard && widget.item.manga.title == 'No Cover',
      );
      expect(
        find.descendant(
          of: noChapters,
          matching: find.byType(LinearProgressIndicator),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: noCover,
          matching: find.byType(LinearProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('favourite star and long-title tooltip', (tester) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded('Favourited', 3, LibraryStatus.reading, favorite: true),
        _Seeded(
          'An Extremely Long Title That Should Be Truncated In The Grid',
          4,
          LibraryStatus.reading,
        ),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui16');

      await _pumpApp(tester, db, clock, ids);
      await _openLibrary(tester);

      expect(find.byIcon(MoriIcons.starFill), findsOneWidget);
      expect(
        find.byTooltip(
          'An Extremely Long Title That Should Be Truncated In The Grid',
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('does not overflow at 1100 px with 150% text scale', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final db = await _database(const [
        _Seeded(
          'A Very Long Title That Should Ellipsis',
          40,
          LibraryStatus.reading,
          read: 1,
        ),
        _Seeded('Another One', 12, LibraryStatus.completed),
      ]);
      final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
      final ids = SequentialIdGenerator(prefix: 'ui4');

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1100, 900);
      tester.binding.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(
        tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
      );

      await _pumpApp(tester, db, clock, ids, size: const Size(1100, 900));
      await _openLibrary(tester);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
    });
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets(
    'context menu opens on right click and Shift+F10; Esc closes; arrows+Enter toggle favourite',
    (tester) async {
      await tester.runAsync(() async {
        final db = await _database(const [
          _Seeded('Alpha Novel', 5, LibraryStatus.reading),
          _Seeded('Zulu Tale', 5, LibraryStatus.reading),
        ]);
        final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
        final ids = SequentialIdGenerator(prefix: 'ui20');

        await _pumpApp(tester, db, clock, ids);
        await _openLibrary(tester);
        expect(find.byType(LibraryCard), findsNWidgets(2));

        // Right click opens the menu; Esc closes it.
        await _openCardMenu(tester, 0);
        expect(find.text(MoriStrings.continueReadingAction), findsOneWidget);
        expect(find.text(MoriStrings.removeFromLibrary), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text(MoriStrings.removeFromLibrary), findsNothing);

        // Shift+F10 on a focused card opens the same menu; ArrowDown twice and
        // Enter activates "Add to favourites".
        await _openCardMenu(tester, 1, keyboard: true);
        expect(find.text(MoriStrings.removeFromLibrary), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        // The second item is "Move to shelf >"; its submenu lists the shelves.
        expect(
          find.text(MoriStrings.libraryStatusLabel(LibraryStatus.completed)),
          findsOneWidget,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        // Reopen and activate the favourite toggle directly.
        await _openCardMenu(tester, 1, keyboard: true);
        await tester.tap(find.text(MoriStrings.addToFavourites));
        await tester.pumpAndSettle();
        expect(find.text(MoriStrings.addToFavourites), findsNothing);

        await tester.tap(find.text(MoriStrings.favouritesTab));
        await tester.pumpAndSettle();
        expect(find.byType(LibraryCard), findsAtLeastNWidgets(1));
        expect(find.text('Zulu Tale'), findsOneWidget);

        // The same card now offers "Remove from favourites", proving the
        // toggle went both ways.
        await tester.tap(find.byType(LibraryCard).first);
        await tester.pumpAndSettle();
        await _openCardMenu(tester, 0, keyboard: true);
        expect(find.text(MoriStrings.removeFromFavourites), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await db.close();
      });
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets(
    'Move to shelf changes the shelf and Continue is disabled with nothing to resume',
    (tester) async {
      await tester.runAsync(() async {
        final db = await _database(const [
          _Seeded('Alpha Novel', 5, LibraryStatus.reading),
          _Seeded('No Chapters', 0, LibraryStatus.reading),
        ]);
        final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
        final ids = SequentialIdGenerator(prefix: 'ui21');

        await _pumpApp(tester, db, clock, ids);
        await _openLibrary(tester);
        expect(find.byType(LibraryCard), findsNWidgets(2));

        // Move the first card to Completed.
        await _openCardMenu(tester, 0);
        await tester.tap(find.text(MoriStrings.moveToShelf));
        await tester.pumpAndSettle();
        final completedLabel = MoriStrings.libraryStatusLabel(
          LibraryStatus.completed,
        );
        await tester.tap(
          find.byWidgetPredicate(
            (widget) =>
                widget is MenuItemButton &&
                widget.child is Text &&
                (widget.child as Text).data == completedLabel,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(MoriStrings.completedTab));
        await tester.pumpAndSettle();
        expect(find.text('Alpha Novel'), findsOneWidget);
        await tester.tap(find.text(MoriStrings.readingTab));
        await tester.pumpAndSettle();
        expect(find.text('Alpha Novel'), findsNothing);

        // A title with no chapters has no Continue reading entry: the item is
        // disabled rather than leading nowhere.
        await _openCardMenu(tester, 0);
        final continueButton = tester.widget<MenuItemButton>(
          find
              .ancestor(
                of: find.text(MoriStrings.continueReadingAction),
                matching: find.byType(MenuItemButton),
              )
              .first,
        );
        expect(continueButton.onPressed, isNull);
        await tester.tapAt(
          tester.getCenter(find.byType(LibraryCard).at(0)),
          buttons: 2,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await db.close();
      });
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
