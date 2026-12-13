import '../entities/reader_page.dart';
import 'remote_chapter.dart';
import 'series_details.dart';
import 'series_summary.dart';

/// The boundary between MORI and one source (`docs/SOURCES.md` §2).
///
/// Only domain types cross this boundary: the reader consumes [ReaderPage]
/// values and never imports a source (invariant #1 in `AGENTS.md`). Adapters
/// return models; a repository decides what to persist, so an adapter may
/// never touch the database.
abstract interface class SourceAdapter {
  /// Stable source id, e.g. `local`. Stored on `manga_sources.source_id`.
  String get id;

  /// Every series the source currently offers, in display order.
  Future<List<SeriesSummary>> listSeries();

  /// Full metadata for one series.
  Future<SeriesDetails> details(String mangaKey);

  /// The chapter list of one series, best-known-first.
  Future<List<RemoteChapter>> chapters(String mangaKey);

  /// Resolved pages of one chapter, dense `0..n-1` by `pageIndex`.
  ///
  /// The adapter does not know MORI ids, so each page's `chapterId` is left
  /// empty; the caller stamps the persisted chapter id when it stores the
  /// pages (`ChapterRepository.replacePages` requires it to match).
  /// URLs are absolute; local pages use `file:` URIs or the `mori-archive:`
  /// scheme defined in `docs/SOURCES.md`.
  Future<List<ReaderPage>> pages(String mangaKey, String chapterKey);
}
