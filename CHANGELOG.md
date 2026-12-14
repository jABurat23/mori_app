---

## [0.9.1] - 2026-12-14

### Fixed

- A failed add from Browse now leaves the confirmation sheet open and usable
  for a retry (with the generic error message and a log line) instead of
  closing the sheet before the import outcome is known
- The add sheet's Cancel/Add buttons wrap onto a second line at large text
  sizes instead of overflowing the sheet

### Changed

- Browse test coverage: add-sheet focus and Tab trapping, the full add flow
  (double-tap, success navigation, already-in-library, failure retry), every
  Browse state in both themes at 1100px and 150% text, demo-folder PNG and
  idempotency checks, and a real-database end-to-end add/refresh flow

## [0.9.0] - 2026-12-14

### Added

- The Browse screen for the Local Files source: choose a manga folder once,
  then browse a read-only cover grid of every series MORI finds there
- Add a series to your library from Browse, with a duplicate warning when a
  title with the same name is already shelved; linked series are badged and
  link straight to their Library entry
- Change folder and Refresh controls, with a scanned-folder summary and
  search over the current folder

### Changed

- Empty-state actions now sit at their natural, centred size instead of
  stretching across the panel

### Fixed

- Buttons placed in an empty state no longer fill the whole panel width

## [0.8.1] - 2026-12-14

### Changed

- The top window strip, sidebar and page background now share one opaque
  colour in both themes, so no seam shows between the strip and the page
- The Continue Reading row fades out at its right edge when it overflows,
  scrolls sideways with the mouse wheel, and brings the keyboard-focused
  card fully into view
- Page titles, section labels, the first Continue card, the shelf control
  and the first cover now share one left edge at the page gutter

### Fixed

- Window-control glyphs can be inspected on a real window with the debug-only
  `--dart-define=MORI_DEBUG_CAPTION=painted|none|segoe` switch (release builds
  always paint)

## [0.8.0] - 2026-12-13

### Added

- Visual language v2 in both themes: real continuous (superellipse) corners via
  `MoriShape`, layered elevation tokens, and the new shared components
  `MoriSegmentedControl`, `MoriSearchField`, `showMoriSheet` and `MoriSurface`
- Geist and Geist Mono bundled with the app (SIL OFL 1.1), with Segoe UI and
  Cascadia Mono as the Windows fallback stack

### Changed

- The Library restyle: one shared page header on every screen, shelves as a
  segmented control with counts, a filled search field, and Continue Reading
  cards on raised surfaces with continuous cover corners
- The shell is unified: the wordmark lives inside the sidebar and the window
  controls overlay the top right of the content, translucent over Mica and
  solid otherwise
- Remove/Unlink confirmations and the Sources dialog are now sheets, with the
  same wording, button order and Cancel-first focus as before; the startup
  failure screen uses the shared header and a sheet-like panel
- Window-control tooltips now use British spelling (Minimise, Maximise), and
  the not-yet-built sections say so plainly ("coming soon")

### Fixed

- The restore-down window glyph no longer renders as a merged blob, and the
  close glyph reads as a single clean cross at caption-button size
- Two muted text colours were darkened so small text clears WCAG AA on every
  surface in the light theme

## [0.7.0] - 2026-12-12

### Added

- **Local Files source**: point MORI at one folder of `.cbz`/`.zip` chapters and image
  folders and import series into the library — metadata (including `ComicInfo.xml`)
  and covers are snapshotted at add-time, pages read in natural order, and a startup
  refresh keeps linked series in sync without ever deleting chapters or progress.
- A settings store (`local.rootPath`) and the domain source-adapter contract
  (`listSeries` / `details` / `chapters` / `pages`) that future sources will build on.

### Fixed

- Library progress bars are always determinate (a chapter opened but never scrolled
  now shows 0% instead of an endlessly animating bar), with a regression test.

## [0.6.7] - 2026-12-12

### Changed

- `REVIEWER_CONTEXT.md` is no longer tracked in the public repository; it remains on
  disk as local agent context, and earlier revisions remain in the git history.

### Fixed

- The Library search-debounce test now runs entirely in fake time and is deterministic;
  it previously raced the operating system's timer granularity.

## [0.6.6] - 2026-12-11

### Fixed

- The CI action pins were re-verified as real commits, not annotated-tag objects, and
  their comments now name the exact releases they belong to: `actions/checkout` v5.1.0
  and `actions/cache` v4.3.0. The Flutter tag 3.50.1 was checked the same way.

### Changed

- Documentation tidy-up: the reviewer context package states the current version and
  test count, summarises 0.6.1–0.6.6, and lists the work that is actually still pending.
- `.gitattributes` pins `pubspec.lock` to LF too, so the committed lockfile checks out
  byte-identically on every platform.

## [0.6.5] - 2026-12-11

### Added

- `LICENSE` with the official Apache License 2.0 text and a `NOTICE` file naming the
  project and its copyright; the README and CONTRIBUTING.md now state the license instead
  of leaving it undecided.

### Changed

- The git history was rewritten so that every commit is authored and committed as the
  maintainer's GitHub noreply identity. Every commit hash changed; the review notes that
  cite commits were updated to the new hashes. File contents, trees and dates are
  unchanged.

### Fixed

- The Library search-debounce test waited exactly 250 ms for a 250 ms window, which
  raced Windows' timer granularity and failed intermittently; it now brackets the window
  and is stable.

## [0.6.4] - 2026-12-11

### Added

- A Windows CI workflow (`.github/workflows/ci.yml`) pinned to Flutter 3.50.1: it caches
  the SDK and pub cache, then runs code generation, format, analyze, tests and a debug
  Windows build on every push to `main` and every pull request.
- Pull request and issue templates, `CONTRIBUTING.md`, `SECURITY.md` and a public-ready
  `README.md`.
- A Git workflow rule: after the first push, `main` changes only through pull requests
  with green CI.

### Changed

- `.gitattributes` pins line endings explicitly for Dart, Markdown, YAML, JSON and batch
  files, and the working tree was renormalised.

## [0.6.3] - 2026-12-11

### Added

- A Library widget-test harness with fixed card/stat/continue data, repository fakes that
  record every write and can be told to fail, and a recording reader navigator; no Drift
  database is opened.
- Screen-level tests for the Continue Reading rail (saved page, next chapter with unread
  count, hidden when empty, activation ids/page), the Sources dialog and Unlink flow
  (link rows, Cancel-focused confirmation, Esc, exact link id, result SnackBar), action
  failures (remove and unlink) and keyboard use (Tab, Enter, arrows, Shift+F10, Esc
  restoring focus).
- Settle regression tests covering the diagnosis: fixed provider data, a focused search
  field, a real Drift database pumped inside `runAsync`, and a resume card with no saved
  fraction.

### Fixed

- A Continue Reading card for a chapter that was opened but never scrolled (no saved
  fraction) showed an indeterminate progress bar that animated forever and stopped the
  screen from ever settling; it now shows zero progress.

## [0.6.2] - 2026-12-11

### Added

- A counting-wrapper debounce test (real repository, 250 ms window, fake-time pumps)
  proving no search before the window, exactly one after, and a reset on retype; M7 now
  fails.
- Continue-row card tests: "Ch. 48 · page 12", "Next: Ch. 8 · 12 unread" with the bar
  hidden for next entries, "Oneshot"/"Extra 1" labels, and activation passing the entry
  ids/page; a repository-level root-cause test showing `watchContinueReading` emits for a
  `saveProgress`-seeded title.

### Fixed documentation

- The 0.6.1 entry's test counts are superseded by this version's counts.

## [0.6.1] - 2026-12-11

### Added

- Library-screen test coverage for sorting, debounced search (not before 250 ms, results
  after), the no-results text, Esc/Ctrl+F/clear, search ignoring the selected shelf, empty
  states, badge zero/99+, hidden progress bars, cover fallbacks, the context menu (right
  click, Menu/Shift+F10, Esc, arrows+Enter), Move to shelf, the disabled Continue item and
  the continue-row activation. 18 library-screen widget tests; 6 card-statistics tests with
  a clean M1 that reads the first emission (a wrong primary link is a matcher failure, not
  a timeout).

### Fixed

- The context menu now closes on Escape while it is open and returns focus to the card
  (`LibraryCard._onKeyEvent`), which the keyboard test covers.

### Fixed documentation

- The released 0.6.0 entry says "7 card-statistics" tests; the suite has 6 (the clean M1
  changed an existing test rather than adding one).

## [0.6.0] - 2026-12-11

### Added

- The Library screen (layout B): a fixed header with search and sort, a Continue Reading
  rail (260x98), a six-shelf tab row with exact counts, and a virtualised grid of
  120-140px cards with unread/favourite badges, progress bars and cover fallbacks.
- `LibraryCardStats` and `DriftLibraryRepository.watchCardStats()`: per-title counts from
  the primary link only (most chapters, ties by smallest link id), reactive to read and
  progress writes. Cross-source aggregation is a documented future note, not a sum.
- A context menu on every card (right click or Menu/Shift+F10) with a shelf submenu,
  favourite toggle, Sources dialog and a Cancel-focused confirmation before
  remove/unlink; failures show a SnackBar and are logged.
- Hand-written Riverpod providers for library items, card stats, Continue Reading, tabs,
  sorts, debounced search (250 ms) and the reader navigator; search replaces the tab view
  with ranked results and clears back to the tab.
- A debug-only `MORI_DEMO` seeder in `%LOCALAPPDATA%\MORI-demo`, seeded through the
  repositories and idempotent, plus a window-close hook that closes the database with a
  short timeout and never traps the window.
- Tests: 7 card-statistics, 2 demo-seeder and 6 library-screen widget tests.

### Changed

- `LibraryRepository`/`DriftLibraryRepository` expose `watchCardStats`, `watchLinks` and
  `watchContinueReading(limit)`; removing a title now deletes its library entry explicitly
  so the library stream re-emits and the grid updates.
- `library_screen.dart` no longer has the temporary debug search override.

### Fixed

- Remove from library now reflects in the UI immediately instead of leaving a stale card.
- The tab row scrolls horizontally at narrow widths instead of overflowing; the header and
  grid hold at 1100px with 150% text scale.

## [0.5.5] - 2026-12-10

### Added
- MORI now wires the database and every repository through Riverpod providers, so screens
  read data from one open database instead of building their own.
- If the library cannot be opened, MORI shows a small failure screen with the reason, the
  database path, and Copy path and Quit buttons instead of a blank window.
- Logs live in the same data folder as the library database (`<root>\logs`), still rotated
  daily and kept for seven days.

### Changed
- Library search returns the number of results you ask for, even when matching titles that
  are not in your library rank above the ones that are.
- Cache cleanup leaves files written in the last ten minutes alone, so a response being
  saved is never deleted mid-write.

## [0.5.4] - 2026-12-10

### Added
- Save a bookmark on any page, with an optional note and thumbnail. Re-saving the same page
  updates it instead of creating a duplicate, and a title's bookmarks are listed newest
  first across every source.
- Reading history lists every chapter you have touched, and Continue Reading shows one card
  per library title: resume an unfinished chapter or jump to the next chapter once the
  current one is finished.
- Cached page links are reused only while they are fresh. Sources get a 15-minute lifetime
  by default and can override it; local files never expire.
- A disk-backed cache for source responses, with an orderly cleanup that removes expired
  entries, orphaned files and broken rows, then keeps the whole cache under 256 MiB.

## [0.5.3] - 2026-12-09

### Added
- Unlink a single source from a title; its chapters, progress and bookmarks are erased, the
  title and its other sources stay.
- Sort the library by title, recently added, recently read or your own order, and reorder it
  by hand.
- Search the library by title, alternative title or author. Raw text is escaped, so quotes
  and operators cannot break the query.

### Changed
- Merging duplicates only fills the gaps in the title you keep. Description, author, artist,
  year, genres, status and the cover are taken from the duplicate only when missing, and the
  kept title's values are never overwritten.

## [0.5.2] - 2026-12-09

### Added
- Domain equality is covered for every converted class, including list and map value
  comparison, plus a repository-level check that two unchanged library reads compare
  equal so the UI does not rebuild needlessly.
- Builder prompts are archived verbatim under `docs/prompts/` with a documented naming
  scheme.

### Changed
- Domain entities, read models, commands and plain-data value objects are Freezed
  classes with value equality, `copyWith` and collection-aware hashing. Field names,
  types, nullability and named constructor parameters are unchanged.
- The domain purity guard allows the Freezed annotation as its single external import
  and reports violations through a testable `findDomainViolations` helper.

## [0.5.1] - 2026-12-08

### Added
- **Built-in sources and source linking**: `ensureBuiltinSources` installs Local Files
  and MangaDex once, and `linkSource` attaches another source to an existing title
  without creating a second library card.
- **Chapter sync results**: a refresh reports how many chapters were inserted, updated
  or unchanged, and every write refreshes `chapter_count`, `latest_chapter_number` and
  `last_synced_at` on the source record.
- **Read-state controls**: `setRead` marks a chapter read or returns it to unread by
  deleting its progress row; `setPageDimensions` records an image measurement after
  layout without resolving the page list again.
- **Duplicate-group detail**: groups report whether their authors disagree, so the merge
  screen can warn before combining titles that only share a normalised name.

### Changed
- **Updating a source no longer re-enables it**: reinstalling an adapter refreshes its
  name, version, language and config but keeps `enabled` and `installed_at`.
- **Progress stamps the library card**: `last_read_at` is written in the same transaction
  as chapter progress, so Home and Updates ordering cannot lag behind the reader.
  `recordRead` is gone.
- **Chapter refreshes are sticky and lossless**: a chapter marked read stays read when a
  later progress write says unread, and chapters that disappear upstream are still kept
  with their progress and bookmarks.
- **Page re-resolves merge by index**: measured dimensions survive when the URL is
  unchanged and are discarded when the image changes.
- **Merging duplicates keeps more data**: library entries are combined (favourite,
  notes and reading history all survive) and the duplicate's title joins the alternative
  names, while the kept title's own metadata and shelf are left alone.
- **Removing a title deletes its local cover** once no other title references it.

### Fixed
- Adding, linking and refreshing chapters now share one sync implementation, so their
  no-delete and id-preserving rules cannot drift apart.
- Duplicate detection no longer misses titles that differ only by case, spacing or
  punctuation.
- Multi-row writes are covered by rollback tests, including the full-text index.

## [0.5.0] - 2026-12-08

### Added
- **Domain model**: immutable entities for titles, installed sources, source records,
  chapters, resolved reader pages, progress and library entries, with typed enums that
  map to the schema's stored values.
- **Repository contracts**: library, chapter/progress/page, source and duplicate-merge
  interfaces in `lib/domain/`, so the reader and UI never touch Drift rows.
- **Drift repositories**: adding a title writes its source record, chapters and library
  entry in one transaction; a chapter refresh keeps existing ids and progress; deleting a
  source that still has library titles is refused; merging duplicate titles moves their
  source records without losing chapters, progress or bookmarks.
- **UUIDv7 ids and an injectable clock** (`lib/core/utilities/`): repository writes use
  one clock, and ids sort by creation time.
- **Domain purity test**: `lib/domain/` is checked to import no Flutter, Drift, Dio, data
  or feature code.

### Changed
- Chapter refreshes upsert by source chapter key. Chapters that disappear upstream are
  kept, because deleting them would discard reading progress.

## [0.4.7] - 2026-12-07

### Added
- **App data now lives in `%LOCALAPPDATA%\MORI`**: the database is
  `%LOCALAPPDATA%\MORI\mori.sqlite` and backups sit beside it in `backups/`. The folder
  name is the constant `kDataFolderName`; environments without `LOCALAPPDATA` fall back
  to the app-support directory.
- **Backup retention**: pre-migration backups are kept after a successful migration and
  pruned at startup once they are older than 14 days. Only `pre-migration-v*.db` files
  are touched, and a failed pruning never blocks launch.
- **Schema lock**: the v1 schema is committed as `drift_schemas/drift_schema_v1.json`,
  with a test that rebuilds a fresh database and fails if the schema drifts from it.

### Changed
- `manga_fts` and its three sync triggers are declared in `lib/core/database/fts.drift`
  instead of a hand-written SQL batch, so schema snapshots now include full-text search.
- `AppDatabase.open()` accepts a data directory, clock and target schema version so the
  open path can be tested against real files.

### Removed
- The `customStatement` FTS bootstrap in `onCreate`.

## [0.4.6] - 2026-12-07

### Added
- **Safe database opening**: `AppDatabase.open()` resolves
  `<ApplicationSupportDirectory>/mori.sqlite` explicitly and runs a pre-migration
  backup before Drift opens the file.
- **Pre-migration backup**: older databases are copied with `VACUUM INTO` to
  `backups/pre-migration-v<from>.db`, including rows still in the WAL. The copy is kept
  only if opening fails.
- **Downgrade guard**: a database written by a newer build throws
  `DatabaseTooNewException` instead of being opened.
- **`sqlite3` is now a direct dependency**, pinned to `3.9.2` (the version already
  resolved). It is needed for `VACUUM INTO` and the raw connection handle.

### Changed
- Connection PRAGMAs (`journal_mode`, `synchronous`, `busy_timeout`, `temp_store`) run
  in `DriftNativeOptions.setup`; `foreign_keys` stays in Drift's `beforeOpen`.
- `docs/DATABASE.md` §2/§6 document the database location, where each PRAGMA applies,
  and the backup/downgrade rules.

## [0.4.5] - 2026-12-04

### Added
- **Full-text search**: `manga_fts` FTS5 index over `manga` title, alternative titles,
  author and description, with diacritic folding ("pokemon" finds "Pokémon").
- **Sync triggers**: `manga_fts_ai`, `manga_fts_au`, `manga_fts_ad` keep the index in
  step with inserts, metadata updates and deletes; cover/`updated_at` writes do not
  reindex.
- **FTS tests** (9): availability, title/alt-title/author lookup, diacritics, update,
  non-searchable updates, delete and `VACUUM` stability.

### Changed
- **Search design**: replaced the external-content `content='manga'` table with an
  ordinary FTS5 table keyed by `UNINDEXED manga_id`, which cannot silently desync after
  `VACUUM`.
- `docs/DATABASE.md` §4 documents the new DDL, the DAO's obligation to sanitise or quote
  `MATCH` input, and the CJK/deletion trade-offs.

## [0.4.4] - 2026-12-04

### Fixed
- **reading_history** now really exposes `read_at`; the 0.4.3 entry claimed this but the
  view still produced `updated_at`.
- Removed duplicate `CHECK` constraints on `library_entries.is_favorite` and
  `sources.enabled` — the `boolean()` column already emits them.

### Added
- **Index test**: asserts the exact set of nine `idx_*` indexes and their column order
  via `PRAGMA index_info`, matching `docs/DATABASE.md` §5.
- **View-column test**: `PRAGMA table_info('reading_history')` must report exactly seven
  columns ending in `read_at`, with no `updated_at`.

### Changed
- Moved the `app_meta` / `schema_version` note into the `AppDatabase` class doc comment.
- Docs: `idx_manga_title` is a plain lookup index; the two-window WAL note now states the
  real risks (stale state and conflicting restore swaps), not disk corruption.

## [0.4.3] - 2026-12-04

### Fixed
- **bookmarks**: dropped `manga_id` and `idx_bookmarks_manga`. `idx_bookmarks_chapter`
  is now `(chapter_id, created_at)`. Added `CHECK (page_index >= 0)`.
- **chapter_state**: dropped `is_completed`. `is_read` is now `BOOLEAN NOT NULL DEFAULT 0`.
- **Booleans**: `library_entries.is_favorite` and `sources.enabled` are now `BOOLEAN` with
  `CHECK (col IN (0, 1))`.
- **manga**: `idx_manga_title` is now a plain NON-unique index on `(title)`. Duplicate
  detection lives in the DAO merge flow, not the schema.
- **chapters**: `fetched_at` is required (`NOT NULL`, no default). `idx_chapters_ms` is
  now `(manga_source_id, number, number_display)`. `idx_chapters_lang` unchanged.
- **library_entries**: `idx_library_status` is now `(status, last_read_at)`.
- **source_fetch_cache**: `status_code` is required (`NOT NULL`, no default).
- **pages**: added `CHECK (page_index >= 0)`.
- **reading_history view**: exposes `read_at` (alias for `updated_at`), `is_read`
  replaces `is_completed`. Columns: `chapter_id`, `manga_source_id`, `manga_id`,
  `last_page_index`, `progress_fraction`, `is_read`, `read_at`.
- **app_meta.dart**: comment updated — `schema_version` not stored here (Drift tracks via
  `PRAGMA user_version`).

### Added
- **Database test suite expanded to 34 tests**: `expectLater` with error text assertions
  (`FOREIGN KEY constraint failed`, `CHECK constraint failed`, `UNIQUE constraint failed`).
  New tests for UNIQUE constraints on manga_sources and chapters, manga cascade delete,
  manga_sources cascade delete, foreign key on chapters, boolean columns reject 2,
  same title/author accepted, real upsert path, reading_history view columns.
- **Generated SQL for bookmarks**: `CREATE TABLE bookmarks (... chapter_id ..., CHECK (page_index >= 0), PRIMARY KEY (id))`.
- **Generated SQL for chapter_state**: `CREATE TABLE chapter_state (... chapter_id ..., is_read BOOLEAN NOT NULL DEFAULT 0, last_page_index INTEGER, progress_fraction REAL NULL, updated_at INTEGER NOT NULL, CHECK (...))`.
- **Generated SQL for reading_history**: `CREATE VIEW reading_history AS SELECT cs.chapter_id, c.manga_source_id, ms.manga_id, cs.last_page_index, cs.progress_fraction, cs.is_read, cs.updated_at AS read_at FROM chapter_state cs JOIN chapters c ON ... JOIN manga_sources ms ON ...`.

## [0.4.2] - 2026-12-03

### Added
- **Pre-audit database test suite** (`test/core/database/database_test.dart`) — 20 tests:
  - PRAGMA checks: `foreign_keys = 1`, `journal_mode` on open
  - RESTRICT cascade (invariant #2): deleting a source with manga_sources rows FAILS;
    chapters, chapter_state and bookmarks untouched
  - Chapter upsert: `insertOnConflictUpdate` preserves `chapter_state` and `bookmarks`
  - CHECK constraints on status columns (`manga`, `library_entries`, `manga_sources`)
  - CHECK constraints: `sources.kind` enum, `json_valid()` on `alt_titles`, `genres`,
    `config`, `headers`, `progress_fraction` range (0–1)

## [0.4.1] - 2026-12-03

### Fixed
- **Cascade contradiction (invariant #2):** `manga_sources.source_id` changed from
  `ON DELETE CASCADE` to `ON DELETE RESTRICT`. Removing a source can no longer wipe
  chapters, chapter state, or bookmarks. Sources are disabled or marked unavailable,
  never deleted.
- Removed duplicate `app_meta.schema_version` — Drift tracks schema version via
  `PRAGMA user_version` (`docs/DATABASE.md` §3.12).
- Added missing FK indexes so cascading deletes don't table-scan:
  `idx_manga_sources_manga`, `idx_bookmarks_manga`, `idx_bookmarks_chapter`,
  `idx_chapters_ms`, `idx_chapters_lang`, `idx_chapter_state_upd`,
  `idx_library_status`, `idx_library_added`, `idx_fetch_cache_expiry`.
- Added CHECK constraints on `manga.status`, `library_entries.status`, and
  `manga_sources.status` to enforce enum-style values at the schema level.

---

## [0.4.0] - 2026-12-03

### Added
- **Drift database schema** following `docs/DATABASE.md` — all twelve tables plus
  the `reading_history` view: `manga`, `sources`, `manga_sources`, `chapters`,
  `pages`, `library_entries`, `chapter_state`, `bookmarks`, `settings`,
  `source_fetch_cache`, `app_meta`.
- PRAGMAs enforced on every open: `journal_mode = WAL`, `foreign_keys = ON`,
  `synchronous = NORMAL`, `busy_timeout = 5000`, `temp_store = MEMORY`
  (`docs/DATABASE.md` §2).
- Foreign-key cascades follow ownership: deleting a `manga` cascades chapters,
  pages, chapter state, and bookmarks; deleting a `source` cascades `manga_sources`.
  `sources.enabled = 0` never cascades (`docs/DATABASE.md` §1 rule 3).
- `reading_history` is a view joining `chapter_state` → `chapters` → `manga_sources`,
  not a standalone table (`docs/DATABASE.md` §3.8).
- Schema version starts at 1, stored in `app_meta` with key `schema_version`.
- Migration strategy stubbed: no destructive migrations, ever (rule 4).

---

## [0.3.0] - 2026-12-02

### Added
- Custom title bar with Windows caption buttons (`MoriCaptionButton` / `WindowControls`).
  The native title bar is hidden, replaced by a 40px high custom chrome with minimize,
  maximize/restore and close buttons, wired to `window_manager`/`nativeapi`.
- Sidebar navigation (`MoriSidebar`), collapsible 240px ↔ 68px by `MoriMotion.sidebar`
  and force-collapsed below 1200 logical pixels. Includes the six destinations from
  `docs/DESIGN.md` §9: Home, Library, Browse, Updates, History, Settings.
- Keyboard shortcuts: `Ctrl+1..5`, `Ctrl+B` (collapse/expand), `Ctrl+,` (settings),
  all wired through `CallbackShortcuts` in [AppShell].
- Mica / Acrylic for the title bar, with a solid `surface` fallback on builds that
  cannot paint Mica (silent degradation — no transparent-chrome failures).
- MoriFocusRing: a 2px ring at a 2px offset from bounds, with 4px always-reserved
  padding so focus never shifts layout. Follows `docs/DESIGN.md` §8 focus-visible rules.
- MoriButton: `primary`, `secondary`, `ghost` variants, with hover / pressed /
  focus-visible states. Supports loading spinners and trailing icons.
- AppShell: integrates title bar, sidebar and routed sections into a single consumer
  widget. The reader renders outside the shell (`docs/DESIGN.md` §7) and is a sibling
  route of the sidebar, not a branch.
- PendingSection: one shared widget rather than four feature-folder stubs.
- HomeScreen and LibraryScreen with empty-state text.

### Changed
- Contrast tokens rewritten: `Sage` (#68745C) and `Terracotta` (#B77D62) are now
  decorative only; `Sage Ink` (#606C55) and `Terracotta Ink` (#8F5A42) are the
  text-safe partners.
- Window design target raised to 1440×900; minimum remains 1100×680.
- `MoriIcons`: the `phosphor_flutter` package (which subclasses `IconData`) was removed;
  icons are declared directly against the vendored Phosphor-Regular / Phosphor-Fill fonts.

### Fixed
- Collapsed sidebar labels now show on hover via Tooltip, including the accelerator
  shortcut (e.g. "Library · Ctrl+2").
- Desktop keyboard `Ctrl+B` collapse respects the 1200-pixel auto-collapse floor.

---

## [0.2.1] - 2026-12-02

### Removed
- Stray `.gitignore.mori.bak` left over from the `flutter create` scaffold, when the
  existing `.gitignore` was temporarily moved aside to avoid being overwritten.

---

## [0.2.0] - 2026-12-02

### Added
- Flutter 3.50.1 Windows project using the layered structure from `AGENTS.md` §4.
- Pinned dependency set: Riverpod 3.5.0, GoRouter 18.1.5, Drift 2.35.4, Dio 5.11.1,
  Freezed 3.1.0, `window_manager` 0.7.2, `flutter_acrylic` 1.1.4.
- Design tokens implemented from `docs/DESIGN.md`: `MoriPalette`, `MoriColors` (light and
  dark), `MoriType`, `MoriSpacing`, `MoriRadii`, `MoriMotion`, `MoriTheme`.
- `bootstrap()` with local file logging (7-day rotation), a single-instance port lock,
  and window geometry.
- Provisional `HomeScreen` that proves the theme, providers, and router work end to end.
- Tests: WCAG contrast assertions for both themes, caption-size floor, app smoke test.

### Changed
- Light-theme text resolves through `Sage Ink` and `Terracotta Ink`; the decorative
  palette colours are unreachable from `MoriColors`, so they cannot be used for text.
- Window geometry constants move into `MoriSpacing` instead of the runner.

### Removed
- `sqlite3_flutter_libs` — it resolves to `0.6.0+eol` ("not used anymore"). SQLite is
  bundled by `sqlite3` 3.x native assets, which `drift_flutter` already depends on.

### Notes
- Import `package:material_ui/material_ui.dart`, not `package:flutter.material.dart`;
  the latter is deprecated as of Flutter 3.47.
- `window_manager` 0.7 is a rewrite on `nativeapi`. There is no `windowManager`
  singleton and no `WindowOptions`; use `WindowManager.instance.getCurrent()`.
- `riverpod_lint` and `custom_lint` cannot be installed: their `analyzer_plugin` pins
  conflict with Riverpod 3.5.0.
- Geist and Geist Mono are not bundled yet. Type tokens name them and Flutter falls
  back to the platform default until the font files are added.
- Title bar is native until the custom shell lands in 0.3.0; a hidden bar without
  caption buttons would make the window unclosable.
- Windows builds need the Visual Studio C++ CMake component. It was missing on this
  machine (the Build Tools install had been cancelled) and was added.
