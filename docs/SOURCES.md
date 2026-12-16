# MORI — Source System

> **Status:** v0.9.0 · normative · December 2026 (§2 is the implemented contract;
> §3 governs future network sources)
> Read alongside `docs/ARCHITECTURE.md` (when written) and `docs/DATABASE.md`.

The source layer is the highest-risk part of MORI. Most of this document exists to keep
that risk contained: the reader must never know which source produced a page, and
removing a source must never destroy a user's library.

---

## 1. Principles

1. **The reader never imports a source.** Pages arrive as `ReaderPage` value objects
   with URLs and headers. Nothing above `data/sources/` references a concrete adapter.
2. **MORI owns identity.** `manga.id` is a MORI UUID, not a remote id. Remote ids live
   in `manga_sources.source_manga_key`.
3. **Sources are disposable.** Disabling or deleting an adapter marks its
   `manga_sources` rows `unavailable`. Library entries, progress, and history remain.
4. **Adapters are quarantined.** An adapter may not touch the database. It returns
   models; a repository decides what to persist.
5. **Normalise at the boundary.** Only the domain source models in `domain/sources/`
   cross it — never Drift rows, JSON maps, or adapter-internal types.

---

## 2. The contract

The contract is intentionally minimal — five members, all in
`domain/sources/source_adapter.dart`:

```dart
abstract interface class SourceAdapter {
  /// Stable source id, e.g. `local`. Stored on `manga_sources.source_id`.
  String get id;

  /// Every series the source currently offers, in display order.
  Future<List<SeriesSummary>> listSeries();

  /// Full metadata for one series.
  Future<SeriesDetails> details(String mangaKey);

  /// The chapter list of one series, best-known-first.
  Future<List<RemoteChapter>> chapters(String mangaKey);

  /// Resolved pages of one chapter, dense 0..n-1 by pageIndex.
  Future<List<ReaderPage>> pages(String mangaKey, String chapterKey);
}
```

`pages()` returns the reader's own `ReaderPage` — the adapter never knows MORI
ids, so each page arrives with `chapterId: ''` and the caller stamps the
persisted chapter id when storing (`ChapterRepository.replacePages` requires the
match). URLs are always absolute; the local source uses `file:` URIs and the
`mori-archive:` scheme (§4.1).

Deliberately **not** part of the contract:

- No descriptor object, no popular/latest/search/filters. A future network
  source adds a *separate* browse capability interface rather than widening this
  one; the reader and the import service only need the five members above.
- No database access. No Riverpod. No UI callbacks.
- No streams. Everything is `Future`.
- No "update chapter list" method — that is a repository concern built from
  `chapters()` plus the shared chapter writer (`docs/DATABASE.md` §3.13 rule 3).

### 2.1 Models

All three models live in `domain/sources/` and are Freezed value types:

```dart
class SeriesSummary {           // domain/sources/series_summary.dart
  final String key;             // the source's own series key
  final String title;
  final String? coverPath;      // only when the source can supply one loose
}

class SeriesDetails {           // domain/sources/series_details.dart
  final String key;
  final String title;
  final List<String> altTitles;
  final String? description;
  final String? author;
  final String? artist;
  final List<String> genres;
  final MangaStatus status;     // unknown|ongoing|completed|hiatus|cancelled
  final int? year;
  final String? coverPath;      // absolute local path, or null (see §4.1 covers)
}

class RemoteChapter {           // domain/sources/remote_chapter.dart
  final String key;             // the source's own chapter key
  final String name;            // full source label, before number parsing
  final String numberDisplay;   // '12.5', 'Oneshot', 'Extra 1'
  final double? number;         // parsed; null when unparseable
  final String? volume;
  final String? title;
  final String? lang;
  final int? pageCount;
  final DateTime? publishedAt;
}
```

`SeriesDetails` mirrors the snapshotted `manga` columns (`docs/DATABASE.md`
§3.1): the import service copies these fields into a `LibraryAddition` at
add-time and never re-reads the source for them. `RemoteChapter` mirrors
`ChapterDraft` field for field under source-side names. Page `pageIndex` must
be dense (`0..n-1`) — sparse indices corrupt "page 47 of 180" and progress
math, so an adapter either yields every page or fails loudly.

### 2.2 Errors

There is no shared exception hierarchy: each adapter defines typed exceptions
next to itself (`data/sources/local/local_exceptions.dart` for the local source)
and the import service translates them into user-facing outcomes. The local set:

| Exception | When |
|---|---|
| `LocalRootUnavailableException` | No root configured, or the root is not a readable directory |
| `LocalSeriesNotFoundException` | The series folder does not exist under the root |
| `LocalChapterNotFoundException` | The chapter key is not in the series' scan |
| `LocalPageAccessException` | A page URL is malformed or resolves outside the root |
| `LocalPageTooLargeException` | One page exceeds the 64 MiB loader cap |

Failure paths throw these typed exceptions — never raw `FileSystemException`s
leaking through the adapter boundary. Per-file damage (one corrupt archive,
one malformed `ComicInfo.xml`) is *not* an exception: the scan records a
`LocalProblem` (path + reason), logs it, and continues with the rest.

---

## 3. Politeness policy (host-enforced)

Non-negotiable for every *network* source, and enforced in
`core/networking/source_http_client.dart`. The local source (§4.1) makes no
network calls at all, so none of this applies to it:

| Rule | Value |
|---|---|
| Concurrent requests per host | ≤ 2 (scrapers), ≤ 4 (documented APIs) |
| Minimum spacing between requests to one host | 300ms (scrapers) |
| Retry | 2 attempts, exponential backoff 500ms → 2s, **jittered** |
| `429` handling | honour `Retry-After`; stop the queue for that host |
| `5xx` | retry once, then fail |
| Conditional requests | send `If-None-Match` / `If-Modified-Since` when cached |
| Identifiable UA | `MORI/<version> (+https://…/mori)` |
| Robots | no crawling of anything the user didn't request |
| Background polling | Updates only, largest interval that still feels fresh (default 6h) |

**Never** fetch all chapters of all library titles on launch. Updates is a scheduled,
throttled, resumable job that writes `manga_sources.latest_chapter_number` and stops.

### 3.1 Fetch cache

All GETs go through `source_fetch_cache` (`docs/DATABASE.md`):

| Content | TTL |
|---|---|
| Manga details page | 24h |
| Chapter list | 30min |
| Browse/search listing | 10min |
| Page list | 6h |
| Page image | LRU on disk, 2GB cap |

Bodies larger than 64KB are written to disk and referenced by path, not stored in the
DB blob.

---

## 4. Built-in sources

### 4.1 `local` — Local Files (MVP source #1)

The most important source, and the one that makes "local-first" true rather than
marketing. Implemented in `lib/data/sources/local/` behind the §2 contract;
import/refresh lives in `lib/data/local/local_library_service.dart`.

- **Configuration:** one root folder, stored in `settings` under the key
  `local.rootPath` (`docs/DATABASE.md` §3.10). Read-only: MORI never mutates the
  user's folders. If the key is unset, or the root is missing or unreadable,
  every operation throws `LocalRootUnavailableException` before touching
  anything else — a refresh with a dead root changes nothing (no link is marked
  unavailable, no chapter is touched).
- **Layout:**
  - A *series* is an immediate subfolder of the root. Series are listed in
    natural order (`core/utilities/natural_sort.dart`).
  - A *chapter* is a `.cbz`/`.zip` archive (extension matched
    case-insensitively), nested files included: the scan recurses through
    volume folders (`Series/Vol 1/Ch 1.cbz`). `.cbr` (RAR) is deferred —
    `unrar` licensing and shelling out to 7-Zip are both real costs for a small
    gain.
  - A non-root folder that *directly* contains images is one loose-image
    chapter: its whole subtree is its pages, and no nested chapters are read
    from inside it.
  - Chapter keys are relative to the series folder with `/` separators
    (`Vol 1/Ch 1.cbz`); `source_manga_key` is the series folder name.
  - Hidden folders (dot-prefixed) and system folders (`$RECYCLE.BIN`,
    `System Volume Information`, `@eaDir`) are skipped at every level.
    Symlinks and junctions are never followed.
- **Scanning** (`LocalScanner`) is synchronous filesystem work run off the UI
  path, yielding between series. Archives are read through the `archive`
  package's file-backed API (`InputFileStream` +
  `ZipDecoder().decodeStream(verify: true)`): only the end-of-central-directory
  and central directory are read to list a chapter; one entry decompresses on
  demand. A corrupt archive becomes a `LocalProblem` and the scan continues
  with the rest. Page candidates are image entries (`.jpg .jpeg .png .webp
  .gif .bmp`, case-insensitive) minus junk (`Thumbs.db`, `.DS_Store`,
  dotfiles) and any `__MACOSX` segment; order is natural sort
  (`2.jpg` < `10.jpg`) — never lexicographic.
- **`ignoredFiles`** counts every regular file the scan encounters but does not
  use (unsupported chapter file, non-cover loose file, …). Pure junk
  (`Thumbs.db`, `.DS_Store`, dotfiles, `__MACOSX` content) is filtered silently
  and not counted.
- **Chapter numbers** come from `parseChapterName`
  (`domain/value_objects/chapter_name_parser.dart`): `Ch. 7`, `Chapter 7`,
  `c007`, `#12` and bare `1.5` are recognised; the display falls back to the
  parsed number, then the cleaned source name, then `Oneshot`. `publishedAt`
  is the chapter file's last-modified time (UTC).
- **`ComicInfo.xml`** (series-level file, else the first chapter archive's; a
  chapter archive's own `ComicInfo.xml` overrides the chapter's title, number,
  volume and language) maps onto `SeriesDetails`: `Series` → alt title only
  when it differs from the folder name, `Summary` → description, `Writer` →
  author, `Penciller` → artist, `Genre` → genres (split on `,`), `Year` →
  year. Files over 1 MiB are ignored; malformed XML is ignored and logged —
  it never fails a scan. The `Manga` flag is read by nobody today; treating
  `Manga=1` series as a future setting is deliberate.
- **Covers:** a loose image in the series folder whose stem (case-insensitive)
  is `cover`, `coverart`, `folder` or `poster` wins; otherwise the first page
  of the first chapter. At add-time the cover bytes are copied to
  `covers/<mangaId>.<ext>` (`docs/DATABASE.md` §2) and attached; a cover that
  cannot be read is logged and the title is still added without one.
- **Page URLs:** loose pages are plain `file:` URIs. Archive pages use
  `mori-archive:<percent-encoded absolute archive path>!/<percent-encoded entry
  name>` — encoding both sides means a literal `!` or `/` in either part can
  never be mistaken for the separator. `LocalPageLoader` resolves the page,
  requires it to be inside the configured root *after* `resolveSymbolicLinks`
  (so `..` tricks, other drives and symlink escapes are rejected with
  `LocalPageAccessException`), caps one page at 64 MiB
  (`LocalPageTooLargeException`, checked against the central directory before
  decompression), and decompresses exactly one entry.
- **Import / refresh** (`LocalLibraryService`): adding snapshots metadata and
  the cover through the repositories; existing titles with the same
  normalised title are reported as `possibleDuplicateIds` (the add still
  proceeds) and a second add of the same series throws
  `LibraryEntryExistsException`. Refresh is single-flight, scans once up
  front, then per linked series: found on disk → upsert chapters and mark the
  link `ok`; folder gone while the root still scans → mark the link
  `unavailable`. Refresh never deletes chapters — a chapter that disappears
  from disk keeps its row, its id and its progress. `refreshInBackground()`
  (called unawaited at startup) is a no-op without a configured root and logs
  rather than throws on failure.
- **Implemented signatures (v0.9.0):** the Browse screen consumes the local
  source and import service directly; these are the exact entry points it uses.

  ```dart
  // lib/data/sources/local/local_source.dart
  class LocalSource implements SourceAdapter {
    Future<LocalScanResult> scan();
    Future<List<SeriesSummary>> listSeries();
    Future<SeriesDetails> details(String mangaKey);
    Future<List<RemoteChapter>> chapters(String mangaKey);
    Future<List<ReaderPage>> pages(String mangaKey, String chapterKey);
    Future<LocalCover?> readCover(String mangaKey);
  }

  final class LocalCover {
    const LocalCover({required this.bytes, required this.extension});
    final Uint8List bytes;
    final String extension; // lowercase, without a dot
  }

  // lib/data/sources/local/local_scan_result.dart
  final class LocalProblem {
    const LocalProblem({required this.path, required this.reason});
    final String path;
    final String reason;
  }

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
    final String key;
    final String absolutePath;
    final bool isArchive;
    final String name;
    final int pageCount;
    final DateTime? publishedAt;
    final RemoteChapter remote;
  }

  final class LocalSeriesScan {
    const LocalSeriesScan({
      required this.key,
      required this.folderPath,
      required this.details,
      required this.chapters,
    });
    final String key;
    final String folderPath;
    final SeriesDetails details;
    final List<LocalChapterScan> chapters;
  }

  final class LocalScanResult {
    const LocalScanResult({
      required this.series,
      required this.problems,
      required this.ignoredFiles,
    });
    final List<LocalSeriesScan> series;
    final List<LocalProblem> problems;
    final int ignoredFiles;
  }

  // lib/domain/repositories/settings_repository.dart
  const String settingsKeyLocalRoot = 'local.rootPath';

  abstract interface class SettingsRepository {
    Future<String?> get(String key);
    Future<void> set(String key, String value);
    Future<void> remove(String key);
    Stream<String?> watch(String key);
  }

  // lib/data/local/local_library_service.dart
  class LocalLibraryService {
    Future<AddSeriesResult> addSeries(
      String seriesKey, {
      LibraryStatus status = LibraryStatus.planToRead,
    });
    Future<LocalScanResult> scanForBrowse();
    Future<List<DuplicateHint>> findPossibleDuplicates(String seriesKey);
    Future<RefreshResult> refresh();
    Future<void> refreshInBackground();
  }
  ```

  `scanForBrowse()` is read-only and returns the same `LocalScanResult` as
  `LocalSource.scan()`. `findPossibleDuplicates()` is also read-only: it
  reports library titles with the same normalised title plus the display
  names of the sources each is linked to, and never links, merges or writes
  anything. `refresh()` remains the only Browse-adjacent operation that syncs
  linked series, and it is single-flight.
- **Browse UI notes (v0.9.0):** the grid reads `scanForBrowse()`, not
  `listSeries()`, because it needs chapter counts and the scan’s problem list.
  Linked-series badging comes from
  `LibraryRepository.watchLinkedKeys(sourceId) -> Stream<Set<String>>` (the
  already-linked `sourceMangaKey`s for a source, reactive; empty before any
  add, updated on unlink, other sources ignored). Duplicate advice is the
  Freezed `DuplicateHint { String mangaId, String title, List<String>
  sourceNames }` from `findPossibleDuplicates()`. Covers in the grid load
  lazily per built card through `SeriesCoverLoader` (100-entry LRU, 300px
  decode width, archive reads off the UI isolate), falling back to a tinted
  initial when a series has no readable cover. The add sheet runs the import
  before it closes (`AddSeriesSheet.onConfirm`): success and
  already-in-library close it, any other failure logs, shows the generic
  error SnackBar and leaves the sheet open for a retry; the import itself is
  single-flight per series.
- **Identity limitation (accepted):** keys are folder/file names, so renaming
  a series folder or chapter file looks exactly like a removal plus an
  addition — the old chapters stay in the library, marked unavailable only
  when the whole series folder vanishes.
- No network, no rate limits, no Cloudflare. It is the source the reader is developed
  against, and it must keep working offline forever.

### 4.2 `mangadex` — MangaDex (MVP source #2)

The only network source in the MVP, chosen because it has a documented public API
rather than HTML to scrape.

- `https://api.mangadex.org` — popular, search, manga, chapter feeds.
- `https://uploads.mangadex.org/covers/{mangaId}/{file}` for covers.
- Pages via `/at-home/server/{chapterId}` → base URL + hash + filenames.
- Global rate limit is low (single-digit requests/second). Set
  `maxConcurrent: 2`, `minRequestSpacing: 250ms`, and cache aggressively.
- Requires **manual** image server host selection is not a thing — use the response.
- Language filtering maps directly onto the `translatedLanguage` filter.
- Attribution: show "MangaDex" on every details page and a link out. Non-optional.

### 4.3 Explicitly out of scope for MVP

Aggregator scrapers. They are the reason people want this app and the reason the
project can die. When they arrive, they arrive as:

- **user-installed**, not bundled,
- **JS extensions** (§6), not compiled into MORI,
- outside the advertised feature set.

---

## 5. Registry and lifecycle

```dart
class SourceRegistry {
  List<SourceDescriptor> get installed;
  SourceAdapter? adapterFor(String sourceId);
  Future<void> refresh();      // rescan builtins + installed extensions
}
```

Rules:

- Builtin adapters are constructed once at bootstrap and cached.
- `refresh()` never mutates library data. Installing a source is inert.
- **Uninstalling a source** runs: mark `sources.enabled = 0` → mark dependent
  `manga_sources.status = 'unavailable'` → **stop**. No cascading deletes on `manga`,
  `chapters`, `chapter_state`, or `bookmarks`.
- Deleting a source's *cached data* (covers, page lists) is a separate, explicit,
  user-initiated action in Settings → Data Management.

A "Test source" button in Settings → Sources calls `listSeries()` and reports
latency, result count, and the exact exception on failure — that is how a solo
maintainer finds which adapter broke without telemetry.

---

## 6. Extensions (post-MVP design target)

Do not build this now. Do design the seams so it fits.

- **Runtime:** QuickJS via `flutter_qjs`. Precedent: Mangayomi (Apache-2.0, Flutter).
  JS is the only runtime that is (a) embeddable in-process, (b) sandboxable, and
  (c) something source authors will actually write.
- **Not** APKs. Not a JVM. Not "Mihon-compatible."
- **Network broker, not raw network.** Extension JS never gets a socket. It calls
  `fetch(url, init)`, which the host proxies so it can enforce §3, attribute traffic,
  and cache. This is the single most important security decision in the extension
  design: rate limiting and robots hygiene stay enforceable even for untrusted code.
- **Capability manifest:** `{ id, name, version, lang, hosts: [...], js: "index.js" }`.
  Requests to hosts outside the allowlist are rejected.
- **No filesystem, no shell, no clipboard, no child processes.** Wall-clock budget per
  call (e.g. 15s) and a memory cap.
- Extensions are **unsigned-by-default** and the UI must say so plainly. A marketplace
  with review is a separate product decision.

---

## 7. Testing

Every adapter must satisfy the §2 contract, exercised offline against real
files (`test/support/local_fixture.dart` builds temporary roots with real CBZ
archives — no test touches the network):

1. `listSeries()` returns one summary per series, non-empty `key` and `title`.
2. `details(key)` on an item from (1) returns a matching `key`.
3. `chapters()` are in natural order and have unique `key`s.
4. `pages()` indices are dense `0..n-1` and URLs are absolute (local: `file:` /
   `mori-archive:` per §4.1).
5. Page bytes load through the source's own loader; anything outside the
   configured root and anything over the size cap is rejected.
6. Every failure path throws a typed adapter exception (§2.2) — never a raw
   `FileSystemException` or `TypeError` leaking across the boundary. Per-file
   damage (corrupt archive, malformed `ComicInfo.xml`) is a recorded problem,
   not an exception, and never fails the whole scan.

Plus **fixture tests**: `ComicInfo.xml` samples and layout trees under a temp
root, parsed offline. When the local layout rules change, the fixture test
tells you exactly which case broke, with no network and no flakiness.

---

## 8. Attribution and licensing

- Every adapter declares `descriptor.displayName` and it is shown in the UI wherever
  its data appears.
- `THIRD_PARTY_NOTICES.md` carries Apache-2.0 notices for any work we borrow ideas or
  fixtures from.
- We do not describe MORI as compatible with any other reader's extension format.
