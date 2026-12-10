import '../entities/reader_page.dart';
import '../enums/source_kind.dart';

/// Whether a chapter's cached page list can still be trusted
/// (`docs/DATABASE.md` §3.5).
enum PageCacheStatus {
  /// No page rows: the reader must resolve them before showing anything.
  missing,

  /// The stored URLs may still be used.
  fresh,

  /// The stored URLs are out of date; re-resolve before reading.
  stale,
}

/// Decides whether [pages] are usable at [now].
///
/// Rules, in order:
///
/// 1. No pages → [PageCacheStatus.missing].
/// 2. A known source page count that disagrees with the stored row count →
///    [PageCacheStatus.stale]. The source reordered or added pages.
/// 3. The chapter was fetched more recently than its oldest page →
///    [PageCacheStatus.stale]. A re-resolve happened but pages were not
///    rewritten.
/// 4. Local files never age out: their URLs are paths on disk, so the TTL
///    rule does not apply. Rules 1–3 still do.
/// 5. Otherwise the list is [PageCacheStatus.stale] once
///    `now - oldestFetchedAt >= ttl`, and [PageCacheStatus.fresh] before that.
///
/// A page without a `fetchedAt` is ignored when finding the oldest timestamp;
/// when no page has one, the age rule cannot fire. Stored rows always carry a
/// timestamp because `replacePages` stamps a missing one.
PageCacheStatus pageCacheStatus({
  required List<ReaderPage> pages,
  required DateTime chapterFetchedAt,
  int? chapterPageCount,
  required SourceKind sourceKind,
  required Duration ttl,
  required DateTime now,
}) {
  if (pages.isEmpty) {
    return PageCacheStatus.missing;
  }

  if (chapterPageCount != null && chapterPageCount != pages.length) {
    return PageCacheStatus.stale;
  }

  final oldest = _oldestFetchedAt(pages);
  if (oldest == null) {
    return PageCacheStatus.fresh;
  }

  if (chapterFetchedAt.isAfter(oldest)) {
    return PageCacheStatus.stale;
  }

  if (sourceKind == SourceKind.local) {
    return PageCacheStatus.fresh;
  }

  final age = now.difference(oldest);
  return age >= ttl ? PageCacheStatus.stale : PageCacheStatus.fresh;
}

DateTime? _oldestFetchedAt(List<ReaderPage> pages) {
  DateTime? oldest;
  for (final page in pages) {
    final fetchedAt = page.fetchedAt;
    if (fetchedAt == null) {
      continue;
    }
    if (oldest == null || fetchedAt.isBefore(oldest)) {
      oldest = fetchedAt;
    }
  }
  return oldest;
}
