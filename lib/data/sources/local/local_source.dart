import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../../core/logging/app_logger.dart';
import '../../../core/utilities/natural_sort.dart';
import '../../../domain/entities/reader_page.dart';
import '../../../domain/repositories/settings_repository.dart';
import '../../../domain/sources/remote_chapter.dart';
import '../../../domain/sources/series_details.dart';
import '../../../domain/sources/series_summary.dart';
import '../../../domain/sources/source_adapter.dart';
import 'local_archive.dart';
import 'local_exceptions.dart';
import 'local_layout.dart';
import 'local_page_loader.dart';
import 'local_scan_result.dart';
import 'local_scanner.dart';

/// Cover bytes plus the extension the copied file should carry.
final class LocalCover {
  const LocalCover({required this.bytes, required this.extension});

  final Uint8List bytes;

  /// Lowercase extension without a dot (`jpg`, `png`, ...).
  final String extension;
}

/// The Local Files source: folders on disk, read through [LocalScanner].
///
/// Implements the minimal adapter contract in `docs/SOURCES.md` §2. Every
/// operation resolves the root from settings first, so a missing or
/// unreadable root throws [LocalRootUnavailableException] before anything
/// else happens.
class LocalSource implements SourceAdapter {
  LocalSource({required SettingsRepository settingsRepository})
    : _settings = settingsRepository,
      _loader = LocalPageLoader(settingsRepository: settingsRepository);

  final SettingsRepository _settings;
  final LocalScanner _scanner = const LocalScanner();
  final LocalPageLoader _loader;

  @override
  String get id => LocalLayout.sourceId;

  /// Scans the whole configured root once.
  ///
  /// This is the refresh path: the import service consumes it directly
  /// instead of re-scanning per operation.
  Future<LocalScanResult> scan() async {
    final root = await _requireRoot();
    return _scanner.scanRoot(root);
  }

  @override
  Future<List<SeriesSummary>> listSeries() async {
    final result = await scan();
    return <SeriesSummary>[
      for (final series in result.series)
        SeriesSummary(
          key: series.key,
          title: series.details.title,
          coverPath: series.details.coverPath,
        ),
    ];
  }

  @override
  Future<SeriesDetails> details(String mangaKey) async {
    final series = await _scanSeries(mangaKey);
    return series.details;
  }

  @override
  Future<List<RemoteChapter>> chapters(String mangaKey) async {
    final series = await _scanSeries(mangaKey);
    return <RemoteChapter>[for (final c in series.chapters) c.remote];
  }

  @override
  Future<List<ReaderPage>> pages(String mangaKey, String chapterKey) async {
    final series = await _scanSeries(mangaKey);
    LocalChapterScan? chapter;
    for (final candidate in series.chapters) {
      if (candidate.key == chapterKey) {
        chapter = candidate;
        break;
      }
    }
    if (chapter == null) {
      throw LocalChapterNotFoundException(mangaKey, chapterKey);
    }

    final urls = chapter.isArchive
        ? _archivePageUrls(chapter)
        : <String>[
            for (final path in _scanner.folderPagePaths(chapter.absolutePath))
              localFilePageUrl(path),
          ];

    return <ReaderPage>[
      for (var i = 0; i < urls.length; i++)
        ReaderPage(
          // The adapter does not know MORI ids; the caller stamps the
          // persisted chapter id (see SourceAdapter.pages).
          chapterId: '',
          pageIndex: i,
          url: urls[i],
        ),
    ];
  }

  /// Cover bytes for [mangaKey]: the loose cover file when one exists, else
  /// the first page of the first chapter.
  ///
  /// Goes through [LocalPageLoader], so the 64 MiB page cap and the
  /// inside-root rule apply to covers too. A cover that cannot be read is
  /// logged and reported as `null` — never as an exception — so a corrupt
  /// first page cannot block importing the series.
  Future<LocalCover?> readCover(String mangaKey) async {
    final series = await _scanSeries(mangaKey);

    final loosePath = series.details.coverPath;
    if (loosePath != null) {
      final bytes = await _tryLoad(localFilePageUrl(loosePath), mangaKey);
      if (bytes != null) {
        return LocalCover(
          bytes: bytes,
          extension: _coverExtension(p.basename(loosePath)),
        );
      }
      // An unreadable loose cover falls through to the first-page cover.
    }

    if (series.chapters.isEmpty) {
      return null;
    }
    final first = series.chapters.first;
    final String pageUrl;
    final String pageName;
    if (first.isArchive) {
      final entries = _archivePageEntries(first);
      if (entries.isEmpty) {
        return null;
      }
      pageName = entries.first;
      pageUrl = localArchivePageUrl(first.absolutePath, pageName);
    } else {
      final pages = _scanner.folderPagePaths(first.absolutePath);
      if (pages.isEmpty) {
        return null;
      }
      pageName = p.basename(pages.first);
      pageUrl = localFilePageUrl(pages.first);
    }

    final bytes = await _tryLoad(pageUrl, mangaKey);
    if (bytes == null) {
      return null;
    }
    return LocalCover(bytes: bytes, extension: _coverExtension(pageName));
  }

  Future<Uint8List?> _tryLoad(String url, String mangaKey) async {
    try {
      return await _loader.load(url);
    } catch (error, stackTrace) {
      AppLogger.log.warning(
        'Could not read the cover of "$mangaKey"',
        error,
        stackTrace,
      );
      return null;
    }
  }

  List<String> _archivePageEntries(LocalChapterScan chapter) {
    final infos = LocalArchive.listEntryInfos(chapter.absolutePath);
    return <String>[
      for (final info in infos)
        if (isPageEntryName(info.name)) info.name,
    ]..sort(naturalCompare);
  }

  List<String> _archivePageUrls(LocalChapterScan chapter) => <String>[
    for (final entry in _archivePageEntries(chapter))
      localArchivePageUrl(chapter.absolutePath, entry),
  ];

  Future<LocalSeriesScan> _scanSeries(String seriesKey) async {
    if (seriesKey.isEmpty ||
        seriesKey.contains('/') ||
        seriesKey.contains('\\') ||
        seriesKey == '..' ||
        seriesKey == '.') {
      throw LocalSeriesNotFoundException(seriesKey);
    }
    final root = await _requireRoot();
    final scan = _scanner.scanSeries(root, seriesKey);
    if (scan == null) {
      throw LocalSeriesNotFoundException(seriesKey);
    }
    return scan;
  }

  Future<String> _requireRoot() async {
    final root = (await _settings.get(settingsKeyLocalRoot))?.trim();
    if (root == null || root.isEmpty) {
      throw const LocalRootUnavailableException(
        message: 'No local root is configured',
      );
    }
    LocalScanner.requireUsableRoot(root);
    return root;
  }

  static String _coverExtension(String fileName) {
    final extension = LocalLayout.extensionOf(fileName);
    return extension.isEmpty ? 'jpg' : extension;
  }
}
