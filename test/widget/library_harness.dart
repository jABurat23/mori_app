import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/providers/data_providers.dart';
import 'package:mori/app/theme/app_theme.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/commands/source_link_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/entities/chapter_progress.dart';
import 'package:mori/domain/entities/library_entry.dart';
import 'package:mori/domain/entities/manga.dart';
import 'package:mori/domain/entities/manga_source.dart';
import 'package:mori/domain/entities/reader_page.dart';
import 'package:mori/domain/entities/source.dart';
import 'package:mori/domain/enums/library_sort.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/enums/manga_source_status.dart';
import 'package:mori/domain/enums/source_kind.dart';
import 'package:mori/domain/read_models/continue_entry.dart';
import 'package:mori/domain/read_models/library_card_stats.dart';
import 'package:mori/domain/read_models/library_item.dart';
import 'package:mori/domain/read_models/sync_result.dart';
import 'package:mori/domain/repositories/chapter_repository.dart';
import 'package:mori/domain/repositories/library_repository.dart';
import 'package:mori/domain/repositories/source_repository.dart';
import 'package:mori/domain/value_objects/page_cache_status.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';
import 'package:mori/features/library/application/library_providers.dart';
import 'package:mori/features/library/presentation/library_screen.dart';

/// One repository call, with the arguments the screen passed.
class RecordedCall {
  const RecordedCall(this.method, [this.arguments = const <String, Object?>{}]);

  final String method;
  final Map<String, Object?> arguments;

  @override
  String toString() => '$method($arguments)';
}

/// A [LibraryRepository] that returns fixed data and records every write.
///
/// Widget tests use it to prove *which* call the screen makes and with what
/// arguments. Data behaviour — cascades, ordering, search ranking — stays with
/// the repository tests that run against a real in-memory database
/// (`AGENTS.md` §8: do not mock Drift). The fake is only for UI wiring.
class FakeLibraryRepository implements LibraryRepository {
  FakeLibraryRepository({
    List<LibraryItem> items = const <LibraryItem>[],
    Map<String, LibraryCardStats> stats = const <String, LibraryCardStats>{},
    Map<String, List<MangaSource>> links = const <String, List<MangaSource>>{},
    Map<String, Chapter> firstUnread = const <String, Chapter>{},
    List<LibraryItem> searchResults = const <LibraryItem>[],
    this.failRemove = false,
    this.failUnlink = false,
  }) : items = List<LibraryItem>.of(items),
       stats = Map<String, LibraryCardStats>.of(stats),
       links = <String, List<MangaSource>>{
         for (final entry in links.entries)
           entry.key: List<MangaSource>.of(entry.value),
       },
       firstUnread = Map<String, Chapter>.of(firstUnread),
       searchResults = List<LibraryItem>.of(searchResults);

  final List<LibraryItem> items;
  final Map<String, LibraryCardStats> stats;
  final Map<String, List<MangaSource>> links;
  final Map<String, Chapter> firstUnread;
  final List<LibraryItem> searchResults;

  /// When true, [remove] throws after recording the call.
  bool failRemove;

  /// When true, [unlinkSource] throws after recording the call.
  bool failUnlink;

  final List<RecordedCall> calls = <RecordedCall>[];

  Iterable<RecordedCall> callsTo(String method) =>
      calls.where((call) => call.method == method);

  @override
  Stream<List<LibraryItem>> watchLibrary({
    LibraryStatus? status,
    bool favoritesOnly = false,
    LibrarySort sort = LibrarySort.recentlyRead,
  }) {
    return Stream<List<LibraryItem>>.value(items);
  }

  @override
  Stream<Map<String, LibraryCardStats>> watchCardStats() =>
      Stream<Map<String, LibraryCardStats>>.value(stats);

  @override
  Stream<List<MangaSource>> watchLinks(String mangaId) =>
      Stream<List<MangaSource>>.value(links[mangaId] ?? const <MangaSource>[]);

  @override
  Stream<Set<String>> watchLinkedKeys(String sourceId) {
    return Stream<Set<String>>.value(<String>{
      for (final link in links.values.expand((list) => list))
        if (link.sourceId == sourceId) link.sourceMangaKey,
    });
  }

  @override
  Future<Chapter?> firstUnreadChapter(String mangaId) async =>
      firstUnread[mangaId];

  @override
  Future<List<LibraryItem>> search(String query, {int limit = 50}) async {
    calls.add(RecordedCall('search', <String, Object?>{'query': query}));
    return searchResults.isEmpty
        ? items
              .where(
                (item) => item.manga.title.toLowerCase().contains(
                  query.toLowerCase(),
                ),
              )
              .take(limit)
              .toList()
        : searchResults;
  }

  @override
  Future<void> remove(String mangaId) async {
    calls.add(RecordedCall('remove', <String, Object?>{'mangaId': mangaId}));
    if (failRemove) {
      throw StateError('remove failed');
    }
    items.removeWhere((item) => item.manga.id == mangaId);
  }

  @override
  Future<void> unlinkSource(String mangaSourceId) async {
    calls.add(
      RecordedCall('unlinkSource', <String, Object?>{
        'mangaSourceId': mangaSourceId,
      }),
    );
    if (failUnlink) {
      throw StateError('unlink failed');
    }
    for (final list in links.values) {
      list.removeWhere((link) => link.id == mangaSourceId);
    }
  }

  @override
  Future<void> setLinkStatus(
    String mangaSourceId,
    MangaSourceStatus status,
  ) async {
    calls.add(
      RecordedCall('setLinkStatus', <String, Object?>{
        'mangaSourceId': mangaSourceId,
        'status': status,
      }),
    );
  }

  @override
  Future<void> setCoverPath(String mangaId, String? coverPath) async {
    calls.add(
      RecordedCall('setCoverPath', <String, Object?>{
        'mangaId': mangaId,
        'coverPath': coverPath,
      }),
    );
  }

  @override
  Future<void> updateStatus(String mangaId, LibraryStatus status) async {
    calls.add(
      RecordedCall('updateStatus', <String, Object?>{
        'mangaId': mangaId,
        'status': status,
      }),
    );
  }

  @override
  Future<void> setFavorite(String mangaId, {required bool isFavorite}) async {
    calls.add(
      RecordedCall('setFavorite', <String, Object?>{
        'mangaId': mangaId,
        'isFavorite': isFavorite,
      }),
    );
  }

  @override
  Future<void> setSortOrder(String mangaId, int? sortOrder) async {
    calls.add(
      RecordedCall('setSortOrder', <String, Object?>{
        'mangaId': mangaId,
        'sortOrder': sortOrder,
      }),
    );
  }

  @override
  Future<void> setNotes(String mangaId, String? notes) async {
    calls.add(
      RecordedCall('setNotes', <String, Object?>{
        'mangaId': mangaId,
        'notes': notes,
      }),
    );
  }

  @override
  Future<void> reorder(List<String> mangaIdsInOrder) async {
    calls.add(
      RecordedCall('reorder', <String, Object?>{
        'mangaIdsInOrder': mangaIdsInOrder,
      }),
    );
  }

  @override
  Future<LibraryItem?> find(String mangaId) async {
    for (final item in items) {
      if (item.manga.id == mangaId) return item;
    }
    return null;
  }

  @override
  Future<LibraryItem> add(LibraryAddition addition) =>
      throw UnimplementedError('add is not used by the library screen');

  @override
  Future<MangaSource> linkSource(SourceLinkAddition addition) =>
      throw UnimplementedError('linkSource is not used by the library screen');
}

/// A [ChapterRepository] with no data, present so the provider graph is
/// complete. The library screen does not read chapters directly.
class FakeChapterRepository implements ChapterRepository {
  @override
  Stream<List<Chapter>> watchChapters(String mangaSourceId) =>
      Stream<List<Chapter>>.value(const <Chapter>[]);

  @override
  Future<List<Chapter>> chaptersFor(String mangaSourceId) async =>
      const <Chapter>[];

  @override
  Future<SyncResult> upsertChapters(
    String mangaSourceId,
    List<ChapterDraft> chapters,
  ) async => const SyncResult();

  @override
  Future<ChapterProgress?> progressFor(String chapterId) async => null;

  @override
  Stream<ChapterProgress?> watchProgress(String chapterId) =>
      Stream<ChapterProgress?>.value(null);

  @override
  Future<void> saveProgress(
    String chapterId, {
    required bool isRead,
    required ReadingProgress progress,
  }) async {}

  @override
  Future<void> setRead(String chapterId, {required bool isRead}) async {}

  @override
  Future<List<ReaderPage>> pagesFor(String chapterId) async =>
      const <ReaderPage>[];

  @override
  Future<PageCacheStatus> pageCacheStatus(String chapterId) async =>
      PageCacheStatus.fresh;

  @override
  Future<void> replacePages(String chapterId, List<ReaderPage> pages) async {}

  @override
  Future<void> setPageDimensions(
    String chapterId,
    int pageIndex, {
    required int width,
    required int height,
    int? byteSize,
  }) async {}
}

/// A [SourceRepository] over a fixed installed-source list.
class FakeSourceRepository implements SourceRepository {
  FakeSourceRepository({List<Source> sources = const <Source>[]})
    : sources = List<Source>.of(sources);

  final List<Source> sources;

  @override
  Stream<List<Source>> watchInstalled() => Stream<List<Source>>.value(sources);

  @override
  Future<Source?> find(String sourceId) async {
    for (final source in sources) {
      if (source.id == sourceId) return source;
    }
    return null;
  }

  @override
  Future<void> upsert(Source source) async => throw UnimplementedError();

  @override
  Future<void> ensureBuiltinSources() async {}

  @override
  Future<void> setEnabled(String sourceId, {required bool enabled}) async =>
      throw UnimplementedError();

  @override
  Future<void> remove(String sourceId) async => throw UnimplementedError();
}

/// Records every chapter the screen asks to open.
class RecordingReaderNavigator implements ReaderNavigator {
  final List<({String mangaId, String chapterId, int? pageIndex})> calls =
      <({String mangaId, String chapterId, int? pageIndex})>[];

  @override
  void openChapter({
    required String mangaId,
    required String chapterId,
    int? pageIndex,
  }) {
    calls.add((mangaId: mangaId, chapterId: chapterId, pageIndex: pageIndex));
  }
}

/// Builds a library card for the grid.
LibraryItem libraryItem({
  required String id,
  required String title,
  LibraryStatus status = LibraryStatus.reading,
  bool isFavorite = false,
  String? coverPath,
  int? coverColor,
  DateTime? addedAt,
  DateTime? lastReadAt,
}) {
  return LibraryItem(
    manga: Manga(
      id: id,
      title: title,
      coverPath: coverPath,
      coverColor: coverColor,
      createdAt: addedAt ?? DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ),
    entry: LibraryEntry(
      mangaId: id,
      status: status,
      isFavorite: isFavorite,
      addedAt: addedAt ?? DateTime.utc(2026),
      lastReadAt: lastReadAt,
    ),
  );
}

/// Counts for one card. Defaults describe a title nobody has opened.
LibraryCardStats cardStats(String mangaId, {int total = 0, int read = 0}) =>
    LibraryCardStats(
      mangaId: mangaId,
      totalChapters: total,
      readChapters: read,
    );

/// One chapter, as `firstUnreadChapter` would return it.
Chapter chapter({
  required String id,
  String mangaSourceId = 'link-1',
  String numberDisplay = '1',
}) => Chapter(
  id: id,
  mangaSourceId: mangaSourceId,
  sourceChapterKey: id,
  number: 1,
  numberDisplay: numberDisplay,
  fetchedAt: DateTime.utc(2026),
);

/// One Continue Reading entry.
ContinueEntry continueEntry({
  required String mangaId,
  required String title,
  required String chapterId,
  required String chapterDisplay,
  String mangaSourceId = 'link-1',
  bool isNext = false,
  int? pageIndex,
  double? progressFraction,
  String? coverPath,
  DateTime? readAt,
}) => ContinueEntry(
  mangaId: mangaId,
  mangaTitle: title,
  coverPath: coverPath,
  chapterId: chapterId,
  mangaSourceId: mangaSourceId,
  chapterNumberDisplay: chapterDisplay,
  resumePageIndex: pageIndex,
  progressFraction: progressFraction,
  isNext: isNext,
  readAt: readAt ?? DateTime.utc(2026),
);

/// One source link, as the Sources dialog sees it.
MangaSource sourceLink({
  required String id,
  required String mangaId,
  String sourceId = 'local',
  String sourceMangaKey = 'key',
  int chapterCount = 0,
  MangaSourceStatus status = MangaSourceStatus.ok,
  String? sourceTitle,
  DateTime? lastSyncedAt,
}) => MangaSource(
  id: id,
  mangaId: mangaId,
  sourceId: sourceId,
  sourceMangaKey: sourceMangaKey,
  sourceTitle: sourceTitle,
  chapterCount: chapterCount,
  status: status,
  lastSyncedAt: lastSyncedAt ?? DateTime.utc(2026),
);

/// An installed source.
Source installedSource({
  String id = 'local',
  String displayName = 'Local Files',
  SourceKind kind = SourceKind.local,
}) => Source(
  id: id,
  displayName: displayName,
  version: '1.0.0',
  kind: kind,
  installedAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

/// Pumps the Library screen with fixed data and recording fakes.
///
/// No Drift database is opened, so the test must not call `runAsync`, and
/// `pumpAndSettle` is safe once the stream values have arrived.
class LibraryHarness {
  LibraryHarness({
    List<LibraryItem> items = const <LibraryItem>[],
    Map<String, LibraryCardStats> stats = const <String, LibraryCardStats>{},
    List<ContinueEntry> continueEntries = const <ContinueEntry>[],
    Map<String, List<MangaSource>> links = const <String, List<MangaSource>>{},
    Map<String, Chapter> firstUnread = const <String, Chapter>{},
    List<Source> sources = const <Source>[],
  }) : repository = FakeLibraryRepository(
         items: items,
         stats: stats,
         links: links,
         firstUnread: firstUnread,
       ),
       sourceRepository = FakeSourceRepository(sources: sources) {
    this.continueEntries = List<ContinueEntry>.of(continueEntries);
  }

  final FakeLibraryRepository repository;
  final FakeChapterRepository chapterRepository = FakeChapterRepository();
  final FakeSourceRepository sourceRepository;
  final RecordingReaderNavigator reader = RecordingReaderNavigator();
  late final List<ContinueEntry> continueEntries;

  /// Pumps the screen at 1440x900 (or [size]) and delivers the first stream
  /// values. Does not settle by default: a focused text field's cursor blink
  /// keeps `pumpAndSettle` spinning, so tests pump explicitly.
  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    tester.binding.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(
      tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
    );

    await tester.pumpWidget(
      ProviderScope(
        // The literal's type is inferred as List<Override>, which
        // flutter_riverpod does not export by name.
        overrides: [
          libraryRepositoryProvider.overrideWithValue(repository),
          chapterRepositoryProvider.overrideWithValue(chapterRepository),
          sourceRepositoryProvider.overrideWithValue(sourceRepository),
          libraryItemsProvider.overrideWith(
            (ref) => Stream<List<LibraryItem>>.value(repository.items),
          ),
          cardStatsProvider.overrideWith(
            (ref) =>
                Stream<Map<String, LibraryCardStats>>.value(repository.stats),
          ),
          continueReadingProvider.overrideWith(
            (ref) => Stream<List<ContinueEntry>>.value(continueEntries),
          ),
          readerNavigatorProvider.overrideWithValue(reader),
        ],
        child: MaterialApp(
          theme: MoriTheme.light(),
          darkTheme: MoriTheme.dark(),
          home: const Scaffold(body: LibraryScreen()),
        ),
      ),
    );
    // Two frames: one for the widget tree, one for the stream values.
    await tester.pump();
    await tester.pump();
  }
}

/// Gives [finder]'s widget keyboard focus, as Tab traversal would.
Future<void> focusOn(WidgetTester tester, Finder finder) async {
  final element = tester.element(finder);
  Focus.of(element).requestFocus();
  await tester.pump();
}

/// Sends Shift+F10 the way a keyboard user opens the context menu.
Future<void> sendShiftF10(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.f10);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}
