# MORI — Database

> **Status:** v0.1 · normative · December 2026
> Engine: SQLite via Drift. Schema version starts at `1`.

The database is the only thing that cannot be rebuilt from the network. Sources come and
go; this file is the user's property. Treat every decision here as permanent.

---

## 1. Rules

1. **MORI ids are UUIDv7 text.** Every row has a stable internal id. Remote ids are
   never primary keys. Ids are opaque keys: only the millisecond prefix orders them, so
   two ids generated inside one millisecond have no defined relative order.
2. **Remote data is snapshotted, not referenced.** Title, description, author, genres
   and cover are copied into `manga` when the user adds it. If the source dies, the
   library still renders.
3. **Cascades follow ownership.** Deleting a `manga` cascades its chapters. Deleting a
   `source` is RESTRICTed — sources are disabled (`enabled = 0`) or marked unavailable,
    never deleted. Deleting a `manga_sources` row (unlinking a source from a title)
    cascades that source's chapters, progress and bookmarks. This is user-initiated
    and the UI must confirm it.
4. **No destructive migrations, ever.** A migration that drops user data is rejected in
   review. Add, backfill, deprecate, drop later.
5. **All writes are in transactions.** Progress writes are batched and debounced.

---

## 2. Connection settings

**Database location:** `%LOCALAPPDATA%\MORI\mori.sqlite`. The folder name is the code
constant `kDataFolderName` in `lib/core/database/connection.dart`; nothing else hardcodes
it. `resolveDataDirectory()` creates the folder if missing and is passed to drift as
`DriftNativeOptions.databasePath`. MORI does not use drift_flutter's default Documents
folder.

**Fallback:** if `LOCALAPPDATA` is missing or empty (stripped/portable environments, CI)
or on a non-Windows platform, the data root falls back to
`getApplicationSupportDirectory()`. Everything below is relative to that root either way.

**Data root layout.** `DataPaths` (`lib/core/database/connection.dart`) is the single
source for every path. Nothing else may hardcode a folder name under the root:

| Path | Purpose |
|---|---|
| `<root>/mori.sqlite` | The library database (`DataPaths.databaseFile`) |
| `<root>/backups/` | Pre-migration copies (`pre-migration-v<from>.db`) |
| `<root>/cache/http/` | Disk-backed source response bodies (`FetchCacheRepository`) |
| `<root>/covers/` | Cover files snapshotted at add-time, named `<mangaId>.<ext>` (`DataPaths.covers`) |
| `<root>/logs/` | Rotating local logs (`mori-YYYY-MM-DD.log`, 7-day retention) |

The logger used to write under the Roaming app-support directory. Those old files are
deliberately left in place — nothing moves or deletes them — and new logs are written
under `<root>/logs`.

Connection-level PRAGMAs run in the `DriftNativeOptions.setup` callback
(`applyConnectionPragmas` in `lib/core/database/connection.dart`), before Drift opens
the database and before migrations:

```sql
PRAGMA journal_mode = WAL;
PRAGMA synchronous = NORMAL;   -- WAL + NORMAL is the correct pairing
PRAGMA busy_timeout = 5000;
PRAGMA temp_store = MEMORY;
```

`foreign_keys` is applied in Drift's `beforeOpen` (after migrations), which is Drift's
documented pattern:

```sql
PRAGMA foreign_keys = ON;      -- Drift does not enable this by default
```

`foreign_keys = ON` is easy to forget and silently disables every `ON DELETE CASCADE`
below. Assert it in a startup test.

Two windows on one file risk stale in-memory state and conflicting file swaps during
restore (SQLite WAL itself tolerates multiple processes on local disk). **Single-instance
enforcement stays a hard requirement** — a named mutex or localhost port lock at
bootstrap, before the database opens.

---

## 3. Tables

### 3.1 `manga` — the user's canonical title

```sql
CREATE TABLE manga (
  id             TEXT PRIMARY KEY,           -- uuidv7
  title          TEXT NOT NULL,              -- snapshot at add-time
  alt_titles     TEXT NOT NULL DEFAULT '[]', -- json array
  description    TEXT,
  author         TEXT,
  artist         TEXT,
  genres         TEXT NOT NULL DEFAULT '[]', -- json array
  status         TEXT NOT NULL DEFAULT 'unknown',
                                             -- unknown|ongoing|completed|hiatus|cancelled
  year           INTEGER,
  cover_path     TEXT,                       -- local file, downloaded at add-time
  cover_url      TEXT,                       -- remote fallback only
  cover_color    INTEGER,                    -- dominant ARGB for placeholder tint
  created_at     INTEGER NOT NULL,           -- epoch millis, UTC
  updated_at     INTEGER NOT NULL,
  CHECK (status IN ('unknown', 'ongoing', 'completed', 'hiatus', 'cancelled')),
  CHECK (json_valid(alt_titles)),
  CHECK (json_valid(genres))
);
```

`cover_path` is populated at add-time, not lazily. If covers are hotlinked the library
blanks out the day a source 404s — which is exactly the failure this table exists to
prevent.

### 3.2 `sources` — installed adapters

```sql
CREATE TABLE sources (
  id            TEXT PRIMARY KEY,            -- 'local', 'mangadex', 'js:example.org'
  display_name  TEXT NOT NULL,
  version       TEXT NOT NULL,
  kind          TEXT NOT NULL,               -- builtin|local|extension
  lang          TEXT NOT NULL DEFAULT 'all',
  enabled       BOOLEAN NOT NULL DEFAULT 1,  -- 1=true, 0=false
  config        TEXT NOT NULL DEFAULT '{}',  -- json, adapter-owned
  installed_at  INTEGER NOT NULL,
  updated_at    INTEGER NOT NULL,
  CHECK (kind IN ('builtin', 'local', 'extension')),
  CHECK (json_valid(config)),
  CHECK (enabled IN (0, 1))
);
```

`enabled = 0` **never** cascades. It only hides the source from Browse.

An install/update upserts metadata only: `display_name`, `version`, `kind`, `lang`,
`config` and `updated_at`. It never rewrites `enabled` or `installed_at`, so updating an
adapter cannot silently re-enable a source the user switched off.

### 3.3 `manga_sources` — one series, N source records

```sql
CREATE TABLE manga_sources (
  id                     TEXT PRIMARY KEY,
  manga_id               TEXT NOT NULL REFERENCES manga(id) ON DELETE CASCADE,
  source_id              TEXT NOT NULL REFERENCES sources(id) ON DELETE RESTRICT,
  source_manga_key       TEXT NOT NULL,
  source_url             TEXT,
  source_title           TEXT,               -- title as the source spells it
  latest_chapter_number  REAL,               -- for Updates detection
  chapter_count          INTEGER,
  status                 TEXT NOT NULL DEFAULT 'ok',
                                             -- ok|stale|unavailable
  last_synced_at         INTEGER,
  UNIQUE (source_id, source_manga_key),
  CHECK (status IN ('ok', 'stale', 'unavailable'))
);
```

`chapters` hangs off `manga_sources`, not `manga`. One series on three sources has three
different chapter lists, numbering schemes, and page counts; flattening them onto
`manga` is unrecoverable.

Every chapter write refreshes `chapter_count` (all rows, including chapters retained
after disappearing upstream), `latest_chapter_number` (maximum parsed number) and
`last_synced_at`. The counts describe what the library holds, not just the latest fetch.

Deleting a `source` is restricted (`ON DELETE RESTRICT`) — sources are disabled
(`enabled = 0`) or marked unavailable, never deleted. This enforces rule 3: removing a
source never deletes library data.

### 3.4 `chapters`

```sql
CREATE TABLE chapters (
  id                  TEXT PRIMARY KEY,
  manga_source_id     TEXT NOT NULL REFERENCES manga_sources(id) ON DELETE CASCADE,
  source_chapter_key  TEXT NOT NULL,
  number              REAL,                  -- parsed; null if unparseable
  number_display      TEXT NOT NULL,         -- '12.5', 'Oneshot', 'Extra 1'
  title               TEXT,
  volume              TEXT,
  lang                TEXT,
  page_count          INTEGER,
  published_at        INTEGER,
  fetched_at          INTEGER NOT NULL,
  UNIQUE (manga_source_id, source_chapter_key)
);
```

Keep both `number` and `number_display`. Sorting needs a number; display needs the
original. Trying to derive display from number loses "Chapter 12.5 Extra" forever.

### 3.5 `pages` — dimension cache

```sql
CREATE TABLE pages (
  chapter_id  TEXT NOT NULL REFERENCES chapters(id) ON DELETE CASCADE,
  page_index  INTEGER NOT NULL,
  url         TEXT NOT NULL,
  headers     TEXT NOT NULL DEFAULT '{}',    -- json; Referer etc.
  width       INTEGER,
  height      INTEGER,
  byte_size   INTEGER,
  fetched_at  INTEGER,
  PRIMARY KEY (chapter_id, page_index),
  CHECK (json_valid(headers))
);
```

Rows are written only after a chapter has been opened. `width`/`height` fill in on
first load and are what make double-page spread layout possible without a layout jump.
A source that reorders pages must bump `chapters.fetched_at`, which invalidates these.
`pages.url` may be short-lived (sources hand out time-limited URLs); treat it as valid
only while `fetched_at` is recent. On 401/403/expiry the reader asks the repository to
re-resolve — the reader never imports a source.

A re-resolve merges by `(chapter_id, page_index)` rather than deleting the list. When the
URL at an index is unchanged, the stored `width`/`height`/`byte_size` survive; when the
URL changes, those values describe the old image and are cleared. `setPageDimensions`
records a measurement after the image loads and rejects non-positive values.

**Freshness** is decided by the pure `pageCacheStatus` function
(`lib/domain/value_objects/page_cache_status.dart`), exposed as
`ChapterRepository.pageCacheStatus(chapterId)`:

- no rows → `missing`;
- a known `chapters.page_count` that disagrees with the row count → `stale`;
- `chapters.fetched_at` newer than the oldest `pages.fetched_at` → `stale`;
- a `local` source never ages out (its URLs are file paths, not expiring links); the count
  and fetched-at rules still apply;
- otherwise `now - oldest fetched_at >= ttl` → `stale`, and `fresh` before that.

The TTL comes from `sources.config.pageUrlTtlMinutes`, a positive whole number of minutes,
defaulting to **15 minutes**. A missing, non-numeric, non-positive or fractional value,
and invalid config JSON, all fall back to 15. A page without `fetched_at` is ignored when
finding the oldest; stored rows always have one because `replacePages` stamps it.

### 3.6 `library_entries` — one per manga, not per source

```sql
CREATE TABLE library_entries (
  manga_id         TEXT PRIMARY KEY REFERENCES manga(id) ON DELETE CASCADE,
  status           TEXT NOT NULL DEFAULT 'plan_to_read',
                   -- reading|completed|on_hold|plan_to_read|dropped
  is_favorite      BOOLEAN NOT NULL DEFAULT 0,  -- 1=true, 0=false
  sort_order       INTEGER,                  -- manual ordering; null = auto
  notes            TEXT,
  added_at         INTEGER NOT NULL,
  last_read_at     INTEGER,
  CHECK (status IN ('reading', 'completed', 'on_hold', 'plan_to_read', 'dropped')),
  CHECK (is_favorite IN (0, 1))
);
```

**The library is a set of titles, not a set of source entries.** A user who follows one
series on two sources has one library card. This is the schema expression of rule 3 in
`SOURCES.md`.

`last_read_at` is written in the same transaction as chapter progress, resolved through
`chapters` → `manga_sources` → `manga`. There is no separate `recordRead` call that can
lag behind or be forgotten.

### 3.7 `chapter_state` — progress and read status

```sql
CREATE TABLE chapter_state (
  chapter_id         TEXT PRIMARY KEY REFERENCES chapters(id) ON DELETE CASCADE,
  is_read            BOOLEAN NOT NULL DEFAULT 0,  -- 1=true, 0=false
  last_page_index    INTEGER,
  progress_fraction  REAL,                   -- 0.0–1.0 within the chapter
  updated_at         INTEGER NOT NULL,
  CHECK (progress_fraction IS NULL OR (progress_fraction >= 0.0 AND progress_fraction <= 1.0)),
  CHECK (is_read IN (0, 1))
);
```

- One row per chapter, created on first open. Absence = unread.
- `progress_fraction` is **relative**, never a pixel offset. Vertical readers restore
  `(page_index, fraction)`, which survives window resizes.
- `is_read` is set when the reader reaches the last page or the user marks the chapter
  read. "In progress" = row exists, `is_read = 0`, `progress > 0`. No row = unread.
- Read state is **sticky**: progress writes OR the new flag with the stored one, so a
  debounced write racing a "mark read" cannot unread the chapter. `setRead(false)`
  deletes the row, which is the only way back to unread.
- Writes are debounced (~500ms) and flushed on chapter close and on window close.

### 3.8 History is a view, not a table

```sql
CREATE VIEW reading_history AS
SELECT  cs.chapter_id,
        c.manga_source_id,
        ms.manga_id,
        cs.last_page_index,
        cs.progress_fraction,
        cs.is_read,
        cs.updated_at AS read_at
FROM chapter_state cs
JOIN chapters c       ON c.id = cs.chapter_id
JOIN manga_sources ms ON ms.id = c.manga_source_id;
```

A parallel `reading_history` table would need to be written in lockstep with
`chapter_state` and would drift. Order by `read_at DESC` for the History screen. If a
true multi-entry timeline is ever wanted, add an append-only `history_events` table then
— not now.

Drift generates the view with an explicit column list and aliases the source column, so
the real `sqlite_master` SQL ends with `"t0"."updated_at" AS "read_at"` and
`PRAGMA table_info('reading_history')` reports `read_at`, never `updated_at`.

### 3.9 `bookmarks`

```sql
CREATE TABLE bookmarks (
  id               TEXT PRIMARY KEY,
  chapter_id       TEXT NOT NULL REFERENCES chapters(id) ON DELETE CASCADE,
  page_index       INTEGER NOT NULL CHECK (page_index >= 0),
  note             TEXT,
  thumbnail_path   TEXT,                     -- optional local thumb
  created_at       INTEGER NOT NULL
);
```

Bookmarks for a title are found by joining `chapters` → `manga_sources`. The `manga_id`
is intentionally not stored to avoid denormalization inconsistency.

### 3.10 `settings` — typed key/value

```sql
CREATE TABLE settings (
  key         TEXT PRIMARY KEY,
  value       TEXT NOT NULL,
  updated_at  INTEGER NOT NULL
);
```

Keep it a string map at the storage layer; expose typed Dart accessors
(`SettingsRepository`, `lib/domain/repositories/settings_repository.dart`). Window geometry
lives here too (`window.x`, `window.y`, `window.w`, `window.h`, `window.maximized`,
`sidebar.collapsed`) — and it must be validated against connected monitors on restore or
the window opens off-screen.

Known keys beyond window geometry:

| Key | Meaning |
|---|---|
| `local.rootPath` | Absolute path of the one Local Files root folder (`settingsKeyLocalRoot`); absent = local source not configured (`docs/SOURCES.md` §4.1) |

Writes are a single transaction: `set` upserts on the primary key and stamps
`updated_at` from the injected clock; `remove` deletes the row. No cache — every
read is a query, so a mid-session root change is picked up by the next scan.

### 3.11 `source_fetch_cache`

```sql
CREATE TABLE source_fetch_cache (
  cache_key      TEXT PRIMARY KEY,           -- sha256(source_id + delimiter + method + delimiter + url + delimiter + body)
  source_id      TEXT NOT NULL,
  url            TEXT NOT NULL,
  status_code    INTEGER NOT NULL,
  etag           TEXT,
  last_modified  TEXT,
  content_type   TEXT,
  body_path      TEXT,                       -- file under cache/http/ for bodies > 64KB
  body_inline    TEXT,                       -- inline for small bodies
  fetched_at     INTEGER NOT NULL,
  expires_at     INTEGER
);
```

`cache_key` is supplied by the caller. The cache layer never hashes, so the key format
(for example `sha256(source_id + delimiter + method + delimiter + url + delimiter + body)`)
is defined when the source adapter layer is built; the repository only requires a plain
file name stem and rejects separators, `..` and drive colons.

**Storage.** A body of at most 64 KiB that decodes as UTF-8 goes into `body_inline`.
Everything else is written to `<data root>/cache/http/<cache_key>.bin` and only the file
name is stored in `body_path`. The file is written before the row; a failed row write
deletes the new file, and a replaced file is deleted after the row commits.

**Sweep** (`sweep(maxBytes = 256 MiB, orphanGrace = 10 minutes)`) runs four passes in
this order:

1. delete rows with `expires_at < now`, with their files;
2. delete `.bin` files in the cache directory that no row references **and** whose
   modified time is at least `orphanGrace` old. A body is written before its row, so the
   grace stops a sweep that runs at the same moment from deleting a file that is about to
   be referenced;
3. delete rows whose `body_path` file is missing;
4. if the referenced files still exceed `maxBytes`, evict the oldest rows by `fetched_at`
   (with their files) until the total is at or under the cap.

**Safety.** `body_path` is untrusted. Only a plain `.bin` file name is ever joined to the
cache directory. A value containing a path separator, `..` or a drive colon is dangling:
it is never read or followed, and only its row is deleted. Files that do not end in
`.bin` are never deleted.

### 3.12 `app_meta`

```sql
CREATE TABLE app_meta (
  key    TEXT PRIMARY KEY,
  value  TEXT NOT NULL
);
```

Keys: `install_id`, `first_run_at`, `last_backup_at`,
`last_update_check_at`.

### 3.13 Repository (DAO) rules

The repository layer (`lib/data/repositories/`) is the only writer. These are invariants,
not suggestions; the tests under `test/data/repositories/` assert them.

1. **One transaction per user action.** `add`, `linkSource`, `upsertChapters`,
   `saveProgress`, `setRead`, `replacePages`, `unlinkSource`, `reorder`, `merge`,
   `setLinkStatus`, `setCoverPath`, `ensureBuiltinSources`, `BookmarkRepository.add`
   and every fetch-cache write and sweep pass each open one transaction. Partial rows
   are never observable.
   The shared chapter writer runs inside the caller's transaction, so the title, source
   record, chapters, stats and library entry commit or roll back together.
2. **Source metadata upserts never touch `enabled` or `installed_at`.** Reinstalling or
   updating an adapter rewrites `display_name`, `version`, `kind`, `lang`, `config` and
   `updated_at` only. A source the user disabled stays disabled and the original install
   time survives. `ensureBuiltinSources()` is therefore safe at every startup.
3. **Chapter writes go through one helper** (`lib/data/chapter_writer.dart`). It upserts
   by `(manga_source_id, source_chapter_key)`, keeps the existing id, rejects duplicate
   keys before writing, never deletes chapters missing from the incoming list, and
   refreshes `chapter_count`, `latest_chapter_number` and `last_synced_at` afterwards.
   Existing rows whose metadata already matches the source are skipped and counted as
   unchanged, and a successful sync resets the link's `status` to `'ok'`. `add`,
   `linkSource` and `upsertChapters` all call it, so they cannot diverge.
4. **Read state is sticky.** `saveProgress` ORs `is_read` with the stored value, so a
   debounced write cannot unread a chapter. `setRead(false)` is the only way to clear it
   and deletes the `chapter_state` row. `saveProgress` and `setRead(true)` stamp the
   owning `library_entries.last_read_at` in the same transaction (chapter → manga_source
   → manga); `recordRead` does not exist.
5. **Page re-resolves merge by index.** `replacePages` upserts by
   `(chapter_id, page_index)` and removes indexes no longer present. If the URL at an
   index is unchanged, stored `width`/`height`/`byte_size` survive; if the URL changes,
   the dimensions describe the old image and are cleared. `setPageDimensions` validates
   positive values and throws for a missing page.
6. **Linking is idempotent and conflict-aware.** The natural key of a source record is
   `(source_id, source_manga_key)`, enforced by `UNIQUE`; `manga_id` is not part of it.
   `linkSource` returns the existing `manga_sources` row when that key is already linked
   to the same title. A key owned by another title throws `LibraryEntryExistsException`
   carrying that title's id. It never creates a second library card.
7. **Duplicate detection is title-only; merging is fill-nulls-only and user-confirmed.**
   `findDuplicateGroups` groups on `normalizeTitle`, which folds case and turns
   punctuation and whitespace runs into single spaces while keeping diacritics, and
   reports `authorsDiffer` instead of hiding a match. `merge` moves source records, unions
   alt titles (plus the duplicate's own title when it differs), and fills the kept title's
   gaps from the duplicate. A value is **missing** when it is `null`, a blank or
   whitespace-only string, an empty genre list, an `unknown` status, or (for a cover) both
   `cover_path` and `cover_url` are blank: `description`, `author`, `artist`, `year`,
   `genres` and `status` are filled field by field, while the cover is adopted as one unit
   (`cover_path`, `cover_url` and `cover_color` together) or not at all. Existing values
   are never overwritten, and `title`/`created_at` always stay the kept title's. The UI
   prompts before every merge because it is destructive. Library entries combine as
   favourite OR, kept notes followed by the duplicate's after a blank line when different,
   earliest `added_at`, latest `last_read_at`, and the kept card's shelf and `sort_order`.
8. **File cleanup is best effort and reference-checked.** Removing a title or merging a
   duplicate deletes a local cover only after the database write commits and only when no
   other title references that path. A missing, locked or permission-denied file is
   ignored; it never fails the database operation.
9. **Ids are assigned by the repository.** `IdGenerator` and `Clock` are injected; no
   repository calls `DateTime.now()` or generates an id inline. A test generator that
   repeats an id must roll the whole transaction back, including `manga_fts`.
10. **Deletes cascade, and the UI must confirm.** `remove` deletes the `manga` row and
   cascades through `manga_sources`, `chapters`, `pages`, `chapter_state`, `bookmarks` and
   `library_entries`. `unlinkSource` deletes one `manga_sources` row and cascades that
   link's chapters, pages, progress and bookmarks, but leaves the `manga` row, the library
   entry and every other link of the title untouched; removing the last link leaves a
   title with nothing to read, so the UI should offer `remove()`. Progress and bookmarks
   are not recoverable, so every such action needs explicit user confirmation before the
   call is made.
11. **Search input is escaped, never passed to `MATCH` raw.** `buildFtsMatchQuery`
   (`lib/data/fts_query.dart`) splits the search box on whitespace, drops empty and
   control-only tokens, skips tokens with no letter, digit or combining mark, doubles
   every double quote, wraps each token in double quotes, adds a `*` prefix to the last
   token only and joins with a single space (FTS5 implicit AND). No token left returns
   `null`, and `search` then returns an empty list without querying. Otherwise it runs
   `SELECT manga_fts.manga_id FROM manga_fts JOIN library_entries ON
   library_entries.manga_id = manga_fts.manga_id WHERE manga_fts MATCH ? ORDER BY rank
   LIMIT ?` with bound parameters. The library join is inside the FTS query on purpose:
   limiting first and filtering afterwards would count hits that are not library cards,
   so `limit` would return fewer cards than asked for. Titles without a library entry
   are never returned.
12. **Library sorts and manual order are repository concerns.** `watchLibrary` takes a
   `LibrarySort`: `title` orders by `normalizeTitle(title)` then id in Dart, `recentlyAdded`
   is `added_at DESC` then id, `recentlyRead` is `last_read_at DESC NULLS LAST` then
   `added_at DESC` then id, and `manual` is `sort_order ASC NULLS LAST` then
   `added_at DESC` then id. `reorder` rewrites `sort_order` to 0..n-1 in one transaction
   and throws `EntityNotFoundException`, writing nothing, when any id has no library
   entry. Ids **not** in the list keep their previous `sort_order`: they are neither reset
   to `NULL` nor renumbered, so the UI should pass the full visible order to keep the
   positions dense.
13. **Bookmarks are unique per `(chapter_id, page_index)` by repository rule.** The schema
    has no unique index, so `BookmarkRepository.add` looks the pair up inside its
    transaction: it updates the stored note/thumbnail only for supplied values and returns
    the existing row, or inserts a new one. The chapter must exist
    (`EntityNotFoundException`), `page_index` must be >= 0 (`ArgumentError`), and a title's
    bookmarks are read through `chapters` → `manga_sources`. A chapter's bookmarks are
    ordered by page index; a title's are `created_at DESC, id DESC`. Deleting a chapter —
    directly or through `unlinkSource`/`remove` — cascades its bookmarks. `remove` is
    idempotent; `updateNote` throws for an unknown id.
14. **History is read-only and derived.** `HistoryRepository.watchRecent` and
    `watchContinueReading` read the `reading_history` view joined with `manga`, `chapters`
    and, for the shelf, `library_entries`. They never write. `watchRecent` returns every
    touched chapter ordered by `read_at DESC, chapter_id ASC`. **There is no
    clear-history method**: the rows behind the view are `chapter_state`, so deleting
    history would erase read marks. A clear button needs a separate append-only timeline
    table and a schema version first.
15. **Continue Reading is one row per library title.** From the title's most recently
    touched chapter (`read_at DESC, chapter_id ASC`), an unread chapter resumes with its
    stored page and fraction; a read chapter that has a later chapter with a higher number
    in the same source link points at that chapter (`isNext = true`, no resume position); a
    read chapter with nothing after it stays on itself. Chapters with no parsed number are
    never treated as next, and titles without a library entry are excluded. The shelf is
    ordered by `read_at DESC` and capped by `limit`.
16. **Card statistics use the primary link only.** `LibraryRepository.watchCardStats()`
    returns one `LibraryCardStats` per library title: total/read chapters from the single
    `manga_sources` row with the most chapters (ties: the smallest link id), counted with
    `LEFT JOIN chapters` and `LEFT JOIN chapter_state`. It never sums across sources — a
    series followed on two sources is one card with two independent chapter lists, so a sum
    would double-count. A title with no links or no chapters reports 0. The per-link counts
    come from one `customSelect` grouped by link, and the primary link is chosen in Dart so
    the tie rule is explicit; the stream re-emits when `manga_sources`, `chapters`,
    `chapter_state` or `library_entries` changes.
17. **Link health and the snapshotted cover are single-column writes.**
    `setLinkStatus(mangaSourceId, status)` rewrites one `manga_sources.status`
    (`ok`/`stale`/`unavailable`) and nothing else — no chapter, progress or stats
    rows move — and throws `EntityNotFoundException` when the link does not exist.
    The Local Files refresh uses it to mark a vanished series folder `unavailable`
    (and back to `ok` when it reappears) without deleting library data.
    `setCoverPath(mangaId, coverPath)` sets or clears `manga.cover_path` the same
    way; the import service attaches the copied cover file right after `add`
    commits, because the repository assigns the manga id the file is named after.
    Both are transactional and throw `EntityNotFoundException` for unknown ids.

---

## 4. Full-text search

```sql
CREATE VIRTUAL TABLE manga_fts USING fts5(
  manga_id UNINDEXED, title, alt_titles, author, description,
  tokenize = 'unicode61 remove_diacritics 2'
);

CREATE TRIGGER manga_fts_ai AFTER INSERT ON manga BEGIN
  INSERT INTO manga_fts (manga_id, title, alt_titles, author, description)
  VALUES (
    new.id,
    new.title,
    (SELECT group_concat(value, ' ') FROM json_each(new.alt_titles)),
    new.author,
    new.description
  );
END;

CREATE TRIGGER manga_fts_au
AFTER UPDATE OF title, alt_titles, author, description ON manga BEGIN
  DELETE FROM manga_fts WHERE manga_id = old.id;
  INSERT INTO manga_fts (manga_id, title, alt_titles, author, description)
  VALUES (
    new.id,
    new.title,
    (SELECT group_concat(value, ' ') FROM json_each(new.alt_titles)),
    new.author,
    new.description
  );
END;

CREATE TRIGGER manga_fts_ad AFTER DELETE ON manga BEGIN
  DELETE FROM manga_fts WHERE manga_id = old.id;
END;
```

`manga_fts` is an ordinary FTS5 table keyed by the UNINDEXED `manga_id`, deliberately
not an external-content table. The earlier `content='manga'` design can silently desync
after `VACUUM` because `manga` has a `TEXT` primary key, so the external-content rowid
mapping is not stable. The triggers own a real copy of the searchable text:

- `AFTER INSERT` adds the row.
- `AFTER UPDATE OF title, alt_titles, author, description` deletes the old row and
  inserts the new one. The column list is narrow on purpose: cover, status, year and
  `updated_at` writes do not reindex.
- `AFTER DELETE` removes the row.

`alt_titles` is flattened to a space-joined string with
`(SELECT group_concat(value, ' ') FROM json_each(new.alt_titles))`.

The DDL lives in `lib/core/database/fts.drift` and is part of drift's schema model, so
`drift_dev schema dump` captures the virtual table and its triggers alongside the Dart
tables. `onCreate` creates it through `Migrator.createAll()`; there is no hand-written
`customStatement` batch to keep in sync. A future migration that rebuilds `manga` must
recreate the FTS table and triggers with drift's migrator (`m.delete`/`m.create`).

**MATCH input must be sanitised or quoted by the DAO.** FTS5 parses raw user input as
query syntax (`AND`, `OR`, `NEAR`, `*`, quotes) and raises a syntax error on malformed
input, aborting the statement. Quote each term, or build a safe query from escaped
terms, before `MATCH`; never interpolate the raw search box text.

FTS5 comes from the SQLite build that `drift_flutter` pulls in via `sqlite3` 3.x native
assets (the old `sqlite3_flutter_libs` package is end-of-life). Assert FTS5 and the
`manga_fts` table in a startup test so a build without it fails loudly instead of
silently losing search.

Known trade-offs:

- **(a) Deletes scan the FTS table.** `manga_id` is `UNINDEXED`, so the delete triggers
  filter by table scan. This is fine at expected library sizes (thousands of titles).
- **(b) `unicode61` does not segment CJK.** Chinese/Japanese/Korean titles match poorly
  by substring. `manga_fts` is derived data, so the tokenizer can be changed later (for
  example to `trigram`) by dropping and rebuilding the table — no user data is lost.

## 5. Indexes

```sql
CREATE INDEX idx_library_status      ON library_entries(status, last_read_at);
CREATE INDEX idx_library_added       ON library_entries(added_at);
CREATE INDEX idx_manga_sources_manga ON manga_sources(manga_id);
CREATE INDEX idx_chapters_ms         ON chapters(manga_source_id, number, number_display);
CREATE INDEX idx_chapters_lang       ON chapters(manga_source_id, lang);
CREATE INDEX idx_chapter_state_upd   ON chapter_state(updated_at);
CREATE INDEX idx_bookmarks_chapter   ON bookmarks(chapter_id, created_at);
CREATE INDEX idx_fetch_cache_expiry  ON source_fetch_cache(expires_at);
CREATE INDEX idx_manga_title         ON manga(title);
```

`idx_manga_title` is a plain lookup index; duplicate detection is done by the DAO merge
flow.

---

## 6. Migrations

- `schemaVersion` lives in Drift's `MigrationStrategy` (tracked via `PRAGMA user_version`).
- Every migration gets a test: build v(N-1), migrate, assert data survived.
- Export schema snapshots (`dart run drift_dev schema dump lib/core/database/app_database.dart
  drift_schemas/`) and commit them. Verifying migrations against a real old schema is the
  only way to catch a broken `ALTER`.
- **Pre-migration backup, taken before the database opens.** `AppDatabase.open()` reads
  `PRAGMA user_version` first. If it is older than the build's target, it writes
  `<data root>/backups/pre-migration-v<from>.db` with `VACUUM INTO`.
  - A plain file copy is unsafe in WAL mode: committed pages can still live only in
    `mori.sqlite-wal`, so copying the main file alone can capture a stale or torn state.
    `VACUUM INTO` reads through the WAL and writes one consistent, compacted database.
  - An existing target (and its `-wal`/`-shm`) is deleted first, because `VACUUM INTO`
    refuses to overwrite.
  - **Retention:** backups are **kept** after a successful migration — they are the
    recovery path for a migration that corrupts data silently. At startup,
    `pruneOldBackups` deletes backups older than 14 days by file modified time. Only
    files matching `pre-migration-v*.db` are considered; anything else in `backups/` is
    left alone, and the backup written by the current launch is always kept.
  - **A failed pruning never blocks launch.** `AppDatabase.open()` catches and logs
    pruning errors and continues. Pruning is also skipped entirely if the backup step
    itself threw.
  - **Downgrade is refused.** If `user_version` is greater than the build's target,
    `backupIfUpgrading` throws `DatabaseTooNewException` and the file is never opened
    with Drift.
- The backup runs in `AppDatabase.open()`, not in `onUpgrade`: `VACUUM INTO` cannot run
  inside the transaction Drift uses for migrations.
- **Schema lock (`drift_schemas/drift_schema_v1.json`).**
  `test/core/database/schema_lock_test.dart` rebuilds a fresh database and compares it
  against the committed v1 snapshot with `SchemaVerifier` (strict: unexpected objects
  fail too). `manga_fts` and its triggers are part of the snapshot because they are
  declared in `lib/core/database/fts.drift`.
  - **Until the first public release:** a schema change regenerates
    `drift_schema_v1.json` in the same commit
    (`dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/`
    and `dart run drift_dev schema generate drift_schemas/ test/generated_migrations/`).
  - **From the first release on:** v1 is frozen. Every schema change needs
    `schemaVersion + 1`, a new snapshot, a migration step and a migration test.
- Never `DROP TABLE` in a migration that ships to users. Rename, backfill, deprecate for
  one release, then remove.

---

## 7. Backup

Format: a `.moribackup` **zip**, not a raw `.db` copy. A raw copy silently fails across
schema changes and gives the user no recovery path.

```
mori-backup-2026-12-02.moribackup
├── manifest.json
├── data/
│   ├── sources.json
│   ├── manga.json
│   ├── manga_sources.json
│   ├── chapters.json
│   ├── library_entries.json
│   ├── chapter_state.json
│   ├── bookmarks.json
│   └── settings.json
└── covers/
    └── <manga_id>.webp
```

`manifest.json`:

```json
{
  "formatVersion": 1,
  "appVersion": "0.1.0",
  "schemaVersion": 1,
  "createdAt": "2026-12-02T10:00:00Z",
  "counts": { "manga": 42, "chapters": 1830 }
}
```

Restore rules:

- Same `formatVersion` major → merge or replace, user's choice.
- Different major → refuse with a clear message. Never best-effort import.
- Always back up the *current* database before restoring over it.
- Never store backup contents in the DB; the DB is what gets backed up.
- Restore order: sources, manga, manga_sources, chapters, library_entries,
  chapter_state, bookmarks, settings. Sources are restored as placeholders marked
  unavailable (`enabled = 0`) until the user reconfigures them.

---

## 8. What is deliberately not in the database

| Data | Where | Why |
|---|---|---|
| Page/cover image bytes | filesystem, LRU | DB bloat, WAL churn |
| HTTP response bodies > 64KB | filesystem | same |
| Window position | `settings` | trivial, but must be monitor-validated |
| Source cookies/tokens | `flutter_secure_storage` | encrypted at rest |
| Source config or page headers | — | No tokens or cookies stored here until secure storage ships |
| Reading log / analytics | nowhere | local-first, no telemetry |

---

## 9. Open items

- [x] UUIDv7 generator: `uuid` 4.6.0 behind `UuidV7Generator`. Ids are time-prefixed
      (milliseconds) and **not** monotonic within one millisecond; never rely on id order
      for sequence, use `created_at`. A test generates 100,000 canonical ids within one
      millisecond (all unique, version nibble 7, valid variant) and asserts strict string
      ordering when the clock advances 1 ms per id.
- [x] Merge flow when the same title exists from two sources. Grouping is title-only and
      reports `authorsDiffer`; the merge policy is documented in §3.13.
- [ ] Cover thumbnail sizes to generate (grid 240px, details 480px, list 64px)
- [ ] Cache size cap UX (target default 2GB, user-adjustable)
- [ ] Whether `pages` rows should be pruned on chapter close (probably not — dims are the point)

---

## 10. Future design notes

### Cross-source progress

Progress is per-source today: a chapter read on MangaDex shows as unread when the same
series is followed on Local Files. A future option is to derive a manga-level "furthest
read chapter number" in the DAO as the max `number` over all `chapter_state` rows with
`is_read = 1` across all linked `manga_sources` rows for the same `manga`. This would
let the UI suggest "continue from ch. 50?" without silently marking chapters read —
numbering schemes differ between sources, so chapter numbers are not directly comparable.
Do not copy `chapter_state` rows across sources; each source's progress is independent.

### Cross-source aggregation for card counts (not implemented)

Card totals deliberately do **not** sum `manga_sources` for a title: the same series on two
sources can share chapters, so a sum would overcount. The 0.6.0 rule is the primary link
only (most chapters, ties by smallest id), and a title with no links reports 0. A future
cross-source total would need a dedupe rule for overlapping chapters (e.g. a shared
`source_manga_key` or a user-chosen canonical source) and a migration note; until then the
DAO rule and `docs/DATABASE.md` §3.13 rule 16 stand. This is a design note, not a query.