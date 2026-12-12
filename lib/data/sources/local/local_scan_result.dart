import '../../../domain/sources/remote_chapter.dart';
import '../../../domain/sources/series_details.dart';

/// One thing the scan could not read (corrupt archive, unreadable folder).
/// Recorded, never thrown: a single bad file must not fail a whole scan.
final class LocalProblem {
  const LocalProblem({required this.path, required this.reason});

  /// Absolute path of the offending file or folder.
  final String path;

  /// Why it was skipped, for logs and the eventual problems UI.
  final String reason;

  @override
  String toString() => 'LocalProblem(path: $path, reason: $reason)';
}

/// One chapter found by the scan, with its merged remote view.
final class LocalChapterScan {
  const LocalChapterScan({
    required this.key,
    required this.absolutePath,
    required this.isArchive,
    required this.name,
    required this.pageCount,
    required this.publishedAt,
    required this.remote,
  });

  /// Path relative to the series folder, `/` separators.
  final String key;

  /// Absolute filesystem path of the archive file or chapter folder.
  final String absolutePath;

  final bool isArchive;

  /// Basename used for name parsing (archive file name or folder name).
  final String name;

  /// Image entries inside the chapter (after junk filtering).
  final int pageCount;

  /// Last-modified time of the archive file or folder, UTC.
  final DateTime? publishedAt;

  /// The chapter as the adapter reports it (name parsed, ComicInfo applied).
  final RemoteChapter remote;
}

/// One series found by the scan, with its merged metadata.
final class LocalSeriesScan {
  const LocalSeriesScan({
    required this.key,
    required this.folderPath,
    required this.details,
    required this.chapters,
  });

  /// The series folder name — its `sourceMangaKey`.
  final String key;

  /// Absolute path of the series folder.
  final String folderPath;

  /// Metadata merged from folder name and ComicInfo (see `SeriesDetails`).
  final SeriesDetails details;

  /// Chapters in reading order (number ascending, unnumbered last).
  final List<LocalChapterScan> chapters;
}

/// The outcome of scanning the whole local root once.
final class LocalScanResult {
  const LocalScanResult({
    required this.series,
    required this.problems,
    required this.ignoredFiles,
  });

  final List<LocalSeriesScan> series;
  final List<LocalProblem> problems;

  /// Regular files the scan encountered but did not use: unsupported
  /// extensions, loose images outside chapter folders, and non-image files
  /// inside chapter folders. Junk (`Thumbs.db`, `.DS_Store`, hidden files,
  /// `__MACOSX` contents) is filtered silently and not counted.
  final int ignoredFiles;
}
