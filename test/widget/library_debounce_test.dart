import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/mori_app.dart';
import 'package:mori/app/providers/data_providers.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_chapter_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/enums/manga_status.dart';
import 'package:mori/domain/read_models/library_item.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';

import '../support/repository_support.dart';

class _Seeded {
  const _Seeded(this.title, this.chapters, this.status, {this.read = 0});

  final String title;
  final int chapters;
  final LibraryStatus status;
  final int read;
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

class _CountingLibraryRepository extends DriftLibraryRepository {
  _CountingLibraryRepository(
    super.db, {
    required super.ids,
    required super.clock,
  });

  int searchCalls = 0;

  @override
  Future<List<LibraryItem>> search(String query, {int limit = 50}) async {
    searchCalls++;
    return super.search(query, limit: limit);
  }
}

void main() {
  testWidgets(
    'search debounce: no search before 250 ms, one after, retype resets',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        final db = await _database(const [
          _Seeded('Hollow Lantern', 5, LibraryStatus.reading, read: 2),
          _Seeded('Quiet Engine', 3, LibraryStatus.reading),
        ]);
        final clock = FixedClock(DateTime.utc(2026, 1, 1, 12));
        final ids = SequentialIdGenerator(prefix: 'ui30');
        final counting = _CountingLibraryRepository(db, ids: ids, clock: clock);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              clockProvider.overrideWithValue(clock),
              idGeneratorProvider.overrideWithValue(ids),
              libraryRepositoryProvider.overrideWithValue(counting),
            ],
            child: const MoriApp(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(counting.searchCalls, 0);

        await tester.enterText(find.byType(TextField), 'Qui');
        // Bracket the 250 ms window instead of hitting it exactly. Windows timer
        // granularity is ~15.6 ms, so waiting 249 ms + 1 ms raced the scheduler:
        // the "after" delay could finish before the debounce callback ran (and the
        // 249 ms delay could overshoot 250 ms). 200 ms and 300 ms pin the window
        // without a knife edge.
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(
          counting.searchCalls,
          0,
          reason: 'must not search before the window elapses',
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(counting.searchCalls, 1, reason: 'one search after the window');

        // Typing again starts a new window: no second search until a full
        // debounce after the new query.
        await tester.enterText(find.byType(TextField), 'Quiet');
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(counting.searchCalls, 1, reason: 'retype resets the timer');
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(counting.searchCalls, 2, reason: 'one search after the reset');

        await tester.pumpWidget(const SizedBox.shrink());
        await db.close();
      });
    },
  );
}
