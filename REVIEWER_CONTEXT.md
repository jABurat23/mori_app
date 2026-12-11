# MORI — Reviewer Context Package

**Purpose:** Handoff context for a reviewer agent auditing the MORI codebase and database schema.
**Project:** MORI — standalone Windows desktop manga/manhwa reader (Flutter + Dart)
**Version:** `0.6.6+1` (`pubspec.yaml`)
**Git state:** Not recorded in this package; use `git status`.
**Date generated:** Fri Dec 11 2026

---

## 0. Reviewer Instructions — Scope and Output Format

**Normative contract:** `docs/DATABASE.md` is the authoritative schema specification. Check every table, index, view, and migration rule against it. The drift table definitions in `lib/core/database/tables/` should match the DDL in `docs/DATABASE.md` §3 exactly.

**Severity levels:**
- **Blocker:** data corruption, schema contradiction, or invariant violation. Must fix before shipping.
- **Should fix:** performance, correctness, or maintainability issue. Fix before the DAO layer locks the shape in.
- **Nit:** style, documentation, or minor improvement. Optional.

**Explicit questions for the reviewer.** These were open at 0.5.0; 0.5.1 gives the current
answer, and the question left is whether the answer is right.

1. **Repository transaction boundaries.** `add`, `linkSource`, `upsertChapters`,
   `saveProgress`, `setRead`, `replacePages`, `remove` and `merge` each open exactly one
   transaction, and the shared chapter writer (`lib/data/chapter_writer.dart`) runs inside
   the caller's transaction so title, source record, chapters, stats and library entry
   commit or roll back together. `test/data/repositories/repository_atomicity_test.dart`
   forces a mid-transaction failure (repeating id; a `BEFORE UPDATE` trigger) and asserts
   zero rows survive, including zero `manga_fts` rows. **Question:** is any pre-check still
   outside the transaction in a way that makes a race observable?

2. **Chapter refresh semantics.** A refresh upserts by `(manga_source_id,
   source_chapter_key)` and preserves the existing chapter id, progress and bookmarks.
   Chapters that disappear upstream are **not** deleted: dropping them would silently
   destroy reading progress for a source hiccup. `chapter_count` therefore counts what the
   library holds, not what the last fetch returned. **Question:** should the UI mark
   stale-only chapters, and is a manual "prune missing chapters" action needed?

3. **UUIDv7 ordering.** Ids carry the clock's millisecond in their 48-bit prefix and random
   bits after it. A test generates 100,000 ids inside one fixed millisecond (all unique,
   all lowercase) and a second test asserts strict `compareTo` ordering when the clock
   advances 1 ms per id. Ids generated within one millisecond have no defined relative
   order, so every query orders by an explicit column. **Question:** confirm no UI sorts
   a list by id and expects insertion order.

4. **Merge policy.** Duplicate groups key on `normalizeTitle` only and report
   `authorsDiffer` rather than hiding a same-title/different-author match. `merge` moves
   every `manga_sources` row to the kept title, unions alt titles and adds the duplicate's
   own title when it differs from the kept one, and leaves every other manga column as the
   kept title's (title, description, author, artist, genres, status, year, cover). Library
   entries combine as: favourite OR, kept notes first with the duplicate's appended after a
   blank line when different, earliest `added_at`, latest `last_read_at`, and the kept
   card's status and `sort_order`. The duplicate's cover file is deleted after commit when
   nothing else references it. **Question:** should a merge adopt a missing cover or
   description from the duplicate instead of discarding them?

5. **FTS query sanitisation (next).** `manga_fts` exists but no repository exposes search
   yet. When the DAO lands, every user string must be escaped for FTS5 `MATCH` before it
   reaches SQL. Flag the design before it is written.

6. **`pages.url` lifetime.** The chapter repository now merges a re-resolved page list by
   `(chapter_id, page_index)` instead of deleting it: unchanged URLs keep their measured
   `width`/`height`/`byte_size`, changed URLs clear them, and indexes no longer present are
   removed. Stored URLs are still not permanent. **Question:** is clearing dimensions on a
   URL change the right invalidation signal, given signed URLs can change per session while
   the image is identical?

**Expected output format:**
- For each finding: severity level, location (file:line), description, and recommended fix.
- Group findings by: Blocker, Should fix, Nit.
- Include a short "Schema v1 lock recommendation" — whether the current schema is stable enough to lock as v1 with drift_dev schema snapshots.

---

## 1. Project Overview

MORI is a standalone Windows desktop manga/manhwa reader. Local-first, no accounts, no backend. Tagline: *Your library. Your pace.*

**Platform:** Windows 10/11 first (Android later, future).
**Framework:** Flutter 3.50.1, Dart 3.14.0.
**Custom design system** — not Material defaults.

---

## 2. Tech Stack (pinned exactly, no carets in `pubspec.yaml`)

| Concern | Choice | Version |
|---|---|---|
| Framework | Flutter (Windows) | 3.50.1 |
| State | Riverpod 3 (`Notifier`/`AsyncNotifier`) | 3.5.0 |
| Navigation | GoRouter (`StatefulShellRoute.indexedStack`) | 18.1.5 |
| Database | SQLite + Drift | drift 2.35.4, drift_flutter 0.3.1 |
| SQLite driver | `sqlite3` — **direct, exact pin** | 3.9.2 (was transitive; direct so `pre_migration_backup.dart` can run `VACUUM INTO` and `connection.dart` can type the raw handle) |
| HTTP | Dio | 5.11.1 |
| Models | Freezed 3 for domain entities, read models and commands; `json_serializable` only for data DTOs | freezed 4.0.3 |
| Paths / files | `path_provider`, `file_selector`, `archive` | 2.1.6 / 1.1.0 / 4.7.1 |
| Window | `window_manager` + `flutter_acrylic` | 0.7.2 / 1.1.4 |
| Icons | Vendored Phosphor fonts (not `phosphor_flutter` pkg) | — |
| Logging | `logging` (local rotating files, 7-day retention) | 1.3.0 |
| Tests | `flutter_test`, Drift in-memory | flutter_lints 6.0.0 |

**Important:** `package:flutter/material.dart` is deprecated in Flutter 3.47+. Everything imports `package:material_ui/material_ui.dart` instead.

---

## 3. Project Structure (feature-first layered)

```
lib/
├── main.dart                          // entry: bootstrap() → runApp
├── app/
│   ├── bootstrap.dart                 // logging, single-instance lock, window config,
│   │                                  //   prepareStartup → ready | failure screen
│   ├── startup_result.dart            // StartupResult + StartupFailure (Freezed)
│   ├── startup_failure_app.dart       // database failure screen (no router, no DB)
│   ├── providers/
│   │   └── data_providers.dart        // hand-written providers: database, paths, clock,
│   │                                  //   ids and one per repository
│   ├── mori_app.dart                  // MaterialApp.router + theme + router
│   ├── router/
│   │   └── app_router.dart            // GoRouter with StatefulShellRoute.indexedStack
│   └── theme/                         // MoriPalette, MoriColors, MoriType, MoriSpacing,
│       │                              // MoriRadii, MoriMotion, MoriTheme
│       └── theme_mode.dart            // ThemeModeController (Riverpod Notifier)
├── core/
│   ├── database/                      // ← DATABASE SCHEMA LIVES HERE
│   │   ├── app_database.dart          // Drift @DriftDatabase class, MigrationStrategy, open()
│   │   ├── connection.dart            // DB path + connection PRAGMAs (DriftNativeOptions.setup)
│   │   ├── pre_migration_backup.dart  // VACUUM INTO backup before open; downgrade guard
│   │   ├── tables/                    // 11 table definitions
│   │   │   ├── app_meta.dart
│   │   │   ├── bookmarks.dart
│   │   │   ├── chapter_state.dart
│   │   │   ├── chapters.dart
│   │   │   ├── library_entries.dart
│   │   │   ├── manga.dart
│   │   │   ├── manga_sources.dart
│   │   │   ├── pages.dart
│   │   │   ├── settings.dart
│   │   │   ├── source_fetch_cache.dart
│   │   │   └── sources.dart
│   │   ├── fts.drift                  // manga_fts virtual table + 3 sync triggers
│   │   └── views/
│   │       └── reading_history.dart   // reading_history (view, not table)
│   ├── logging/
│   │   └── app_logger.dart            // local file logging, rotating 7 days
│   ├── platform/
│   │   └── windows_capabilities.dart  // OS build detection for Mica support
│   ├── l10n/
│   │   └── mori_strings.dart          // all user-visible strings (single lookup)
│   └── utilities/
│       ├── clock.dart                 // Clock + SystemClock (UTC)
│       ├── id_generator.dart          // IdGenerator + UuidV7Generator
│       └── single_instance.dart       // loopback port lock (47821)
├── shared/
│   ├── icons/
│   │   └── mori_icons.dart            // Phosphor glyphs declared directly (vendored fonts)
│   ├── widgets/
│   │   ├── mori_button.dart           // MoriButton (primary/secondary/ghost)
│   │   ├── mori_focus_ring.dart       // MoriFocusRing (2px ring, 4px reserved padding)
│   │   └── mori_page.dart             // MoriPage + MoriEmptyState
│   └── extensions/
├── domain/                            // pure Dart — no Flutter, Drift or Dio
│   ├── commands/
│   │   ├── library_addition.dart      // add-to-library command (ids/clock assigned by repo)
│   │   └── source_link_addition.dart  // attach another source to an existing title
│   ├── entities/                      // manga, source, manga_source, chapter,
│   │                                  // chapter_progress, reader_page, library_entry
│   ├── enums/                         // manga_status, source_kind, manga_source_status,
│   │                                  // library_status (storageValue + parse)
│   ├── exceptions/                    // MoriDataException + typed failures
│   ├── read_models/
│   │   ├── library_item.dart          // manga + entry join result
│   │   ├── library_card_stats.dart    // primary-link card totals/read/unread
│   │   ├── sync_result.dart           // inserted / updated / unchanged counts
│   │   └── duplicate_group.dart       // candidate duplicates + authorsDiffer
│   ├── repositories/                  // library, chapter, source, manga_merge contracts
│   └── value_objects/
│       ├── reading_progress.dart      // (pageIndex, fraction), validated 0..1
│       └── title_normalizer.dart      // duplicate key: case/punctuation/space folded
├── data/
│   ├── chapter_writer.dart            // the one chapter sync path (ids, counts, stats)
│   ├── cover_files.dart               // reference-checked, best-effort cover deletion
│   ├── mappers/                       // Drift rows/companions ↔ domain entities (JSON,
│   │                                  // epoch millis, enum storage values)
│   └── repositories/                  // DriftLibraryRepository, DriftChapterRepository,
│                                      // DriftSourceRepository, DriftMangaMergeRepository
│   ├── dev/demo_data.dart             // MORI_DEMO seeder (debug only)
│   └── features/
│       ├── home/presentation/home_screen.dart       // empty state
│       └── library/
│           ├── application/library_providers.dart   // tab/sort/search/continue providers
│           ├── presentation/library_screen.dart     // layout B (grid, rail, tabs)
│           ├── presentation/library_dialogs.dart    // remove/unlink confirmations, sources
│           └── presentation/widgets/
│               ├── library_card.dart                // card + context menu
│               ├── library_cover.dart               // cover image/tint fallback
│               └── continue_reading_card.dart       // 260×98 rail card
```

**Generated code** (`.g.dart`, `.freezed.dart`) is produced by `build_runner` and is gitignored (not committed).

---

## 4. Database Schema (focus of review)

All tables live under `lib/core/database/tables/`. The database class is `lib/core/database/app_database.dart`.

### 4.1 Connection settings (`docs/DATABASE.md` §2)

**Database file:** `%LOCALAPPDATA%\MORI\mori.sqlite` — the folder name is the code
constant `kDataFolderName`, and `resolveDataDirectory()` creates it if missing. If
`LOCALAPPDATA` is missing/empty or the platform is not Windows, the data root falls back
to `getApplicationSupportDirectory()`. Passed as `DriftNativeOptions.databasePath` — not
drift_flutter's default Documents folder.

Connection-level PRAGMAs run in `DriftNativeOptions.setup`
(`applyConnectionPragmas` in `connection.dart`), before migrations:

```sql
PRAGMA journal_mode = WAL;
PRAGMA synchronous = NORMAL;
PRAGMA busy_timeout = 5000;
PRAGMA temp_store = MEMORY;
```

`foreign_keys` runs in Drift's `beforeOpen` (after migrations), Drift's documented
pattern:

```sql
PRAGMA foreign_keys = ON;
```

**Critical:** `foreign_keys = ON` is easy to forget and silently disables every `ON DELETE CASCADE`. A startup test asserts it.

**Safe open:** `AppDatabase.open()` runs `backupIfUpgrading` first. An older file is
copied with `VACUUM INTO` to `<data root>/backups/pre-migration-v<from>.db`; a newer file
throws `DatabaseTooNewException` and is never opened. Backups are **kept** after a
successful migration and pruned at startup when older than 14 days (only files matching
`pre-migration-v*.db`, by modified time; a pruning failure is logged and never blocks
launch). `open()` accepts `dataDirectory`, `now` and a `@visibleForTesting targetVersion`.

**Schema lock:** `drift_schemas/drift_schema_v1.json` plus
`test/generated_migrations/` are committed; `schema_lock_test.dart` rebuilds a fresh
database and compares it to the snapshot with `SchemaVerifier` (strict). `manga_fts` and
its triggers are in the snapshot because they are declared in
`lib/core/database/fts.drift`. Until 1.0 a schema change regenerates the snapshot in the
same commit; after that v1 is frozen.

### 4.2 `manga` — the user's canonical title

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | uuidv7 |
| `title` | TEXT NOT NULL | snapshot at add-time |
| `alt_titles` | TEXT NOT NULL DEFAULT `'[]'` | JSON array |
| `description` | TEXT | nullable |
| `author` | TEXT | nullable |
| `artist` | TEXT | nullable |
| `genres` | TEXT NOT NULL DEFAULT `'[]'` | JSON array |
| `status` | TEXT NOT NULL DEFAULT `'unknown'` | unknown\|ongoing\|completed\|hiatus\|cancelled |
| `year` | INTEGER | nullable |
| `cover_path` | TEXT | local file, downloaded at add-time |
| `cover_url` | TEXT | remote fallback only |
| `cover_color` | INTEGER | dominant ARGB for placeholder tint |
| `created_at` | INTEGER NOT NULL | epoch millis, UTC |
| `updated_at` | INTEGER NOT NULL | epoch millis, UTC |

**Rule:** Remote metadata is snapshotted at add-time including the cover file. If the source dies, the library still renders.

**CHECK constraints:** `status` enum, `json_valid(alt_titles)`, `json_valid(genres)`.

### 4.3 `sources` — installed adapters

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | `'local'`, `'mangadex'`, `'js:example.org'` |
| `display_name` | TEXT NOT NULL | |
| `version` | TEXT NOT NULL | |
| `kind` | TEXT NOT NULL | `builtin\|local\|extension` |
| `lang` | TEXT NOT NULL DEFAULT `'all'` | |
| `enabled` | BOOLEAN NOT NULL DEFAULT 1 | `1=true`, `0=false` |
| `config` | TEXT NOT NULL DEFAULT `'{}'` | JSON, adapter-owned |
| `installed_at` | INTEGER NOT NULL | epoch millis |
| `updated_at` | INTEGER NOT NULL | epoch millis |

**Rule:** `enabled = 0` never cascades — it only hides the source from Browse. An
install/update upserts metadata only (`display_name`, `version`, `kind`, `lang`, `config`,
`updated_at`) and never rewrites `enabled` or `installed_at`, so updating an adapter cannot
silently re-enable a source the user switched off. `ensureBuiltinSources()` registers
`local` ("Local Files") and `mangadex` ("MangaDex") insert-only at startup.

**CHECK constraints:** `kind` enum, `json_valid(config)`.

### 4.4 `manga_sources` — one series, N source records

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | |
| `manga_id` | TEXT NOT NULL | REFERENCES `manga(id)` ON DELETE CASCADE |
| `source_id` | TEXT NOT NULL | REFERENCES `sources(id)` ON DELETE RESTRICT |
| `source_manga_key` | TEXT NOT NULL | source's key for this series |
| `source_url` | TEXT | nullable |
| `source_title` | TEXT | title as the source spells it |
| `latest_chapter_number` | REAL | for Updates detection |
| `chapter_count` | INTEGER | |
| `status` | TEXT NOT NULL DEFAULT `'ok'` | ok\|stale\|unavailable |
| `last_synced_at` | INTEGER | nullable |

**Constraint:** `UNIQUE (source_id, source_manga_key)`

**Key design point:** `chapters` hangs off `manga_sources`, not `manga`. One series on three sources has three different chapter lists, numbering schemes, and page counts.

`chapter_count`, `latest_chapter_number` and `last_synced_at` are refreshed by every
chapter write and describe what the library holds, including chapters retained after they
disappeared upstream.

Deleting a `source` is restricted (`ON DELETE RESTRICT`) — sources are disabled (`enabled = 0`) or marked unavailable, never deleted. This enforces rule 3: removing a source never deletes library data.

**CHECK constraint:** `status` enum.

### 4.5 `chapters`

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | |
| `manga_source_id` | TEXT NOT NULL | REFERENCES `manga_sources(id)` ON DELETE CASCADE |
| `source_chapter_key` | TEXT NOT NULL | source's chapter key |
| `number` | REAL | parsed; null if unparseable |
| `number_display` | TEXT NOT NULL | `'12.5'`, `'Oneshot'`, `'Extra 1'` |
| `title` | TEXT | nullable |
| `volume` | TEXT | nullable |
| `lang` | TEXT | nullable |
| `page_count` | INTEGER | nullable |
| `published_at` | INTEGER | nullable |
| `fetched_at` | INTEGER NOT NULL | epoch millis |

**Constraint:** `UNIQUE (manga_source_id, source_chapter_key)`

**Rule:** Keep both `number` and `number_display`. Sorting needs a number; display needs the original.

### 4.6 `pages` — dimension cache

| Column | Type | Notes |
|---|---|---|
| `chapter_id` | TEXT NOT NULL | part of composite PK; REFERENCES `chapters(id)` ON DELETE CASCADE |
| `page_index` | INTEGER NOT NULL | part of composite PK |
| `url` | TEXT NOT NULL | |
| `headers` | TEXT NOT NULL DEFAULT `'{}'` | JSON; Referer etc. |
| `width` | INTEGER | nullable |
| `height` | INTEGER | nullable |
| `byte_size` | INTEGER | nullable |
| `fetched_at` | INTEGER | nullable |

**Constraint:** `PRIMARY KEY (chapter_id, page_index)`

**CHECK constraint:** `json_valid(headers)`.

**Rule:** Rows written only after a chapter is opened. `width`/`height` fill in on first load — enables double-page spread layout without layout jump. A re-resolve merges by `(chapter_id, page_index)`: same URL keeps the measurement, a changed URL clears it, and indexes that vanished are deleted. `setPageDimensions` records a measurement and rejects non-positive values.

### 4.7 `library_entries` — one per manga, not per source

| Column | Type | Notes |
|---|---|---|
| `manga_id` | TEXT PK | REFERENCES `manga(id)` ON DELETE CASCADE |
| `status` | TEXT NOT NULL DEFAULT `'plan_to_read'` | reading\|completed\|on_hold\|plan_to_read\|dropped |
| `is_favorite` | BOOLEAN NOT NULL DEFAULT 0 | `1=true`, `0=false` |
| `sort_order` | INTEGER | manual ordering; null = auto |
| `notes` | TEXT | nullable |
| `added_at` | INTEGER NOT NULL | epoch millis |
| `last_read_at` | INTEGER | nullable |

**Rule:** The library is a set of titles, not source entries. One series followed on two sources = one library card. `last_read_at` is written in the same transaction as chapter progress (chapter → `manga_sources` → `manga`); there is no separate `recordRead` call that can lag.

**CHECK constraint:** `status` enum.

### 4.8 `chapter_state` — progress and read status

| Column | Type | Notes |
|---|---|---|
| `chapter_id` | TEXT PK | REFERENCES `chapters(id)` ON DELETE CASCADE |
| `is_read` | BOOLEAN NOT NULL DEFAULT 0 | `1=true`, `0=false` |
| `last_page_index` | INTEGER | nullable |
| `progress_fraction` | REAL | 0.0–1.0 within chapter, relative (never pixel offset) |
| `updated_at` | INTEGER NOT NULL | epoch millis |

**CHECK constraint:** `progress_fraction BETWEEN 0 AND 1` (or NULL), `is_read IN (0, 1)`.

**Rule:** One row per chapter, created on first open. Absence = unread. `is_read` is set when the reader reaches the last page or the user marks the chapter read. "In progress" = row exists, `is_read = 0`, `progress > 0`. Read state is **sticky**: `saveProgress` ORs the flag with the stored value, so a debounced write racing "mark read" cannot unread a chapter; `setRead(false)` deletes the row and is the only way back. Writes are debounced (~500ms) and flushed on chapter close + window close.

The full set of repository invariants is in `docs/DATABASE.md` §3.13; the tests under
`test/data/repositories/` assert them.

### 4.9 `reading_history` — view, not a table

Joins `chapter_state` → `chapters` → `manga_sources`. The view exposes exactly these columns, in order: `chapter_id`, `manga_source_id`, `manga_id`, `last_page_index`, `progress_fraction`, `is_read`, `read_at`.

`read_at` is declared as a named expression in the `View` class (`Expression<int> get readAt => chapterState.updatedAt;`), so the generated data class field is `readAt` and `PRAGMA table_info('reading_history')` reports `read_at` — there is no `updated_at` column.

**Order by `read_at DESC` for the History screen.**

### 4.10 `bookmarks`

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | |
| `chapter_id` | TEXT NOT NULL | REFERENCES `chapters(id)` ON DELETE CASCADE |
| `page_index` | INTEGER NOT NULL | |
| `note` | TEXT | nullable |
| `thumbnail_path` | TEXT | optional local thumb |
| `created_at` | INTEGER NOT NULL | epoch millis |

Bookmarks for a title are found by joining `chapters` → `manga_sources`.

### 4.11 `settings` — typed key/value

| Column | Type | Notes |
|---|---|---|
| `key` | TEXT PK | |
| `value` | TEXT NOT NULL | |
| `updated_at` | INTEGER NOT NULL | epoch millis |

**Note:** Window geometry lives here too (`window.x`, `window.y`, `window.w`, `window.h`, `window.maximized`, `sidebar.collapsed`). Must be validated against connected monitors on restore.

### 4.12 `source_fetch_cache`

| Column | Type | Notes |
|---|---|---|
| `cache_key` | TEXT PK | sha256(source_id + method + url + body) |
| `source_id` | TEXT NOT NULL | |
| `url` | TEXT NOT NULL | |
| `status_code` | INTEGER NOT NULL DEFAULT 0 | |
| `etag` | TEXT | nullable |
| `last_modified` | TEXT | nullable |
| `content_type` | TEXT | nullable |
| `body_path` | TEXT | file under `cache/http/` for bodies > 64KB |
| `body_inline` | TEXT | inline for small bodies |
| `fetched_at` | INTEGER NOT NULL | epoch millis |
| `expires_at` | INTEGER | nullable |

### 4.13 `app_meta`

| Column | Type | Notes |
|---|---|---|
| `key` | TEXT PK | |
| `value` | TEXT NOT NULL | |

**Keys:** `install_id`, `first_run_at`, `last_backup_at`, `last_update_check_at`.

**Note:** Schema version is tracked by Drift via `PRAGMA user_version` — not stored in `app_meta`.

### 4.14 `manga_fts` — FTS5 search index (not a Drift table)

`manga_fts` is an ordinary FTS5 virtual table declared in
`lib/core/database/fts.drift` (imported via `@DriftDatabase(include: {...})`), so drift
models it as a `VirtualTableInfo` and `drift_dev schema dump` includes it. `build.yaml`
enables the `fts5` and `json1` sql modules for the analyzer.

| Column | Indexed | Source |
|---|---|---|
| `manga_id` | `UNINDEXED` | `manga.id` |
| `title` | yes | `manga.title` |
| `alt_titles` | yes | `group_concat(value, ' ')` over `json_each(manga.alt_titles)` |
| `author` | yes | `manga.author` |
| `description` | yes | `manga.description` |

Tokenizer: `unicode61 remove_diacritics 2` (so "pokemon" matches "Pokémon").

**Triggers (all `IF NOT EXISTS`, created in `onCreate` after `Migrator.createAll()`):**

- `manga_fts_ai` — `AFTER INSERT ON manga`: insert the new search row.
- `manga_fts_au` — `AFTER UPDATE OF title, alt_titles, author, description ON manga`:
  delete by `manga_id`, then insert the new row. Narrow column list, so cover /
  `updated_at` writes do not reindex.
- `manga_fts_ad` — `AFTER DELETE ON manga`: delete by `manga_id`.

Deliberately **not** external-content: `manga` has a `TEXT` primary key, and the
`content='manga'` / `content_rowid='rowid'` design can desync after `VACUUM`.

Test coverage lives in `test/core/database/fts_test.dart`: FTS5 availability, insert
(title / alt title / author), diacritic folding, update (old term gone, new term
found), non-searchable updates leave results unchanged, delete, and `VACUUM` stability.

---

## 5. Key Architectural Invariants (`AGENTS.md` §2)

1. **The reader never imports a source.** It consumes `ReaderPage` values only.
2. **Removing a source never deletes library data.** Disable and mark unavailable; never cascade into `manga`, `chapters`, `chapter_state`, or `bookmarks`.
3. **MORI ids are UUIDv7 text.** Remote ids are stored, never used as primary keys.
4. **Remote metadata is snapshotted at add-time**, including the cover file.
5. **No network call outside the source layer**, and every one goes through the host HTTP client.
6. **No telemetry, analytics, or crash reporting.** Logs are local files only.
7. **Design tokens only.** No hardcoded colours, radii, durations, or spacing in feature code.

---

## 6. What's Done vs Pending

### Done (versions `0.1.0` → `0.6.6`)

- Docs: `docs/DESIGN.md`, `docs/DATABASE.md`, `docs/SOURCES.md`, `AGENTS.md`, `CHANGELOG.md`
- Flutter Windows project scaffolded, 21 pinned deps
- Full design-token layer (palette, semantic colours, type, spacing, radii, motion, theme)
- `bootstrap()` with local logging, single-instance port lock, window geometry
- Custom title bar + collapsible sidebar (240px ↔ 68px) + `StatefulShellRoute.indexedStack`
- Keyboard shortcuts: `Ctrl+1..5`, `Ctrl+B`, `Ctrl+,`
- Mica / solid fallback via `WindowsCapabilities`
- MoriButton, MoriFocusRing, MoriPage, MoriEmptyState (introduced in 671cede `feat(app): 0.3.0 shell` for MoriFocusRing/MoriPage and 463f535 for MoriButton — not 0.1–0.4)
- HomeScreen and LibraryScreen (empty states only)
- **Drift database schema (11 tables + reading_history view + manga_fts FTS5 index)**
  - `manga_fts` is an ordinary FTS5 table (not external-content) kept in sync by three
    triggers; declared in `lib/core/database/fts.drift` so drift owns it as schema
  - `manga_sources.source_id` uses `ON DELETE RESTRICT` (invariant #2 — removing a source never deletes library data)
  - FK indexes: `idx_manga_sources_manga`, `idx_bookmarks_chapter`, `idx_chapters_ms`, `idx_chapters_lang`, `idx_chapter_state_upd`, `idx_library_status`, `idx_library_added`, `idx_fetch_cache_expiry`, `idx_manga_title`
  - CHECK constraints: `manga.status`, `manga.alt_titles`, `manga.genres`, `sources.kind`, `sources.config`, `sources.enabled`, `manga_sources.status`, `library_entries.status`, `library_entries.is_favorite`, `chapter_state.progress_fraction`, `chapter_state.is_read`, `pages.headers`, `pages.page_index`, `bookmarks.page_index`
  - Schema version tracked via Drift's `PRAGMA user_version` (not duplicated in `app_meta`)
  - **Index-existence test** asserts the exact set of nine `idx_*` indexes and, via `PRAGMA index_info`, their column order matches `docs/DATABASE.md` §5
- **Safe open** (`AppDatabase.open()`): `%LOCALAPPDATA%\MORI\mori.sqlite` (constant `kDataFolderName`, documented fallback), connection PRAGMAs in `DriftNativeOptions.setup`, pre-open `VACUUM INTO` backup, downgrade refusal (`DatabaseTooNewException`), and 14-day backup pruning that never blocks launch
- **Schema lock**: `drift_schemas/drift_schema_v1.json` + `test/generated_migrations/` committed; `schema_lock_test.dart` validates a fresh database against v1 with strict `SchemaVerifier` (covers `manga_fts` and its triggers)
- **Domain + Drift repository layer (0.5.0)**:
  - `lib/domain/` holds Freezed entities, read models, commands and the plain-data value
    objects, plus enums, `ReadingProgress`, typed exceptions and four repository
    interfaces. `ReadingProgress` and `TitleNormalizer` stay hand-written.
  - A test enforces that no domain file imports Flutter, Drift, Dio, `lib/data` or
    `lib/features`, and that the only external package import is
    `package:freezed_annotation/freezed_annotation.dart`.
  - `UuidV7Generator` + `Clock` in `lib/core/utilities/`; repositories take both so writes
    are deterministic in tests.
  - `DriftLibraryRepository`: joined library stream with shelf/favourite filters and
    `LibrarySort` (`title`, `recentlyAdded`, `recentlyRead`, `manual`), transactional add,
    `unlinkSource` (one link's cascade without touching the title), `reorder` (manual
    `sort_order` in one transaction), entry updates, cascade remove, and FTS `search`
    over escaped input returned in rank order.
  - `DriftChapterRepository`: chapter upsert by source key that preserves ids, progress and
    bookmarks; progress writes stamped from the clock; atomic page-list replacement.
  - `DriftSourceRepository`: install/update, enable/disable, and removal refused while any
    title still references the source (`SourceInUseException`).
  - `DriftMangaMergeRepository`: duplicate groups by normalised title only; merge moves
    source records, keeps chapters/progress, and fills the kept title's missing metadata
    from the duplicate without overwriting anything.
- **Data-layer fixups (0.5.1)**:
  - `lib/data/chapter_writer.dart` is the single chapter sync path used by `add`,
    `linkSource` and `upsertChapters`: upsert by `(manga_source_id, source_chapter_key)`,
    keep ids, never delete missing chapters, reject duplicate keys before writing, refresh
    the source's counts and `last_synced_at`, and return `SyncResult`.
  - Source upserts write metadata columns only; `ensureBuiltinSources()` is insert-only.
  - `linkSource` attaches a second source to an existing title idempotently and throws
    `LibraryEntryExistsException` (carrying the owning manga id) on a key conflict.
  - `saveProgress` ORs `is_read` and stamps `library_entries.last_read_at` in the same
    transaction; `setRead(false)` deletes the row; `recordRead` is removed.
  - `replacePages` merges by page index and preserves dimensions for unchanged URLs;
    `setPageDimensions` validates and records measurements.
  - `findDuplicateGroups` returns `DuplicateGroup{items, authorsDiffer}` grouped by
    `normalizeTitle` only; `merge` unions alt titles (including the duplicate's own title
    when it differs), combines library entries, fills the kept title's missing metadata
    from the duplicate, and deletes the duplicate cover only if nothing else references it.
  - `lib/data/cover_files.dart` deletes unreferenced covers after commit, best effort.
- **Freezed domain models (0.5.2)**:
  - Entities, read models, commands and the plain-data value objects are Freezed classes
    with value equality, `copyWith`, and `List`/`Map` fields compared by value. Field
    names, types, nullability and named constructor parameters are unchanged, so every
    mapper, repository and test compiles as before.
  - `ReadingProgress` stays hand-written: its constructor validates the page index and
    fraction, and it already had value equality.
  - The purity guard allows exactly one package import
    (`package:freezed_annotation/freezed_annotation.dart`) and is factored into
    `findDomainViolations(Directory root)`, with synthetic-directory tests for drift,
    a different Freezed URI, an outward relative import, `dart:ui` and `part` directives.
  - A repository-level test asserts two consecutive library reads are `==`
    `List<LibraryItem>` values, so unchanged rows do not force UI rebuilds.
- **Library completion (0.5.3)**:
  - `unlinkSource(mangaSourceId)` deletes one source record in a transaction; the schema
    cascades that link's chapters, pages, progress and bookmarks. The manga row, the
    library entry and other links survive. Unknown ids throw `EntityNotFoundException`.
  - Merge metadata is fill-nulls-only: null/blank strings, empty genre lists, an `unknown`
    status and a missing cover (both path and url blank) are filled from the duplicate;
    existing values, `title` and `created_at` are never changed. The cover is adopted as a
    unit, and its file is kept because the kept row now references it.
  - `watchLibrary` takes `LibrarySort` (default `recentlyRead`), keeping shelf/favourite
    filters; `reorder` rewrites manual `sort_order` in one transaction and rolls back on an
    unknown id.
  - `buildFtsMatchQuery` quotes and escapes free text, prefixes only the last token, and
    returns `null` when nothing searchable remains. `LibraryRepository.search` binds that
    string to a parameterised `manga_fts MATCH`, orders by rank and returns library cards
    only.
  - `ensureBuiltinSources` wraps its find/insert loop in one transaction.
- **Reader-side data (0.5.4)**:
  - `DriftBookmarkRepository`: `add` is idempotent per `(chapterId, pageIndex)` (the schema
    has no unique index), updates only the supplied note/thumbnail values, validates the
    page index and the chapter, and `watchForManga` joins `chapters` → `manga_sources`
    newest first. Deleting a chapter, or unlinking its source, cascades its bookmarks.
  - `DriftHistoryRepository`: `watchRecent` and `watchContinueReading` read the
    `reading_history` view. Continue Reading returns one row per library title — resuming
    an unread chapter, advancing to a higher-numbered chapter in the same link, or staying
    on a finished last chapter — ordered by the latest touch. There is deliberately no
    clear-history method: the view is derived from `chapter_state`.
  - `pageCacheStatus` (pure) plus `ChapterRepository.pageCacheStatus(chapterId)`: `missing`
    without pages, `stale` on a page-count mismatch or when the chapter is newer than its
    oldest page, never stale for age on local sources, otherwise stale at the source TTL
    (`sources.config.pageUrlTtlMinutes`, default 15 minutes; bad config falls back).
  - `DriftFetchCacheRepository`: bodies up to 64 KiB of valid UTF-8 inline, larger or binary
    bodies under `cache/http`, and an ordered sweep (expired rows, orphan `.bin` files,
    dangling rows, oldest-first eviction under a 256 MiB cap) that never follows a
    `body_path` outside the cache directory.
- **Wiring and startup (0.5.5)**:
  - `lib/app/providers/data_providers.dart` holds hand-written Riverpod providers (no code
    generation): `appDatabaseProvider` and `dataPathsProvider` throw a `StateError` unless
    overridden at startup, `clockProvider` and `idGeneratorProvider` have production
    defaults, and one provider wraps each repository (library, chapter, source, merge,
    bookmark, history, fetch cache).
  - `prepareStartup({required DataPaths paths, Clock? clock})` opens the database, runs
    `ensureBuiltinSources`, and sweeps the fetch cache best-effort (a failure is logged and
    never blocks). It returns `StartupResult.ready(database)` or
    `StartupResult.failed(StartupFailure)`: `databaseTooNew` for a file written by a newer
    build, `cannotOpen` for anything else. Both are logged.
  - `bootstrap()` starts logging first, then takes the single-instance lock, configures the
    window, and calls `prepareStartup`. Success runs `MoriApp` with database and path
    overrides; failure runs `StartupFailureApp`, which needs no database and no router.
  - `DataPaths` is the single source for `<root>/mori.sqlite`, `backups/`, `cache/http/` and
    `logs/`. `AppLogger.init` takes the log directory, so logs live under `<root>/logs`
    (rotated daily, seven days retained). Old Roaming logs are left untouched.
  - `MoriButton` (`lib/shared/widgets/mori_button.dart`) is the first shared button: all
    eight `DESIGN.md` §8 states, tokens only, keyboard activation and a focus ring.
  - The failure screen shows the reason, the database path in selectable text, and Copy path
    and Quit buttons. Widget tests render both failure kinds and check keyboard focus and no
    overflow at 1100 px width / 150% text scale.
- Tests: 330 total - includes 9 `manga_fts`, 7 backup, 1 connection, 11 `open()`, 1 schema
  lock, 120+ repository (including rollback/atomicity), 100,000-id UUIDv7 uniqueness,
  19 domain equality cases, 7 domain purity cases, 19 `buildFtsMatchQuery` cases, 11
  library-search cases, 10 library sort/unlink/reorder cases, 13 bookmark cases, 11
  history/continue cases, 7 page-cache freshness cases, 11 pure page-cache cases, 5 page
  TTL cases, 19 fetch-cache cases, 2 logger cases, 3 provider cases, 5 startup cases and
  5 failure-screen widget cases, plus 7 card-statistics tests, 2 demo-seeder tests and
  6 library-screen widget tests (loaded grid/badges, shelf/favourites, search
  replace/clear, remove confirmation/Cancel/Confirm, unread-vs-total pill, and 1100px/
  150% no-overflow)

### 0.6.0 — Library screen (layout B)

- **Data:** `LibraryCardStats` (Freezed: `mangaId`, `totalChapters`, `readChapters`,
  `unreadChapters`, `fractionRead`) and `DriftLibraryRepository.watchCardStats()` — one
  reactive `customSelect` grouped by source link, then primary-link selection in Dart
  (most chapters, ties by smallest id). Titles with no links/chapters report 0.
  `docs/DATABASE.md` §3.13 rule 16 and the §10 cross-source note carry the rule; summing
  sources is explicitly not implemented.
- **Providers** (`lib/features/library/application/library_providers.dart`, hand-written
  Riverpod, no code generation): `libraryItemsProvider` (unfiltered, sorted),
  `cardStatsProvider`, `continueReadingProvider` (`limit: 20`), `libraryTabProvider` +
  `LibraryTabNotifier` (reading, planToRead, completed, onHold, dropped, favourites;
  favourites = every shelf with `isFavorite`), `librarySortProvider` (title,
  recentlyAdded, recentlyRead; default recentlyRead; no manual order in the UI),
  `librarySearchProvider` (query text + 250 ms debounce, injectable duration),
  `librarySearchResultsProvider`, and `readerNavigatorProvider` (default SnackBar +
  log; interface for the reader).
- **Screen:** one `CustomScrollView` with a fixed header, Continue Reading rail (260×98),
  a 40px tab row with exact counts, and a `SliverGrid.extent` grid (120–140px, 18px gaps,
  120:170 cover). Cards cover default/hover/focus/pressed/selected/disabled/loading/error
  via tokens and the 2px/4px focus ring; the context menu opens on right click and
  Menu/Shift+F10 with shelf submenu, favourite toggle, Sources… and a Cancel-focused
  remove/unlink confirmation. Search replaces the tab view with ranked results and a
  “N results for “x”” heading; clearing returns to the tab. Empty/loading/error states
  use `mori_strings.dart` only.
- **Demo:** `lib/dev/demo_data.dart` seeds ten fictional titles (5–140 chapters, three
  favourites, two multi-link titles, one fully read, one untouched) through repositories
  in `%LOCALAPPDATA%\MORI-demo`, idempotent, debug-only via
  `kDebugMode && const bool.fromEnvironment('MORI_DEMO')`. Release builds cannot reference
  it. Documented in `AGENTS.md` as
  `flutter run -d windows --dart-define=MORI_DEMO=true`.
- **Tests added:** `test/data/repositories/library_card_stats_test.dart` (single link,
  larger/tie primary link, zero chapters, orphan after unlink, sticky read, reactivity
  after `setRead`/`saveProgress`), `test/dev/demo_data_test.dart` (idempotent seed, ten
  titles, three favourites, stats), and `test/widget/library_screen_test.dart` (loaded
  grid/badges/bars, shelf + favourites filtering, search replace/clear, remove
  confirmation + Cancel no-op + Confirm removal, unread-vs-total pill, 1100px/150%
  no-overflow).

### 0.6.1 – 0.6.6

- **Library tests:** 18 screen-level tests (sorts, debounced search, empty states,
  context menu, Move to shelf, continue activation), a fixed-data harness with recording
  repository fakes and 20 more tests (continue row, Sources/Unlink, failure SnackBars,
  keyboard, settle regressions), and a real-repository debounce test. 363 tests in total.
- **Library fix:** a Continue Reading card for a chapter opened but never scrolled has no
  saved progress fraction; it rendered an indeterminate bar that animated forever and
  hung `pumpAndSettle`. It now shows zero progress.
- **Repository:** CI on `windows-latest` with a pinned Flutter SDK and pinned action
  SHAs, a pull request template, issue forms, `CONTRIBUTING.md`, `SECURITY.md`, a
  public-ready `README.md`, and a `.gitattributes` line-ending policy.
- **Licence:** Apache License 2.0 with a `NOTICE` file. The git history was rewritten so
  every commit uses the maintainer's GitHub noreply identity.

### Pending

- Browse, Updates, History and Settings are `PendingSection` placeholders; only Home and
  Library have real feature code
- Reader screen (vertical + paged, no sidebar/chrome); activation currently shows
  "The reader is not available yet."
- Source adapters: Local Files CBZ/ZIP + MangaDex
- Bookmark, history and continue-reading screens (data layer exists)
- Backup/restore (`.moribackup` zip format)
- Manual drag reordering (`manual` sort is repository-only; the UI does not offer it)
- Cross-source card aggregation (design note only; primary link is the 0.6.0 rule)
- Geist/Geist Mono font bundling
- `MoriShape` continuous corners (currently `BorderRadius` stopgap)
- `THIRD_PARTY_NOTICES.md` with dependency licence texts (`docs/DESIGN.md` §11)

---

## 7. Build & Test Commands

```powershell
# Prepend Flutter to PATH (required in this environment)
$env:Path = "C:\src\flutter\bin;$env:Path"

# Get dependencies
flutter pub get

# Generate Drift/Freezed/JSON code
dart run build_runner build

# Analyze (must be clean before commit)
flutter analyze

# Run tests (363 passing)
flutter test

# Build Windows debug
flutter build windows --debug

# Run the app
flutter run -d windows
```

**Environment gotchas:**
- `sqlite3` is now a **direct** dependency, pinned exactly to `3.9.2` (the version already resolved transitively). It is needed for `VACUUM INTO` in `pre_migration_backup.dart` and for the raw `Database` type in `connection.dart`. Do not let the version drift.
- `build.yaml` enables the `fts5` and `json1` sql modules for `drift_dev`; without them the analyzer rejects `lib/core/database/fts.drift`.
- After any schema change run **both** `dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/` and `dart run drift_dev schema generate drift_schemas/ test/generated_migrations/`, or `schema_lock_test.dart` fails.
- `sqlite3_flutter_libs` is EOL (`0.6.0+eol`). SQLite ships via `sqlite3` 3.x native assets from `drift_flutter`. Do not re-add it.
- `riverpod_lint`/`custom_lint` are unusable against Riverpod 3.5.0 (`analyzer_plugin` conflict). Dropped.
- `window_manager` 0.7 is a rewrite on `nativeapi`: use `WindowManager.instance.getCurrent()`, not `windowManager` singleton or `WindowOptions`.
- `flutter_secure_storage` is deferred — needs C++ ATL component (`Microsoft.VisualStudio.Component.VC.ATL`) which is not installed on this machine.
- The `phosphor_flutter` package no longer compiles on Flutter 3.50 (subclasses `final class IconData`). Icons are vendored as font files + declared in `lib/shared/icons/mori_icons.dart`.

---

## 8. Changelog Rule (mandatory)

Every commit must produce a new version entry in `CHANGELOG.md` in the same commit. Format:

```
## [0.X.Y] - YYYY-MM-DD
### Added
- ...
### Changed
- ...
### Fixed
- ...
```

Never edit or delete a released entry. Bump `version:` in `pubspec.yaml` to match.

---

## 9. Review Checklist (per `AGENTS.md` §7 Definition of Done)

- [ ] `flutter analyze` clean, `dart format` applied
- [ ] New logic has a unit test; new widget has a widget or golden test
- [ ] No new dependency without a note in the commit body explaining why
- [ ] Eight states implemented for new interactive components
- [ ] Empty/loading/error/loaded implemented for new collection surfaces
- [ ] Works at 1100px width and at 150% display scaling
- [ ] Keyboard reachable, focus ring visible, tooltip present if icon-only
- [ ] `CHANGELOG.md` has a new version entry; `pubspec.yaml` version matches
- [ ] Relevant doc updated (`DESIGN.md`, `DATABASE.md`, or `SOURCES.md`)

---

## 10. Key Files for Review

| File | Purpose |
|---|---|
| `lib/core/database/app_database.dart` | Drift database class + MigrationStrategy + `open()` |
| `lib/core/database/connection.dart` | Data root (`kDataFolderName`), DB path, connection PRAGMAs |
| `lib/core/database/pre_migration_backup.dart` | `VACUUM INTO` backup, downgrade guard, 14-day pruning |
| `lib/core/database/fts.drift` | `manga_fts` virtual table + 3 sync triggers |
| `drift_schemas/drift_schema_v1.json` | Frozen v1 schema snapshot (schema lock) |
| `test/generated_migrations/` | `SchemaVerifier` helper generated from the snapshot |
| `lib/domain/repositories/*.dart` | Repository contracts (pure Dart) |
| `lib/domain/value_objects/reading_progress.dart` | `(pageIndex, fraction)` validation |
| `lib/domain/value_objects/title_normalizer.dart` | duplicate key: case/punctuation/space folded |
| `lib/domain/read_models/*.dart` | `LibraryItem`, `SyncResult`, `DuplicateGroup` |
| `lib/data/chapter_writer.dart` | the single chapter sync path (ids, counts, stats) |
| `lib/data/cover_files.dart` | reference-checked, best-effort cover deletion |
| `lib/data/repositories/*.dart` | Drift implementations, transactions and cascade rules |
| `lib/data/mappers/*.dart` | Row/companion ↔ entity mapping (JSON, epoch millis, enums) |
| `lib/core/utilities/clock.dart` | UTC wall clock seam |
| `lib/core/utilities/id_generator.dart` | UUIDv7 generator |
| `lib/core/database/tables/*.dart` | 11 individual table definitions |
| `lib/core/database/views/reading_history.dart` | reading_history view definition |
| `lib/app/router/app_router.dart` | GoRouter + StatefulShellRoute.indexedStack |
| `lib/app/bootstrap.dart` | Logging, single-instance lock, window config, `prepareStartup` |
| `lib/app/startup_result.dart` | `StartupResult` + `StartupFailure` (Freezed) |
| `lib/app/startup_failure_app.dart` | Failure screen shown instead of the app |
| `lib/app/providers/data_providers.dart` | Hand-written providers for DB, paths and repositories |
| `lib/app/theme/*.dart` | Design tokens (palette, colours, type, spacing, radii, motion) |
| `lib/shared/widgets/mori_button.dart` | MoriButton component |
| `lib/shared/widgets/mori_focus_ring.dart` | MoriFocusRing component |
| `lib/shared/icons/mori_icons.dart` | Vendored Phosphor icon constants |
| `lib/core/l10n/mori_strings.dart` | All user-visible strings |
| `lib/core/platform/windows_capabilities.dart` | OS build detection (Mica support) |
| `lib/core/utilities/single_instance.dart` | Loopback port lock |
| `docs/DATABASE.md` | Normative database contract |
| `docs/DESIGN.md` | Normative design contract |
| `docs/SOURCES.md` | Source adapter contract |
| `docs/prompts/0.5.1-data-layer-fixups.md` | the 0.5.1 brief, verbatim |
| `AGENTS.md` | Agent/human contributor instructions |
| `CHANGELOG.md` | Versioned changelog (append-only) |
| `pubspec.yaml` | Pinned dependencies + version |
