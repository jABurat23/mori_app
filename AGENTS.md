# AGENTS.md

Instructions for AI coding agents and human contributors working on MORI.

**Read these in order before writing code:**

1. `docs/DESIGN.md` — visual contract (tokens, motion, component states)
2. `docs/DATABASE.md` — schema contract
3. `docs/SOURCES.md` — source adapter contract
4. `CHANGELOG.md` — what has been built so far

If a task conflicts with one of those documents, stop and raise it. The documents win
over convenience.

---

## 1. What MORI is

A standalone **Windows desktop** manga/manhwa reader. Flutter + Dart. Local-first,
no accounts, no backend. Custom design system — not Material defaults.

**Tagline:** *Your library. Your pace.*

---

## 2. Non-negotiables

These are architectural invariants. Violating one is a bug even if the code runs.

1. **The reader never imports a source.** It consumes `ReaderPage` values only.
2. **Removing a source never deletes library data.** Disable and mark unavailable; never
   cascade into `manga`, `chapters`, `chapter_state`, or `bookmarks`.
3. **MORI ids are UUIDv7 text.** Remote ids are stored, never used as primary keys.
4. **Remote metadata is snapshotted at add-time**, including the cover file.
5. **No network call outside the source layer**, and every one goes through the host
   HTTP client so politeness rules (`SOURCES.md` §3) stay enforceable.
6. **No telemetry, no analytics, no crash reporting to a server.** Logs are local files
   the user can open.
7. **Design tokens only.** No hardcoded colours, radii, durations, or spacing in feature
   code.

---

## 3. Stack

| Concern | Choice |
|---|---|
| Framework | Flutter (Windows first) |
| State | Riverpod 3 (`Notifier`/`AsyncNotifier`, `riverpod_generator`) |
| Navigation | GoRouter (`StatefulShellRoute.indexedStack`) |
| Database | SQLite + Drift (`drift_flutter`; SQLite is bundled by `sqlite3` 3.x native assets) |
| HTTP | Dio |
| Models | Freezed 3 for domain entities, read models and commands; `json_serializable` only for DTOs in `data/` if ever needed. |
| Paths | `path_provider` |
| Files | `file_selector`, `archive` |
| Storage | `flutter_secure_storage` — **deferred**; its Windows plugin needs the C++ ATL component (see note below) |
| Window | `window_manager` + `flutter_acrylic` |
| Images | `flutter_svg`; **custom disk cache** (do not adopt `cached_network_image` — see DESIGN §7/§4) |
| Icons | `phosphor_flutter` |
| Tests | `flutter_test`, `drift` in-memory, golden tests for the design system |

**Version policy:** pin exact versions in `pubspec.yaml`. Add one dependency at a time
and run the full suite. Do not bulk-upgrade. Generated code is committed only if CI
requires it.

**Riverpod 3 and Freezed 3 differ from most tutorials online.** `StateProvider` and
`StateNotifier` are legacy — use `Notifier`/`AsyncNotifier`. Freezed 3 requires
`abstract`/`sealed` classes and mixin-style `_$` parts. Do not copy 2023 examples.

**Import `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`.**
The latter is deprecated as of Flutter 3.47 and the analyzer reports it. `material_ui`
re-exports `flutter/widgets.dart`, so one import covers both.

**`sqlite3_flutter_libs` is end-of-life.** It resolves to `0.6.0+eol` whose description
is literally "not used anymore, update to version 3.x of package:sqlite3". SQLite is
bundled via native assets from `sqlite3` 3.x, which `drift_flutter` already pulls in.
Do not add the old package back.

**`riverpod_lint` / `custom_lint` are currently unusable.** They pin `analyzer_plugin`
versions that conflict with `riverpod` 3.5.0, so `pub` fails to solve. Revisit when the
plugins catch up; do not downgrade Riverpod to satisfy them.

**Windows plugins may need the C++ ATL component.** `flutter_secure_storage_windows`
includes `atlstr.h`, which only exists when
`Microsoft.VisualStudio.Component.VC.ATL` is installed. The CMake component alone is not
enough. Install it via the Visual Studio Installer before adding any plugin that uses
ATL, and confirm a `flutter build windows` succeeds — a plugin can compile fine on CI
images and fail locally for exactly this reason.

---

## 4. Structure

Feature-first, layered. **Create directories when they have code, not in advance.**
Empty scaffolding rots and misleads.

```
lib/
├── main.dart
├── app/
│   ├── bootstrap.dart          // single-instance lock, DB open, registry, logging
│   ├── mori_app.dart
│   ├── router/
│   └── theme/                  // tokens → ThemeData, no colours defined elsewhere
├── core/
│   ├── database/               // connection, pragmas, migrations
│   ├── networking/             // host HTTP client, rate limiting, cache
│   ├── storage/                // paths, secure storage, file cache
│   ├── errors/
│   ├── logging/
│   └── utilities/
├── shared/
│   ├── widgets/                // MoriButton, MoriContextMenu, MoriScrollbar, ...
│   ├── models/
│   └── extensions/
├── domain/                     // entities, repository interfaces, pure rules
├── data/
│   ├── database/               // drift tables, daos
│   ├── repositories/
│   └── sources/
│       ├── contracts/
│       ├── adapters/           // local, mangadex
│       └── registry/
└── features/
    └── <feature>/{presentation,application}/   // created per feature
```

Placement rules:

- A widget used by exactly one feature lives in that feature.
- A widget used twice gets promoted to `shared/widgets/`.
- Domain entities may not import Flutter, Drift, or Dio.
- Repositories return domain types, never Drift rows or JSON maps.

---

## 5. Code conventions

- `dart format` + `flutter analyze` clean before every commit. No `// ignore:` without
  a reason on the same line.
- `analysis_options.yaml` enables `prefer_final_locals`, `unawaited_futures`,
  `avoid_print`, `always_declare_return_types`.
- **No `print`.** Use the `logging` sink; warn+ goes to the rotating file.
- Every `await` in a UI path is inside a `try` or a Riverpod `AsyncValue`.
- Prefer `const` constructors everywhere possible.
- File names `snake_case.dart`; types `UpperCamelCase`; providers
  `<feature>Provider` / `<feature>Controller`.
- Comments explain *why*, not *what*. If a workaround exists, say what it works around.
- No `dynamic` in public signatures.
- String literals go through one `l10n` lookup from day one — English-only is fine, but
  do not scatter raw strings, because extracting later touches every file.

### Prompt archiving

- **Save every builder prompt with its work.** The complete prompt is stored verbatim
  under `docs/prompts/` in the SAME commit as the change it describes, named
  `<version>-<slug>.md`.
- **Never reconstruct a prompt.** If the text of the prompt you are executing is not in
  your context, read it from `docs/prompts/` or stop and ask; do not rebuild it from
  memory or from an earlier brief.

### Reviewer context

REVIEWER_CONTEXT.md is a local, untracked file maintained by agents for the reviewer; keep updating it on disk and never commit it.

### Design-specific rules

- `MoriShape.r(n)` instead of `BorderRadius.circular(n)` — continuous corners.
- Colours come from `Theme.of(context).extension<MoriColors>()`. No `Color(0x...)` in
  features.
- Durations come from `MoriMotion`. No bare `Duration(milliseconds: …)` in features.
- Every interactive widget defines all eight states from `DESIGN.md` §8.
- Every collection surface ships `empty / loading / error / loaded`.

---

## 6. CHANGELOG rule — mandatory

> **Every commit produces a new version entry in `CHANGELOG.md`.**
> A commit without a changelog entry is rejected.

- The changelog update goes in **the same commit** as the change.
- New entry goes at the top, directly under the header, above the previous version.
- Never edit or delete a released entry. The changelog is append-only history.
- Bump `version:` in `pubspec.yaml` to the same value.

### Version numbering

MORI uses `0.MINOR.PATCH` until 1.0:

| Change | Bump | Example |
|---|---|---|
| Docs, refactor, lint, test-only, dependency | **patch** | `0.3.1 → 0.3.2` |
| New user-visible feature, new screen, new source | **minor** | `0.3.2 → 0.4.0` |
| Breaking internal format (DB schema, backup format) | **minor** + `### Breaking` | `0.3.2 → 0.4.0` |
| Anything at 1.0 and beyond | SemVer | — |

Multiple commits in one day produce multiple versions. That is intended: the version
number tracks the work, not the release.

### Entry format

```markdown
## [0.4.0] - 2026-12-05
### Added
- Vertical reader with `(pageIndex, fraction)` progress restore

### Changed
- `ReaderController` now debounces progress writes at 500ms

### Fixed
- Pages re-pairing incorrectly after window resize

### Breaking
- `chapter_state.progress_fraction` replaces `scroll_offset`
```

Rules:

- Use Keep a Changelog categories only: `Added`, `Changed`, `Deprecated`, `Removed`,
  `Fixed`, `Security`, `Breaking`.
- Omit empty categories.
- Write for a user of the app, not a reader of the diff. "Fixed crash when opening a
  chapter with no pages" beats "null check".
- One line per meaningful change. No bullet lists of files.
- Date is `YYYY-MM-DD` in local time.

### Commit messages

Conventional Commits, and the subject must describe the same thing as the changelog
entry:

```
feat(reader): add paged mode with RTL support
fix(library): keep entry when its source is removed
docs(design): lock quiet-premium direction
chore(deps): pin riverpod 3.4.3
```

### Git workflow

After the first push to the public repository, `main` changes only through pull requests
with green CI. Work on a branch, open a pull request, and merge only after
`.github/workflows/ci.yml` passes.

---

## 7. Definition of done

A task is done when **all** apply:

- [ ] `flutter analyze` clean, `dart format` applied
- [ ] New logic has a unit test; new widget has a widget or golden test
- [ ] No new dependency without a note in the commit body explaining why
- [ ] Eight states implemented for new interactive components
- [ ] Empty/loading/error/loaded implemented for new collection surfaces
- [ ] Schema change -> regenerate or add the snapshot and keep the schema-lock test green
- [ ] Works at 1100px width and at 150% display scaling
- [ ] Keyboard reachable, focus ring visible, tooltip present if icon-only
- [ ] `CHANGELOG.md` has a new version entry; `pubspec.yaml` version matches
- [ ] Relevant doc updated (`DESIGN.md`, `DATABASE.md`, or `SOURCES.md`)

---

## 8. Testing

| Layer | Tool | Notes |
|---|---|---|
| Domain rules | `flutter_test` | Pure Dart, no Flutter |
| Database | Drift `NativeDatabase.memory()` | Real SQL, real constraints, no mocks |
| Adapters | Fixture HTML + shared contract suite | `SOURCES.md` §7 |
| Widgets | `flutter_test` + goldens | Goldens for the design system only |
| Integration | `integration_test` on Windows | Keep small — historically flaky on desktop; never gate CI on it |

Rules:

- No test touches the network. Use `FakeSourceAdapter` and fixtures.
- Migrations get a test that builds the previous schema and asserts data survives.
- Assert `PRAGMA foreign_keys` is on and FTS5 is available in a startup test.
- Do not mock Drift. An in-memory database is faster to write and catches what mocks miss.

### Debug-only demo data

`MORI_DEMO` seeds a fictional ten-title library in `%LOCALAPPDATA%\MORI-demo`, never the
real data root, and is compiled out of release builds (`kDebugMode &&
const bool.fromEnvironment('MORI_DEMO')`). Seeding goes through the repositories and is
idempotent (a second seed changes nothing). Run it with:

```powershell
flutter run -d windows --dart-define=MORI_DEMO=true
```

Debug builds may also pin the starting theme with
`--dart-define=MORI_THEME=light|dark|system` (ignored in release builds, which
always start in system mode). Both combines with the demo library above, e.g.
`flutter run -d windows --dart-define=MORI_DEMO=true --dart-define=MORI_THEME=light`.

Debug builds may also choose how the window caption buttons draw their glyphs
with `--dart-define=MORI_DEBUG_CAPTION=painted|none|segoe` (default `painted`,
ignored in release builds): `none` keeps the buttons clickable but paints no
glyph (anything still visible is drawn natively underneath), and `segoe`
draws the glyphs from Segoe Fluent Icons (U+E921/E922/E923/E8BB; fallback
Segoe MDL2 Assets). Combine it with the demo library above to compare, e.g.
`flutter run -d windows --dart-define=MORI_DEMO=true --dart-define=MORI_DEBUG_CAPTION=none`.

---

## 9. Do not

- Do not run `flutter create` over an existing directory.
- Do not add empty feature folders "for later".
- Do not use Material's default `ThemeData` colours, `Scaffold` app bars, or default
  scrollbars.
- Do not add a JVM, APK runtime, or "Mihon-compatible" extension loader.
- Do not scrape a site in a bundled, always-on source.
- Do not introduce a backend, account system, or cloud sync.
- Do not commit `build/`, `.dart_tool/`, or generated files that CI regenerates.
- Do not rewrite or reorder `CHANGELOG.md` history.
