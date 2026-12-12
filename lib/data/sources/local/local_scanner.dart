import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/logging/app_logger.dart';
import '../../../core/utilities/natural_sort.dart';
import '../../../domain/sources/remote_chapter.dart';
import '../../../domain/sources/series_details.dart';
import '../../../domain/value_objects/chapter_name_parser.dart';
import 'comic_info_parser.dart';
import 'local_archive.dart';
import 'local_exceptions.dart';
import 'local_layout.dart';
import 'local_scan_result.dart';

/// Walks the configured local root and reports what is on disk
/// (`docs/SOURCES.md` §4.1).
///
/// The scan is read-only and forgiving: unreadable folders and corrupt
/// archives become [LocalProblem]s, unsupported files are counted, and only
/// a missing or unreadable root throws ([LocalRootUnavailableException]).
/// Directory symlinks and junctions are never followed: listings run with
/// `followLinks: false`, so links surface as `Link` entities and are skipped.
final class LocalScanner {
  const LocalScanner();

  /// Scans every series under [rootPath].
  ///
  /// Yields to the event loop between series so a large library does not
  /// freeze the UI.
  Future<LocalScanResult> scanRoot(String rootPath) async {
    requireUsableRoot(rootPath);
    final root = Directory(rootPath);

    final List<FileSystemEntity> entries;
    try {
      entries = root.listSync(followLinks: false);
    } on FileSystemException catch (error) {
      throw LocalRootUnavailableException(
        rootPath: rootPath,
        message: 'Local root is unreadable: $error',
      );
    }

    final problems = <LocalProblem>[];
    final series = <LocalSeriesScan>[];
    var ignoredFiles = 0;

    // Deterministic order: series are reported sorted by folder name.
    final folders =
        entries
            .whereType<Directory>()
            .where((d) => !LocalLayout.isSkippedFolderName(p.basename(d.path)))
            .toList()
          ..sort((a, b) => naturalCompare(a.path, b.path));

    for (final folder in folders) {
      final scan = _scanSeriesFolder(folder, problems: problems);
      ignoredFiles += scan.ignored;
      if (scan.series != null) {
        series.add(scan.series!);
      }
      await Future<void>.delayed(Duration.zero);
    }

    return LocalScanResult(
      series: series,
      problems: problems,
      ignoredFiles: ignoredFiles,
    );
  }

  /// Scans one series folder, or returns `null` when it does not exist.
  ///
  /// Problems found inside the folder are logged, not returned: callers of
  /// the single-series operations only need the series itself.
  LocalSeriesScan? scanSeries(String rootPath, String seriesKey) {
    final folder = Directory(p.join(rootPath, seriesKey));
    if (!folder.existsSync()) {
      return null;
    }
    final problems = <LocalProblem>[];
    final scan = _scanSeriesFolder(folder, problems: problems);
    for (final problem in problems) {
      AppLogger.log.warning(
        'Local scan problem: ${problem.path}: ${problem.reason}',
      );
    }
    return scan.series;
  }

  /// Sorted absolute paths of a chapter folder's page images.
  ///
  /// Same filtering and recursion as the scan (§4.1): hidden files, junk
  /// names and skipped folders are excluded, symlinks are not followed.
  /// Non-image files are simply left out; counting them is the scan's job.
  List<String> folderPagePaths(String chapterDirPath) {
    final problems = <LocalProblem>[];
    return _collectFolderPages(
      Directory(chapterDirPath),
      problems: problems,
      ignoredFiles: _Counter(),
    );
  }

  /// Throws [LocalRootUnavailableException] unless [rootPath] is an existing
  /// directory.
  static void requireUsableRoot(String rootPath) {
    if (rootPath.trim().isEmpty || !Directory(rootPath).existsSync()) {
      throw LocalRootUnavailableException(
        rootPath: rootPath,
        message: 'Local root does not exist or is not a folder',
      );
    }
  }

  ({LocalSeriesScan? series, int ignored}) _scanSeriesFolder(
    Directory seriesDir, {
    required List<LocalProblem> problems,
  }) {
    final seriesName = p.basename(seriesDir.path);
    final counter = _Counter();

    final List<FileSystemEntity> rootEntries;
    try {
      rootEntries = seriesDir.listSync(followLinks: false);
    } on FileSystemException catch (error) {
      final problem = LocalProblem(
        path: seriesDir.path,
        reason: 'Unreadable series folder: $error',
      );
      problems.add(problem);
      AppLogger.log.warning(problem.toString());
      return (series: null, ignored: counter.value);
    }

    final coverPath = _findCover(rootEntries);
    final seriesComicInfoPath = _findSeriesComicInfo(rootEntries);

    final chapters = <LocalChapterScan>[];
    _walk(
      seriesDir,
      seriesRootPath: seriesDir.path,
      isSeriesRoot: true,
      seriesName: seriesName,
      coverPath: coverPath,
      seriesComicInfoPath: seriesComicInfoPath,
      chapters: chapters,
      problems: problems,
      ignoredFiles: counter,
    );

    chapters.sort(_chapterOrder);

    final details = _buildDetails(
      seriesName: seriesName,
      coverPath: coverPath,
      seriesComicInfoPath: seriesComicInfoPath,
      chapters: chapters,
    );

    return (
      series: LocalSeriesScan(
        key: seriesName,
        folderPath: seriesDir.path,
        details: details,
        chapters: chapters,
      ),
      ignored: counter.value,
    );
  }

  void _walk(
    Directory dir, {
    required String seriesRootPath,
    required bool isSeriesRoot,
    required String seriesName,
    required String? coverPath,
    required String? seriesComicInfoPath,
    required List<LocalChapterScan> chapters,
    required List<LocalProblem> problems,
    required _Counter ignoredFiles,
  }) {
    final List<FileSystemEntity> children;
    try {
      children = dir.listSync(followLinks: false);
    } on FileSystemException catch (error) {
      final problem = LocalProblem(
        path: dir.path,
        reason: 'Unreadable folder: $error',
      );
      problems.add(problem);
      AppLogger.log.warning(problem.toString());
      return;
    }

    // A non-root directory that directly contains image files is a chapter
    // folder; everything below it belongs to that chapter.
    if (!isSeriesRoot &&
        children.any(
          (e) => e is File && LocalLayout.isImageName(p.basename(e.path)),
        )) {
      final pages = _collectFolderPages(
        dir,
        problems: problems,
        ignoredFiles: ignoredFiles,
      );
      chapters.add(
        _folderChapter(
          dir: dir,
          seriesRootPath: seriesRootPath,
          seriesName: seriesName,
          pageCount: pages.length,
        ),
      );
      return;
    }

    for (final child in children) {
      if (child is File) {
        final name = p.basename(child.path);
        if (isSeriesRoot &&
            (child.path == coverPath || child.path == seriesComicInfoPath)) {
          continue;
        }
        if (LocalLayout.isArchiveName(name)) {
          final chapter = _archiveChapter(
            file: child,
            seriesRootPath: seriesRootPath,
            seriesName: seriesName,
            problems: problems,
          );
          if (chapter != null) {
            chapters.add(chapter);
          }
        } else if (_isJunkFileName(name)) {
          // Filtered silently, like Thumbs.db inside a chapter folder.
          continue;
        } else {
          ignoredFiles.increment();
        }
      } else if (child is Directory) {
        if (LocalLayout.isSkippedFolderName(p.basename(child.path))) {
          continue;
        }
        _walk(
          child,
          seriesRootPath: seriesRootPath,
          isSeriesRoot: false,
          seriesName: seriesName,
          coverPath: coverPath,
          seriesComicInfoPath: seriesComicInfoPath,
          chapters: chapters,
          problems: problems,
          ignoredFiles: ignoredFiles,
        );
      }
      // Link entities (directory symlinks/junctions) are never followed.
    }
  }

  List<String> _collectFolderPages(
    Directory chapterDir, {
    required List<LocalProblem> problems,
    required _Counter ignoredFiles,
  }) {
    final pages = <String>[];

    void collect(Directory dir) {
      final List<FileSystemEntity> children;
      try {
        children = dir.listSync(followLinks: false);
      } on FileSystemException catch (error) {
        final problem = LocalProblem(
          path: dir.path,
          reason: 'Unreadable folder: $error',
        );
        problems.add(problem);
        AppLogger.log.warning(problem.toString());
        return;
      }
      for (final child in children) {
        if (child is File) {
          final name = p.basename(child.path);
          if (_isJunkFileName(name)) {
            continue;
          }
          if (LocalLayout.isImageName(name)) {
            pages.add(child.path);
          } else {
            ignoredFiles.increment();
          }
        } else if (child is Directory &&
            !LocalLayout.isSkippedFolderName(p.basename(child.path))) {
          collect(child);
        }
      }
    }

    collect(chapterDir);
    pages.sort(
      (a, b) => naturalCompare(
        LocalLayout.relativeKey(chapterDir.path, a),
        LocalLayout.relativeKey(chapterDir.path, b),
      ),
    );
    return pages;
  }

  LocalChapterScan? _archiveChapter({
    required File file,
    required String seriesRootPath,
    required String seriesName,
    required List<LocalProblem> problems,
  }) {
    final List<({String name, int size})> infos;
    try {
      infos = LocalArchive.listEntryInfos(file.path);
    } catch (error, stackTrace) {
      final problem = LocalProblem(
        path: file.path,
        reason: 'Unreadable archive: $error',
      );
      problems.add(problem);
      AppLogger.log.warning(problem.toString(), error, stackTrace);
      return null;
    }

    final pageEntries = <String>[
      for (final info in infos)
        if (isPageEntryName(info.name)) info.name,
    ]..sort(naturalCompare);

    final comicInfo = _archiveComicInfo(file.path);
    final name = p.basename(file.path);
    final key = LocalLayout.relativeKey(seriesRootPath, file.path);
    final publishedAt = _modifiedAt(file.path);

    return LocalChapterScan(
      key: key,
      absolutePath: file.path,
      isArchive: true,
      name: name,
      pageCount: pageEntries.length,
      publishedAt: publishedAt,
      remote: _mergeChapter(
        key: key,
        name: _displayName(name),
        parsed: parseChapterName(name, seriesName: seriesName),
        comicInfo: comicInfo,
        pageCount: pageEntries.length,
        publishedAt: publishedAt,
      ),
    );
  }

  LocalChapterScan _folderChapter({
    required Directory dir,
    required String seriesRootPath,
    required String seriesName,
    required int pageCount,
  }) {
    final name = p.basename(dir.path);
    final publishedAt = _modifiedAt(dir.path);
    return LocalChapterScan(
      key: LocalLayout.relativeKey(seriesRootPath, dir.path),
      absolutePath: dir.path,
      isArchive: false,
      name: name,
      pageCount: pageCount,
      publishedAt: publishedAt,
      remote: _mergeChapter(
        key: LocalLayout.relativeKey(seriesRootPath, dir.path),
        name: name,
        parsed: parseChapterName(name, seriesName: seriesName),
        comicInfo: null,
        pageCount: pageCount,
        publishedAt: publishedAt,
      ),
    );
  }

  /// Applies chapter-level ComicInfo overrides (Title, Number, Volume,
  /// LanguageISO) over the name parse.
  RemoteChapter _mergeChapter({
    required String key,
    required String name,
    required ParsedChapterName parsed,
    required ComicInfoData? comicInfo,
    required int pageCount,
    required DateTime? publishedAt,
  }) {
    var number = parsed.number;
    var numberDisplay = parsed.numberDisplay;
    final overrideNumber = comicInfo?.number == null
        ? null
        : double.tryParse(comicInfo!.number!);
    if (overrideNumber != null) {
      number = overrideNumber;
      numberDisplay = formatChapterNumber(overrideNumber);
    }
    return RemoteChapter(
      key: key,
      name: name,
      numberDisplay: numberDisplay,
      number: number,
      volume: comicInfo?.volume ?? parsed.volume,
      title: comicInfo?.title ?? parsed.title,
      lang: comicInfo?.languageISO,
      pageCount: pageCount,
      publishedAt: publishedAt,
    );
  }

  SeriesDetails _buildDetails({
    required String seriesName,
    required String? coverPath,
    required String? seriesComicInfoPath,
    required List<LocalChapterScan> chapters,
  }) {
    ComicInfoData? comicInfo;
    if (seriesComicInfoPath != null) {
      comicInfo = _readComicInfoFile(seriesComicInfoPath);
    }
    if (comicInfo == null) {
      // Fall back to the ComicInfo.xml inside the first chapter archive.
      for (final chapter in chapters) {
        if (!chapter.isArchive) {
          continue;
        }
        comicInfo = _archiveComicInfo(chapter.absolutePath);
        if (comicInfo != null) {
          break;
        }
      }
    }

    final altTitles = <String>[
      if (comicInfo?.series != null && comicInfo!.series != seriesName)
        comicInfo.series!,
    ];
    final genres =
        comicInfo?.genre
            ?.split(',')
            .map((g) => g.trim())
            .where((g) => g.isNotEmpty)
            .toList() ??
        const <String>[];

    return SeriesDetails(
      key: seriesName,
      title: seriesName,
      altTitles: altTitles,
      description: comicInfo?.summary,
      author: comicInfo?.writer,
      artist: comicInfo?.penciller,
      genres: genres,
      year: comicInfo?.year,
      coverPath: coverPath,
    );
  }

  ComicInfoData? _readComicInfoFile(String path) {
    try {
      return parseComicInfoBytes(File(path).readAsBytesSync(), source: path);
    } catch (error, stackTrace) {
      AppLogger.log.warning(
        'Ignoring unreadable ComicInfo.xml in $path',
        error,
        stackTrace,
      );
      return null;
    }
  }

  ComicInfoData? _archiveComicInfo(String archivePath) {
    try {
      final bytes = LocalArchive.readFirstEntry(
        archivePath,
        (name) => name.toLowerCase() == 'comicinfo.xml',
      );
      if (bytes == null) {
        return null;
      }
      return parseComicInfoBytes(bytes, source: archivePath);
    } catch (error, stackTrace) {
      AppLogger.log.warning(
        'Ignoring unreadable ComicInfo.xml in $archivePath',
        error,
        stackTrace,
      );
      return null;
    }
  }

  String? _findCover(List<FileSystemEntity> entries) {
    for (final stem in LocalLayout.coverStems) {
      for (final entry in entries) {
        if (entry is File && p.basename(entry.path).toLowerCase() == stem) {
          return entry.path;
        }
      }
    }
    return null;
  }

  String? _findSeriesComicInfo(List<FileSystemEntity> entries) {
    for (final entry in entries) {
      if (entry is File &&
          p.basename(entry.path).toLowerCase() == 'comicinfo.xml') {
        return entry.path;
      }
    }
    return null;
  }

  bool _isJunkFileName(String name) =>
      name.startsWith('.') ||
      LocalLayout.junkFileNames.contains(name.toLowerCase());

  DateTime? _modifiedAt(String path) {
    try {
      return FileStat.statSync(path).modified.toUtc();
    } on FileSystemException {
      return null;
    }
  }

  /// The chapter label without its archive extension (`Ch.005.cbz` ->
  /// `Ch.005`); folder names pass through unchanged.
  static String _displayName(String name) {
    if (!LocalLayout.isArchiveName(name)) {
      return name;
    }
    final dot = name.lastIndexOf('.');
    return dot < 0 ? name : name.substring(0, dot);
  }

  static int _chapterOrder(LocalChapterScan a, LocalChapterScan b) {
    final an = a.remote.number;
    final bn = b.remote.number;
    if (an != null && bn != null) {
      final byNumber = an.compareTo(bn);
      if (byNumber != 0) {
        return byNumber;
      }
    } else if (an != null) {
      return -1;
    } else if (bn != null) {
      return 1;
    }
    return naturalCompare(a.key, b.key);
  }
}

final class _Counter {
  int value = 0;

  void increment() => value++;
}
