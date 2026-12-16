import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../core/utilities/natural_sort.dart';
import '../sources/local/local_archive.dart';
import '../sources/local/local_layout.dart';
import '../sources/local/local_scan_result.dart';

/// Reads the cover bytes for one scanned series.
typedef SeriesCoverReader = Future<Uint8List?> Function(LocalSeriesScan series);

/// A bounded, in-memory LRU of series cover bytes for the Browse grid.
///
/// Covers are loaded **lazily**: `load` is called only by cards that are
/// actually built, so scrolling past a series never reads its archive. The
/// cache keeps at most [capacity] entries (100 by default); a hit is moved to
/// the most-recently-used end and the oldest entry is evicted on overflow.
///
/// The bytes are decoded by the widget with `Image.memory(cacheWidth:
/// [decodeWidth])`, so Flutter decodes a 300px-wide thumbnail off the UI
/// isolate and the full page image is never decoded for a card.
final class SeriesCoverLoader {
  SeriesCoverLoader({required this.reader, this.capacity = 100})
    : assert(capacity > 0, 'the LRU needs at least one slot');

  /// Width passed to the image decoder for grid covers.
  static const int decodeWidth = 300;

  final SeriesCoverReader reader;
  final int capacity;

  /// Dart's `Map` preserves insertion order, so the first key is the least
  /// recently used entry: a hit is removed and re-inserted, and eviction drops
  /// `keys.first`.
  final Map<String, Future<Uint8List?>> _cache = <String, Future<Uint8List?>>{};

  /// The cached cover future for [series], reading it on first use.
  Future<Uint8List?> load(LocalSeriesScan series) {
    final existing = _cache.remove(series.key);
    if (existing != null) {
      _cache[series.key] = existing;
      return existing;
    }

    final pending = reader(series);
    _cache[series.key] = pending;
    while (_cache.length > capacity) {
      _cache.remove(_cache.keys.first);
    }
    return pending;
  }

  /// Entries currently held, including in-flight reads.
  int get cachedCount => _cache.length;

  bool isCached(String seriesKey) => _cache.containsKey(seriesKey);

  void clear() => _cache.clear();
}

/// Production reader for [SeriesCoverLoader].
///
/// Archive listing and entry decompression are synchronous inside the
/// `archive` package, so doing them on the UI isolate would freeze the grid
/// for the duration of each read. `Isolate.run` moves the whole read — loose
/// cover file or first page of the first chapter — to a short-lived isolate
/// and sends back only the bytes.
///
/// The paths come from [LocalSeriesScan], which the scanner produced inside the
/// configured root; this is not a URL entry point, so it deliberately does not
/// repeat `LocalPageLoader`'s root check.
Future<Uint8List?> readSeriesCoverOffThread(LocalSeriesScan series) async {
  final loose = series.details.coverPath;
  final first = series.chapters.isEmpty ? null : series.chapters.first;
  if (loose == null && first == null) {
    return null;
  }

  // A named record of primitives is sendable between isolates; the scan
  // objects themselves are not part of the message.
  final paths = (
    loose: loose,
    chapter: first?.absolutePath,
    isArchive: first?.isArchive ?? false,
  );
  return Isolate.run(() => _readCoverSync(paths));
}

Uint8List? _readCoverSync(
  ({String? loose, String? chapter, bool isArchive}) paths,
) {
  final loose = paths.loose;
  if (loose != null) {
    try {
      return File(loose).readAsBytesSync();
    } on FileSystemException {
      // An unreadable loose cover falls through to the first page, exactly as
      // `LocalSource.readCover` does.
    }
  }

  final chapter = paths.chapter;
  if (chapter == null) {
    return null;
  }

  try {
    if (paths.isArchive) {
      final entries = <String>[
        for (final info in LocalArchive.listEntryInfos(chapter))
          if (isPageEntryName(info.name)) info.name,
      ]..sort(naturalCompare);
      if (entries.isEmpty) {
        return null;
      }
      final first = entries.first;
      return LocalArchive.readFirstEntry(
        chapter,
        (String name) => name == first,
      );
    }

    final pages = <File>[
      for (final entity in Directory(
        chapter,
      ).listSync(recursive: true, followLinks: false))
        if (entity is File && LocalLayout.isImageName(p.basename(entity.path)))
          entity,
    ]..sort((a, b) => naturalCompare(a.path, b.path));
    if (pages.isEmpty) {
      return null;
    }
    return pages.first.readAsBytesSync();
  } on Exception {
    // A corrupt archive, a vanished folder or a malformed entry all mean "no
    // cover": the card falls back to the tint + initial, never an error.
    return null;
  }
}
