# MORI — Source System

> **Status:** v0.1 · normative · December 2026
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
5. **Normalise at the boundary.** No source-specific type crosses into `domain/`.

---

## 2. The contract

```dart
// data/sources/contracts/source_adapter.dart

abstract interface class SourceAdapter {
  SourceDescriptor get descriptor;

  /// Popular / trending listing. Throw [UnsupportedCapability] if not supported.
  Future<MangaPage> popular({int page = 1});

  /// Latest releases across the source.
  Future<MangaPage> latest({int page = 1});

  Future<MangaPage> search({
    required String query,
    int page = 1,
    FilterState filters = const FilterState.empty(),
  });

  /// Optional. Sources with no filters return [FilterState.empty] from [filters].
  List<SourceFilter> get filters;

  Future<SourceManga> mangaDetails(SourceMangaRef ref);

  Future<List<SourceChapter>> chapters(SourceMangaRef ref);

  /// Must return absolute URLs plus any required request headers.
  Future<List<SourcePage>> pages(SourceChapterRef ref);

  Future<void> close();
}
```

Deliberately **not** part of the contract:

- No database access. No Riverpod. No UI callbacks.
- No `Observable`/streams. Everything is `Future`.
- No "update chapter list" method — that is a repository concern built from
  `chapters()` plus comparison against stored rows.

### 2.1 Descriptor

```dart
class SourceDescriptor {
  final String id;            // 'local', 'mangadex', 'js:example.org'
  final String displayName;
  final String version;       // semver of the adapter itself
  final String lang;          // BCP-47 or 'all'
  final SourceKind kind;      // builtin | local | extension

  final bool supportsLatest;
  final bool supportsSearch;
  final bool supportsFilters;

  /// True when pages need a cookie/Referer that only a browser context provides.
  final bool requiresWebView;

  /// Politeness knobs, enforced by the host HTTP client, not the adapter.
  final Duration minRequestSpacing;
  final int maxConcurrent;
}
```

The **host** enforces `minRequestSpacing` and `maxConcurrent`. An adapter that ignores
them cannot cause a flood.

### 2.2 Models

```dart
class SourceMangaRef  { final String sourceId; final String key; }
class SourceChapterRef { final String sourceId; final String mangaKey; final String key; }

class SourceManga {
  final String key;
  final String title;
  final List<String> altTitles;
  final String url;
  final String? thumbnailUrl;
  final String? description;
  final String? author;
  final String? artist;
  final List<String> genres;
  final PublicationStatus status;   // unknown|ongoing|completed|hiatus|cancelled
  final int? year;
}

class SourceChapter {
  final String key;
  final String name;            // as displayed by the source
  final double? number;         // parsed; null when unparseable
  final String? volume;
  final String? url;
  final DateTime? publishedAt;
  final String? scanlator;
  final String? lang;
}

class SourcePage {
  final int index;              // 0-based, must be dense and ascending
  final String url;             // absolute
  final Map<String, String> headers;  // Referer, User-Agent, Cookie
}

class MangaPage {
  final List<SourceManga> items;
  final bool hasNextPage;
}
```

**`SourcePage.headers` is not optional polish.** A large share of sources reject
hotlinked images without a matching `Referer`. Dropping the header map means those
sources render blank pages and look like a reader bug.

`index` must be dense (`0..n-1`). If a source omits a page, the adapter inserts a
placeholder or fails loudly — sparse indices corrupt "page 47 of 180" and progress math.

### 2.3 Filters

```dart
sealed class SourceFilter {
  final String id; final String name;
}
class FilterCheck   extends SourceFilter { final bool value; }
class FilterTri     extends SourceFilter { final int state; } // 0=ignore,1=include,2=exclude
class FilterSelect  extends SourceFilter { final List<FilterOption> options; final int selected; }
class FilterText    extends SourceFilter { final String value; }
class FilterGroup   extends SourceFilter { final List<SourceFilter> children; }
class FilterSort    extends SourceFilter { final Set<String> options; final int index; }
```

`FilterState` is an immutable map of `id → value`. It is serialisable so a browse query
can round-trip through the router.

### 2.4 Errors

```dart
sealed class SourceException implements Exception {
  final String sourceId;
  final String? message;
}

class SourceNetworkException    extends SourceException { final bool retryable; }
class SourceRateLimitException  extends SourceException { final Duration retryAfter; }
class SourceNotFoundException   extends SourceException {}
class SourceParseException      extends SourceException { final String? hint; final String? snippet; }
class SourceBlockedException    extends SourceException { final ChallengeKind kind; } // cloudflare|captcha|login
class SourceAuthRequiredException extends SourceException {}
class UnsupportedCapability     extends SourceException { final String capability; }
class SourceDisabledException   extends SourceException {}
```

The UI maps these to four user-facing outcomes only:

| Exception | UI |
|---|---|
| `SourceNetworkException`, `SourceRateLimitException` | "Can't reach {source}. Retrying…" + manual retry |
| `SourceBlockedException`, `SourceAuthRequiredException` | "This source needs a browser session." + open webview |
| `SourceNotFoundException` | "Not found on this source." |
| `SourceParseException` | "This source changed and needs an update." + report link |

`SourceParseException` should always carry the offending selector or a short body
snippet — that is the difference between a fixable report and a useless one.

---

## 3. Politeness policy (host-enforced)

Non-negotiable, and enforced in `core/networking/source_http_client.dart`:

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
marketing.

- Watches one or more user-chosen folders (read-only; MORI never mutates them).
- **Folder layout, in priority order:**
  1. `Series/Chapter 01.cbz` — folder = manga, archive = chapter (recommended)
  2. `Series/Vol 01/Ch 01.zip` — nested volume folders
- Archive formats: `.cbz`, `.zip` (MVP). `.cbr` (RAR) is deferred — `unrar` licensing
  and shelling out to 7-Zip are both real costs for a small gain.
- Page order: natural sort of archive entries (`2.jpg` < `10.jpg`). Implement natural
  sort once, in `core/utilities/natural_sort.dart`, and test it — lexicographic sort is
  the #1 bug in every local reader.
- Cover: `cover.jpg` alongside the archive, else first page of the first chapter,
  cached to disk.
- Dimensions: read from the archive entry header where cheap, else decode once on first
  open and persist into `pages`.
- Identity: `source_manga_key` = folder name; `source_chapter_key` = archive filename.
  Renames therefore look like a new title — acceptable for MVP, documented.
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

A "Test source" button in Settings → Sources calls `popular(page: 1)` and reports
latency, result count, and the exact exception on failure. Adapter version and
`SourceParseException` counts surface there — that is how a solo maintainer finds
which adapter broke without telemetry.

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

Every adapter must pass one shared contract suite
(`test/unit/sources/adapter_contract_test.dart`):

1. `popular()` returns ≥1 item with non-empty `key` and `title`.
2. `search()` respects pagination and never returns duplicates within a page.
3. `mangaDetails()` on an item from (1) returns a matching `key`.
4. `chapters()` are sorted and have unique `key`s.
5. `pages()` indices are dense `0..n-1`.
6. `pages()` URLs are absolute; headers include a `Referer` when the source needs one.
7. Every failure path throws a `SourceException` subtype — never a raw `DioException`
   or `TypeError`.

Plus **fixture tests**: save real HTML into `test/fixtures/<source>/` and parse it
offline. When a source changes, the fixture test tells you exactly which selector
broke, with no network and no flakiness.

`FakeSourceAdapter` (in-memory, 3 manga × 5 chapters × 8 pages) backs widget and
reader tests so no test ever touches the network.

---

## 8. Attribution and licensing

- Every adapter declares `descriptor.displayName` and it is shown in the UI wherever
  its data appears.
- `THIRD_PARTY_NOTICES.md` carries Apache-2.0 notices for any work we borrow ideas or
  fixtures from.
- We do not describe MORI as compatible with any other reader's extension format.
