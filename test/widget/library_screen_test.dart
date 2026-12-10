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
import 'package:mori/features/library/presentation/widgets/library_card.dart';

import '../support/repository_support.dart';

class _Seeded {
  const _Seeded(
    this.title,
    this.chapters,
    this.status, {
    this.read = 0,
    this.favorite = false,
  });

  final String title;
  final int chapters;
  final LibraryStatus status;
  final int read;
  final bool favorite;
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
        coverColor: 0xFF3E4650,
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
      ],
      child: const MoriApp(),
    ),
  );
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
}
