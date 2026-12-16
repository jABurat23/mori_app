import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/database/connection.dart';
import '../../core/logging/app_logger.dart';
import '../../core/utilities/clock.dart';
import '../../core/utilities/id_generator.dart';
import '../../domain/commands/library_addition.dart';
import '../../domain/entities/chapter.dart';
import '../../domain/enums/library_status.dart';
import '../../domain/enums/manga_source_status.dart';
import '../../domain/read_models/add_series_result.dart';
import '../../domain/read_models/duplicate_hint.dart';
import '../../domain/read_models/refresh_result.dart';
import '../../domain/repositories/chapter_repository.dart';
import '../../domain/repositories/library_repository.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../domain/repositories/source_repository.dart';
import '../../domain/sources/remote_chapter.dart';
import '../../domain/value_objects/title_normalizer.dart';
import '../sources/local/local_exceptions.dart';
import '../sources/local/local_layout.dart';
import '../sources/local/local_scan_result.dart';
import '../sources/local/local_source.dart';

/// Imports Local Files series into the library and keeps linked series in
/// sync with disk (`docs/SOURCES.md` §4.1).
///
/// Adding snapshots everything — metadata and the cover file — through the
/// repositories, so the title renders even if the source folder later moves.
/// Refreshing never deletes chapters: a chapter that disappears from disk
/// keeps its row, its id and its progress; only its link can go
/// `unavailable`, and only when its whole series folder is gone.
// Not final: widget tests subclass it with a recording fake for the Browse
// add flow, the same way `FakeBrowseController` stands in for the controller.
class LocalLibraryService {
  LocalLibraryService({
    required this.source,
    required this.library,
    required this.chapters,
    required this.settings,
    required this.sources,
    required this.paths,
    required this.clock,
    required this.ids,
  });

  final LocalSource source;
  final LibraryRepository library;
  final ChapterRepository chapters;
  final SettingsRepository settings;

  /// Resolves source display names for [DuplicateHint.sourceNames]. Read-only.
  final SourceRepository sources;

  final DataPaths paths;

  /// Injected for wiring symmetry with the repositories; timestamps and ids
  /// are assigned by the repositories themselves.
  final Clock clock;

  /// See [clock].
  final IdGenerator ids;

  Future<RefreshResult>? _refreshInFlight;

  /// Snapshots the series [seriesKey] into the library.
  ///
  /// Copies the cover into `<covers>/<mangaId>.<ext>` and attaches it right
  /// after the add commits (the repository assigns the manga id the file is
  /// named after). A cover that cannot be copied is logged and skipped —
  /// the title is still added, because a missing cover is recoverable and a
  /// failed import is not.
  ///
  /// Throws `LibraryEntryExistsException` (from the repository) when the
  /// series is already linked. Existing titles with the same normalised
  /// title are reported as [AddSeriesResult.possibleDuplicateIds]; the add
  /// still proceeds.
  Future<AddSeriesResult> addSeries(
    String seriesKey, {
    LibraryStatus status = LibraryStatus.planToRead,
  }) async {
    final details = await source.details(seriesKey);
    final remoteChapters = await source.chapters(seriesKey);
    final drafts = <ChapterDraft>[
      for (final chapter in remoteChapters) _draftOf(chapter),
    ];
    final possibleDuplicateIds = await _possibleDuplicateIds(details.title);
    // Read the cover before the database write: if the bytes cannot be read
    // at all we still add the title (the source already logged why), but we
    // never start the add with cover IO still outstanding.
    final cover = await source.readCover(seriesKey);

    final item = await library.add(
      LibraryAddition(
        title: details.title,
        sourceId: LocalLayout.sourceId,
        sourceMangaKey: details.key,
        altTitles: details.altTitles,
        description: details.description,
        author: details.author,
        artist: details.artist,
        genres: details.genres,
        mangaStatus: details.status,
        year: details.year,
        sourceTitle: details.title,
        chapters: drafts,
        libraryStatus: status,
      ),
    );

    if (cover != null) {
      await _attachCover(item.manga.id, cover);
    }

    return AddSeriesResult(
      mangaId: item.manga.id,
      possibleDuplicateIds: possibleDuplicateIds,
    );
  }

  /// Re-scans the configured root for the Browse list without writing anything.
  ///
  /// This is exactly [LocalSource.scan] — kept as a named method so the Browse
  /// controller reads as intent, and so [refresh] keeps its different meaning
  /// (scan *and* update linked series). Throws
  /// [LocalRootUnavailableException] when no usable root is configured.
  Future<LocalScanResult> scanForBrowse() => source.scan();

  /// Library titles whose normalised title equals [seriesKey]'s normalised
  /// title, with the display names of the sources each is linked to.
  ///
  /// Read-only advice for the add sheet: nothing is linked, merged or written,
  /// and the caller may still add the series (MORI creates a separate entry).
  /// The series' own metadata is read through [source.details], so a series
  /// that vanished from disk fails here rather than producing a stale hint.
  Future<List<DuplicateHint>> findPossibleDuplicates(String seriesKey) async {
    final details = await source.details(seriesKey);
    final normalized = normalizeTitle(details.title);
    final items = await library.watchLibrary().first;
    final installed = await sources.watchInstalled().first;
    final names = <String, String>{
      for (final installedSource in installed)
        installedSource.id: installedSource.displayName,
    };

    final hints = <DuplicateHint>[];
    for (final item in items) {
      if (normalizeTitle(item.manga.title) != normalized) {
        continue;
      }
      final links = await library.watchLinks(item.manga.id).first;
      hints.add(
        DuplicateHint(
          mangaId: item.manga.id,
          title: item.manga.title,
          sourceNames: <String>[
            for (final link in links) names[link.sourceId] ?? link.sourceId,
          ],
        ),
      );
    }
    return hints;
  }

  /// Re-scans the root once and syncs every linked local series.
  ///
  /// Single-flight: while a refresh is running, concurrent callers receive
  /// the same future and only one scan happens.
  ///
  /// Throws [LocalRootUnavailableException] — changing nothing — when the
  /// root is unconfigured, missing, or unreadable.
  Future<RefreshResult> refresh() {
    final running = _refreshInFlight;
    if (running != null) {
      return running;
    }
    late final Future<RefreshResult> future;
    future = _runRefresh().whenComplete(() {
      if (identical(_refreshInFlight, future)) {
        _refreshInFlight = null;
      }
    });
    _refreshInFlight = future;
    return future;
  }

  /// Startup refresh: does nothing without a configured root, logs and
  /// swallows every failure, and never throws into bootstrap.
  Future<void> refreshInBackground() async {
    try {
      final root = (await settings.get(settingsKeyLocalRoot))?.trim();
      if (root == null || root.isEmpty) {
        return;
      }
      await refresh();
    } catch (error, stackTrace) {
      AppLogger.log.warning(
        'Background local refresh failed; continuing startup',
        error,
        stackTrace,
      );
    }
  }

  Future<RefreshResult> _runRefresh() async {
    final root = (await settings.get(settingsKeyLocalRoot))?.trim();
    if (root == null || root.isEmpty) {
      throw const LocalRootUnavailableException(
        message: 'No local root is configured',
      );
    }

    // One scan up front: a missing or unreadable root throws here, before
    // any write, so a refresh can never half-apply.
    final scan = await source.scan();
    final byKey = <String, LocalSeriesScan>{
      for (final series in scan.series) series.key: series,
    };

    var linked = 0;
    var updated = 0;
    var unavailable = 0;
    var inserted = 0;
    var updatedChapters = 0;

    final items = await library.watchLibrary().first;
    for (final item in items) {
      final links = await library.watchLinks(item.manga.id).first;
      for (final link in links) {
        if (link.sourceId != LocalLayout.sourceId) {
          continue;
        }
        linked++;
        final found = byKey[link.sourceMangaKey];
        if (found == null) {
          // The folder is gone while the root still scans.
          await library.setLinkStatus(link.id, MangaSourceStatus.unavailable);
          unavailable++;
          continue;
        }
        final drafts = <ChapterDraft>[
          for (final chapter in found.chapters) _draftOf(chapter.remote),
        ];
        final sync = await chapters.upsertChapters(link.id, drafts);
        await library.setLinkStatus(link.id, MangaSourceStatus.ok);
        updated++;
        inserted += sync.inserted;
        updatedChapters += sync.updated;
      }
    }

    final result = RefreshResult(
      linkedSeries: linked,
      updatedSeries: updated,
      unavailableSeries: unavailable,
      insertedChapters: inserted,
      updatedChapters: updatedChapters,
    );
    AppLogger.log.info(
      'Local refresh: ${result.updatedSeries} updated, '
      '${result.unavailableSeries} unavailable, '
      '${result.insertedChapters} chapters inserted, '
      '${result.updatedChapters} updated',
    );
    return result;
  }

  Future<void> _attachCover(String mangaId, LocalCover cover) async {
    try {
      final coversDir = paths.covers;
      await coversDir.create(recursive: true);
      final file = File(p.join(coversDir.path, '$mangaId.${cover.extension}'));
      await file.writeAsBytes(cover.bytes, flush: true);
      await library.setCoverPath(mangaId, file.path);
    } catch (error, stackTrace) {
      AppLogger.log.warning(
        'Could not snapshot the cover of $mangaId; adding without one',
        error,
        stackTrace,
      );
    }
  }

  Future<List<String>> _possibleDuplicateIds(String title) async {
    final normalized = normalizeTitle(title);
    final items = await library.watchLibrary().first;
    return <String>[
      for (final item in items)
        if (normalizeTitle(item.manga.title) == normalized) item.manga.id,
    ];
  }

  static ChapterDraft _draftOf(RemoteChapter chapter) => ChapterDraft(
    sourceChapterKey: chapter.key,
    numberDisplay: chapter.numberDisplay,
    number: chapter.number,
    title: chapter.title,
    volume: chapter.volume,
    lang: chapter.lang,
    pageCount: chapter.pageCount,
    publishedAt: chapter.publishedAt,
  );
}
