import 'package:flutter/foundation.dart';

import '../../core/database/app_database.dart';
import '../../core/utilities/clock.dart';
import '../../core/utilities/id_generator.dart';
import '../../data/repositories/drift_chapter_repository.dart';
import '../../data/repositories/drift_library_repository.dart';
import '../../data/repositories/drift_source_repository.dart';
import '../../domain/commands/library_addition.dart';
import '../../domain/commands/source_link_addition.dart';
import '../../domain/entities/chapter.dart';
import '../../domain/entities/source.dart';
import '../../domain/enums/library_status.dart';
import '../../domain/enums/source_kind.dart';
import '../../domain/value_objects/reading_progress.dart';

/// Demo data for the 0.6.0 library screen.
///
/// Active only in debug builds with `--dart-define=MORI_DEMO=true`. It points
/// the whole app at `%LOCALAPPDATA%\MORI-demo`, never the real library, and
/// seeds through the repositories so the demo exercises the same writes a real
/// user produces. Seeding is idempotent: a database that already has titles is
/// left alone.
///
/// Release builds cannot reference this file: `moriDemoEnabled` is a compile-time
/// constant, and the bootstrap call sits behind `kDebugMode && MORI_DEMO`.
bool get moriDemoEnabled =>
    kDebugMode && const bool.fromEnvironment('MORI_DEMO');

/// Seeds the ten mockup titles into [database].
///
/// Returns `true` when it wrote rows, `false` when the library already had
/// titles (the idempotent path). Throws if a write fails; the caller logs and
/// continues with whatever the database holds.
Future<bool> seedDemoDatabase(
  AppDatabase database, {
  Clock? clock,
  IdGenerator? ids,
}) async {
  final effectiveClock = clock ?? _DemoClock();
  final idGenerator = ids ?? UuidV7Generator(clock: effectiveClock);
  final library = DriftLibraryRepository(
    database,
    ids: idGenerator,
    clock: effectiveClock,
  );
  final chapters = DriftChapterRepository(
    database,
    ids: idGenerator,
    clock: effectiveClock,
  );
  final sources = DriftSourceRepository(database, clock: effectiveClock);

  if ((await library.watchLibrary().first).isNotEmpty) {
    return false;
  }

  await sources.upsert(_demoSource('demo-a', 'Demo Source A'));
  await sources.upsert(_demoSource('demo-b', 'Demo Source B'));

  for (var index = 0; index < _demoTitles.length; index++) {
    final demo = _demoTitles[index];
    final added = await library.add(
      LibraryAddition(
        title: demo.title,
        sourceId: 'demo-a',
        sourceMangaKey: 'demo-key-$index',
        coverColor: demo.coverColor,
        chapters: _chapterDrafts(demo.chapters),
        libraryStatus: demo.status,
        isFavorite: demo.favorite,
      ),
    );

    if (demo.secondLink) {
      await library.linkSource(
        SourceLinkAddition(
          mangaId: added.manga.id,
          sourceId: 'demo-b',
          sourceMangaKey: 'demo-b-key-$index',
          chapters: _chapterDrafts(demo.secondChapters!),
        ),
      );
    }

    final links = await library.watchLinks(added.manga.id).first;
    final primary = links.reduce(
      (a, b) => (a.chapterCount ?? 0) >= (b.chapterCount ?? 0) ? a : b,
    );
    final chaptersForPrimary = await chapters.chaptersFor(primary.id);

    for (var i = 0; i < demo.readCount && i < chaptersForPrimary.length; i++) {
      await chapters.saveProgress(
        chaptersForPrimary[i].id,
        isRead: true,
        progress: ReadingProgress(pageIndex: 0, fraction: 1),
      );
    }

    // One in-progress chapter right after the read run, so Continue Reading has
    // a position to show and the card is not fully read.
    if (demo.readCount > 0 && demo.readCount < chaptersForPrimary.length) {
      await chapters.saveProgress(
        chaptersForPrimary[demo.readCount].id,
        isRead: false,
        progress: ReadingProgress(pageIndex: 0, fraction: 0.4),
      );
    }
  }

  return true;
}

/// The ten mockup titles. Chapter counts are 5–140; three are favourites; two
/// have a second source link; one is fully read, one untouched.
final List<_DemoTitle> _demoTitles = <_DemoTitle>[
  _DemoTitle(
    title: 'Hollow Lantern',
    status: LibraryStatus.reading,
    favorite: true,
    chapters: 42,
    readCount: 12,
    coverColor: 0xFF3A4A3C,
  ),
  _DemoTitle(
    title: 'Salt & Static',
    status: LibraryStatus.completed,
    favorite: true,
    chapters: 120,
    readCount: 120,
    coverColor: 0xFF5C4A3A,
  ),
  _DemoTitle(
    title: 'The Ninth Orchard',
    status: LibraryStatus.planToRead,
    favorite: true,
    chapters: 18,
    readCount: 0,
    coverColor: 0xFF4A5560,
  ),
  _DemoTitle(
    title: 'Paper Tigers of Lowtide',
    status: LibraryStatus.onHold,
    favorite: false,
    chapters: 36,
    readCount: 5,
    secondLink: true,
    secondChapters: 12,
    coverColor: 0xFF6B4A44,
  ),
  _DemoTitle(
    title: 'Ashfall Courier',
    status: LibraryStatus.dropped,
    favorite: false,
    chapters: 8,
    readCount: 2,
    coverColor: 0xFF444A52,
  ),
  _DemoTitle(
    title: 'Midnight Ledger',
    status: LibraryStatus.reading,
    favorite: false,
    chapters: 64,
    readCount: 30,
    secondLink: true,
    secondChapters: 20,
    coverColor: 0xFF3E4650,
  ),
  _DemoTitle(
    title: 'Glass Harbor',
    status: LibraryStatus.completed,
    favorite: false,
    chapters: 96,
    readCount: 20,
    coverColor: 0xFF56605A,
  ),
  _DemoTitle(
    title: 'Quiet Engine',
    status: LibraryStatus.reading,
    favorite: false,
    chapters: 12,
    readCount: 0,
    coverColor: 0xFF5A4A3C,
  ),
  _DemoTitle(
    title: 'Wren & the Weather',
    status: LibraryStatus.planToRead,
    favorite: false,
    chapters: 24,
    readCount: 3,
    coverColor: 0xFF46545C,
  ),
  _DemoTitle(
    title: 'Last Train to Vell',
    status: LibraryStatus.dropped,
    favorite: false,
    chapters: 6,
    readCount: 1,
    coverColor: 0xFF54444A,
  ),
];

class _DemoTitle {
  _DemoTitle({
    required this.title,
    required this.status,
    required this.favorite,
    required this.chapters,
    required this.readCount,
    required this.coverColor,
    this.secondLink = false,
    this.secondChapters,
  });

  final String title;
  final LibraryStatus status;
  final bool favorite;
  final int chapters;
  final int readCount;
  final int coverColor;
  final bool secondLink;
  final int? secondChapters;
}

List<ChapterDraft> _chapterDrafts(int count) => <ChapterDraft>[
  for (var i = 0; i < count; i++)
    ChapterDraft(
      sourceChapterKey: 'ch-${i + 1}',
      numberDisplay: '${i + 1}',
      number: i + 1,
    ),
];

Source _demoSource(String id, String displayName) => Source(
  id: id,
  displayName: displayName,
  version: '0.0.1-demo',
  kind: SourceKind.local,
  installedAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

/// A clock that advances per call so the demo has a believable reading
/// timeline instead of every row sharing one timestamp.
class _DemoClock implements Clock {
  DateTime _now = DateTime.utc(2026, 1, 1, 9);

  @override
  DateTime now() => _now = _now.add(const Duration(seconds: 37));
}
