import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_chapter_repository.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/commands/source_link_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/enums/manga_status.dart';
import 'package:mori/domain/read_models/library_card_stats.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';

import '../../support/repository_support.dart';

LibraryAddition _addition({
  required String title,
  required List<ChapterDraft> chapters,
}) => LibraryAddition(
  title: title,
  sourceId: 'local',
  sourceMangaKey: title.toLowerCase(),
  author: 'Test Author',
  genres: const <String>['Test'],
  mangaStatus: MangaStatus.completed,
  year: 2020,
  coverPath: '/covers/$title.webp',
  sourceUrl: 'https://example.test/$title',
  sourceTitle: title,
  chapters: chapters,
);

List<ChapterDraft> _chapters(int count, String prefix) => <ChapterDraft>[
  for (var i = 1; i <= count; i++)
    ChapterDraft(
      sourceChapterKey: '$prefix-$i',
      numberDisplay: '$i',
      number: i.toDouble(),
    ),
];

/// Waits for the stats stream to report [total] chapters (and optionally
/// [read]) for [mangaId], so a test does not depend on emission order.
Future<Map<String, LibraryCardStats>> _statsWhen(
  DriftLibraryRepository repo,
  String mangaId, {
  required int total,
  int? read,
}) {
  final completer = Completer<Map<String, LibraryCardStats>>();
  late final StreamSubscription<Map<String, LibraryCardStats>> sub;
  sub = repo.watchCardStats().listen((map) {
    if (completer.isCompleted) return;
    final stats = map[mangaId];
    if (stats == null) return;
    if (stats.totalChapters != total) return;
    if (read != null && stats.readChapters != read) return;
    completer.complete(map);
  });
  return completer.future.whenComplete(() => sub.cancel());
}

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late DriftLibraryRepository library;
  late DriftChapterRepository chapterRepo;
  late DriftSourceRepository sources;

  setUp(() async {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));
    library = DriftLibraryRepository(
      db,
      ids: SequentialIdGenerator(),
      clock: clock,
    );
    chapterRepo = DriftChapterRepository(
      db,
      ids: SequentialIdGenerator(prefix: 'chapter'),
      clock: clock,
    );
    sources = DriftSourceRepository(db, clock: clock);
    await sources.upsert(testSource());
    await sources.upsert(testSource(id: 'other', displayName: 'Other Source'));
  });

  tearDown(() async {
    await db.close();
  });

  group('watchCardStats', () {
    test('reports zero for a title with no chapters', () async {
      final title = await library.add(
        _addition(title: 'No Chapters Yet', chapters: const <ChapterDraft>[]),
      );

      final stats = await _statsWhen(
        library,
        title.manga.id,
        total: 0,
      ).timeout(const Duration(seconds: 5));

      expect(stats[title.manga.id]!.totalChapters, 0);
      expect(stats[title.manga.id]!.readChapters, 0);
      expect(stats[title.manga.id]!.unreadChapters, 0);
    });

    test('reports zero for a title whose only source was unlinked', () async {
      final title = await library.add(
        _addition(title: 'Orphan Title', chapters: _chapters(3, 'local')),
      );
      final link = await (db.select(
        db.mangaSources,
      )..where((t) => t.mangaId.equals(title.manga.id))).getSingle();
      await library.unlinkSource(link.id);

      final stats = await _statsWhen(
        library,
        title.manga.id,
        total: 0,
      ).timeout(const Duration(seconds: 5));

      expect(stats[title.manga.id]!.totalChapters, 0);
      expect(stats[title.manga.id]!.readChapters, 0);
    });

    test(
      'counts a chapter once when setRead and saveProgress both mark it read',
      () async {
        final title = await library.add(
          _addition(title: 'Sticky Read', chapters: _chapters(3, 'local')),
        );

        final link = await (db.select(
          db.mangaSources,
        )..where((t) => t.mangaId.equals(title.manga.id))).getSingle();
        final rows = await (db.select(
          db.chapters,
        )..where((t) => t.mangaSourceId.equals(link.id))).get();
        expect(rows, hasLength(3));

        await chapterRepo.setRead(rows.first.id, isRead: true);
        await chapterRepo.saveProgress(
          rows.first.id,
          isRead: true,
          progress: const ReadingProgress.none(),
        );

        final stats = await _statsWhen(
          library,
          title.manga.id,
          total: 3,
          read: 1,
        ).timeout(const Duration(seconds: 5));

        expect(stats[title.manga.id]!.readChapters, 1);
        expect(stats[title.manga.id]!.unreadChapters, 2);
      },
    );

    test('counts the primary link only and never sums every link', () async {
      final title = await library.add(
        _addition(title: 'Dual Source', chapters: _chapters(10, 'local')),
      );
      await library.linkSource(
        SourceLinkAddition(
          mangaId: title.manga.id,
          sourceId: 'other',
          sourceMangaKey: 'dual-other',
          chapters: _chapters(12, 'other'),
        ),
      );

      final stats = await _statsWhen(
        library,
        title.manga.id,
        total: 12,
      ).timeout(const Duration(seconds: 5));

      final card = stats[title.manga.id]!;
      expect(card.totalChapters, 12, reason: '10 + 12 must not be 22');
      expect(card.readChapters, 0);
      expect(card.unreadChapters, 12);
      expect(card.fractionRead, 0);
    });

    test('breaks a chapter-count tie by the smallest link id', () async {
      final title = await library.add(
        _addition(title: 'Tied Sources', chapters: _chapters(5, 'first')),
      );
      await library.linkSource(
        SourceLinkAddition(
          mangaId: title.manga.id,
          sourceId: 'other',
          sourceMangaKey: 'tied-other',
          chapters: _chapters(5, 'second'),
        ),
      );

      final links = await (db.select(
        db.mangaSources,
      )..where((t) => t.mangaId.equals(title.manga.id))).get();
      links.sort((a, b) => a.id.compareTo(b.id));
      final primary = links.first;
      expect(
        primary.sourceId,
        'local',
        reason: 'first link has the smaller id',
      );

      final primaryChapters = await (db.select(
        db.chapters,
      )..where((t) => t.mangaSourceId.equals(primary.id))).get();
      expect(primaryChapters, hasLength(5));

      for (final chapter in primaryChapters) {
        await chapterRepo.saveProgress(
          chapter.id,
          isRead: true,
          progress: const ReadingProgress.none(),
        );
      }

      final stats = await _statsWhen(
        library,
        title.manga.id,
        total: 5,
        read: 5,
      ).timeout(const Duration(seconds: 5));

      final card = stats[title.manga.id]!;
      expect(card.totalChapters, 5);
      expect(card.readChapters, 5, reason: 'tie must pick the first link');
      expect(card.unreadChapters, 0);
    });

    test('re-emits when a chapter on the primary link is read', () async {
      final title = await library.add(
        _addition(title: 'Reactive', chapters: _chapters(4, 'local')),
      );

      final initial = await _statsWhen(
        library,
        title.manga.id,
        total: 4,
      ).timeout(const Duration(seconds: 5));
      expect(initial[title.manga.id]!.readChapters, 0);

      final link = await (db.select(
        db.mangaSources,
      )..where((t) => t.mangaId.equals(title.manga.id))).getSingle();
      final chapterRows = await (db.select(
        db.chapters,
      )..where((t) => t.mangaSourceId.equals(link.id))).get();
      final firstChapter = chapterRows.first;

      await chapterRepo.saveProgress(
        firstChapter.id,
        isRead: true,
        progress: const ReadingProgress.none(),
      );

      final updated = await _statsWhen(
        library,
        title.manga.id,
        total: 4,
        read: 1,
      ).timeout(const Duration(seconds: 5));

      expect(updated[title.manga.id]!.readChapters, 1);
      expect(updated[title.manga.id]!.unreadChapters, 3);
    });
  });
}
