import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../core/database/app_database.dart';
import '../../core/database/connection.dart';
import '../../core/logging/app_logger.dart';
import '../../core/utilities/clock.dart';
import '../../core/utilities/id_generator.dart';
import '../../data/repositories/drift_chapter_repository.dart';
import '../../data/repositories/drift_library_repository.dart';
import '../../data/repositories/drift_settings_repository.dart';
import '../../data/repositories/drift_source_repository.dart';
import '../../domain/commands/library_addition.dart';
import '../../domain/commands/source_link_addition.dart';
import '../../domain/entities/chapter.dart';
import '../../domain/entities/source.dart';
import '../../domain/enums/library_status.dart';
import '../../domain/enums/source_kind.dart';
import '../../domain/repositories/settings_repository.dart';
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

/// Folder name of the demo manga library inside the demo data root.
const String demoLocalLibraryFolderName = 'sample_manga';

/// Writes a fictional manga folder for the Browse demo and points the local
/// root at it on the first run.
///
/// The folder lives inside `%LOCALAPPDATA%\MORI-demo`, never next to real
/// series, so a demo run can never import a user's files by accident. Writes
/// are idempotent: an existing file is left untouched, so a second demo start
/// changes nothing on disk. Returns the folder path, or `null` when it could
/// not be written (the demo still starts, just with an empty Browse).
Future<String?> seedDemoLocalLibrary(
  AppDatabase database, {
  required DataPaths paths,
  Clock? clock,
}) async {
  final root = Directory(p.join(paths.root.path, demoLocalLibraryFolderName));
  try {
    await root.create(recursive: true);
    for (var index = 0; index < _demoLocalSeries.length; index++) {
      final series = _demoLocalSeries[index];
      final folder = Directory(p.join(root.path, series.title));
      await folder.create(recursive: true);
      if (series.comicInfo) {
        final comicInfo = File(p.join(folder.path, 'ComicInfo.xml'));
        if (!await comicInfo.exists()) {
          await comicInfo.writeAsString(_demoComicInfo(series.title));
        }
      }
      if (series.cover) {
        final cover = File(p.join(folder.path, 'cover.jpg'));
        if (!await cover.exists()) {
          await cover.writeAsBytes(
            _solidPngBytes(_demoColor(index, 0)),
            flush: true,
          );
        }
      }
      for (var chapter = 1; chapter <= series.chapters; chapter++) {
        await _writeDemoChapter(
          folder,
          chapter,
          isArchive: series.isArchive,
          color: _demoColor(index, chapter),
        );
      }
    }
  } catch (error, stackTrace) {
    AppLogger.log.warning(
      'Demo local library could not be written',
      error,
      stackTrace,
    );
    return null;
  }

  // Only claim the root when the demo build has not chosen one yet, so a folder
  // the user picked during an earlier demo run survives.
  final settings = DriftSettingsRepository(
    database,
    clock: clock ?? const SystemClock(),
  );
  final current = await settings.get(settingsKeyLocalRoot);
  if (current == null || current.trim().isEmpty) {
    await settings.set(settingsKeyLocalRoot, root.path);
  }
  return root.path;
}

const List<_DemoLocalSeries> _demoLocalSeries = <_DemoLocalSeries>[
  _DemoLocalSeries('Hollow Lantern', chapters: 12),
  _DemoLocalSeries('Salt & Static', chapters: 2, isArchive: false),
  _DemoLocalSeries('The Ninth Orchard', chapters: 5, comicInfo: true),
  _DemoLocalSeries('Paper Tide', chapters: 3, isArchive: false, cover: true),
  _DemoLocalSeries('Iron Meadow', chapters: 8),
  _DemoLocalSeries('Quiet Harbor', chapters: 4, isArchive: false),
];

Future<void> _writeDemoChapter(
  Directory seriesFolder,
  int chapter, {
  required bool isArchive,
  required (int, int, int) color,
}) async {
  if (isArchive) {
    final file = File(p.join(seriesFolder.path, 'Chapter $chapter.cbz'));
    if (await file.exists()) return;
    final archive = Archive()
      ..addFile(
        ArchiveFile.bytes(
          '${chapter.toString().padLeft(3, '0')}.png',
          _solidPngBytes(color),
        ),
      );
    await file.writeAsBytes(ZipEncoder().encode(archive), flush: true);
    return;
  }

  final folder = Directory(p.join(seriesFolder.path, 'Chapter $chapter'));
  await folder.create(recursive: true);
  final page = File(p.join(folder.path, '001.png'));
  if (await page.exists()) return;
  await page.writeAsBytes(_solidPngBytes(color), flush: true);
}

/// A minimal series-level `ComicInfo.xml` so the demo exercises the metadata
/// mapping the local scanner applies to real folders.
String _demoComicInfo(String title) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<ComicInfo>'
    '<Series>$title</Series>'
    '<Summary>A fictional demo series seeded by MORI_DEMO.</Summary>'
    '<Writer>Demo Writer</Writer>'
    '<Penciller>Demo Artist</Penciller>'
    '<Genre>Demo, Fiction</Genre>'
    '<Year>2026</Year>'
    '</ComicInfo>\n';

/// Solid-colour RGB triples cycled across demo series and chapters.
const List<(int, int, int)> _demoPalette = <(int, int, int)>[
  (110, 138, 96),
  (176, 141, 87),
  (96, 123, 160),
  (158, 96, 96),
  (120, 104, 158),
  (84, 150, 150),
];

(int, int, int) _demoColor(int seriesIndex, int chapter) =>
    _demoPalette[(seriesIndex * 3 + chapter) % _demoPalette.length];

/// Encodes a solid-colour 400x600 RGBA PNG with `dart:io`'s zlib encoder.
///
/// The demo needs real, decodable pages (so covers and page counts are
/// honest) without a new image package: filter-0 scanlines of one repeated
/// RGBA pixel, compressed as a single IDAT chunk with hand-written chunk
/// CRCs. A solid image compresses to a few kilobytes, so seeding stays fast.
Uint8List _solidPngBytes((int, int, int) color) {
  const width = 400;
  const height = 600;
  final (red, green, blue) = color;

  final raw = Uint8List(height * (1 + width * 4));
  var offset = 0;
  for (var y = 0; y < height; y++) {
    raw[offset++] = 0; // filter: none
    for (var x = 0; x < width; x++) {
      raw[offset++] = red;
      raw[offset++] = green;
      raw[offset++] = blue;
      raw[offset++] = 255;
    }
  }
  final compressed = ZLibEncoder().encode(raw);

  final ihdr = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, 6); // colour type RGBA; compression/filter/interlace 0

  final out = BytesBuilder()
    ..add(<int>[137, 80, 78, 71, 13, 10, 26, 10])
    ..add(_pngChunk('IHDR', ihdr.buffer.asUint8List()))
    ..add(_pngChunk('IDAT', compressed))
    ..add(_pngChunk('IEND', const <int>[]));
  return out.toBytes();
}

Uint8List _pngChunk(String type, List<int> data) {
  final typeBytes = type.codeUnits;
  final length = ByteData(4)..setUint32(0, data.length);
  final crc = ByteData(4)..setUint32(0, _crc32(<int>[...typeBytes, ...data]));
  return (BytesBuilder()
        ..add(length.buffer.asUint8List())
        ..add(typeBytes)
        ..add(data)
        ..add(crc.buffer.asUint8List()))
      .toBytes();
}

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc & 1) != 0 ? 0xEDB88320 ^ (crc >> 1) : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

class _DemoLocalSeries {
  const _DemoLocalSeries(
    this.title, {
    required this.chapters,
    this.isArchive = true,
    this.comicInfo = false,
    this.cover = false,
  });

  final String title;
  final int chapters;
  final bool isArchive;

  /// Write a series-level ComicInfo.xml (only the Ninth Orchard has one).
  final bool comicInfo;

  /// Write a loose cover.jpg (only Paper Tide has one).
  final bool cover;
}
