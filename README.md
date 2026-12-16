# MORI

**Your library. Your pace.**

MORI is a local-first desktop manga and manhwa reader, built for Windows first. The
library lives in a local SQLite database; there are no accounts, no backend and no
telemetry.

> **Status: pre-alpha.** The app builds and runs on Windows, and the Library screen and
> data layer are usable. The reader itself is not implemented yet — opening a chapter
> shows "The reader is not available yet."

<!-- Screenshots placeholder: add captures of the Library screen and the demo library
     once the UI is frozen. No screenshots are committed yet. -->

## Features

What works today:

- **Windows desktop shell** with a custom title bar, sidebar destinations and keyboard
  shortcuts (`Ctrl+1`…`Ctrl+5`, `Ctrl+,`), a single-instance lock, and a startup-failure
  screen instead of a blank window.
- **Local library** in SQLite via Drift: migrations, a pre-migration backup, FTS5 search
  and snapshot tests for the schema.
- **Library screen**: Reading / Plan to read / Completed / On hold / Dropped / Favourites
  shelves with counts, debounced search (250 ms) ranked across the whole library, sort by
  title / recently added / recently read / manual, a Continue Reading rail, and a
  virtualised card grid with unread and favourite badges, progress bars and cover
  fallbacks.
- **Card actions**: move to shelf, favourite toggle, Sources dialog with unlink, and
  remove-from-library behind a Cancel-focused confirmation. Failures surface in a
  SnackBar and are logged locally.
- **Keyboard and accessibility**: focus rings, Enter/Space activation, right-click and
  Menu/Shift+F10 context menus, and Esc to dismiss.
- **Data layer** for chapters, reading progress, bookmarks, history, page cache, fetch
  cache, duplicate merge and source links, exercised against real in-memory SQLite in
  tests.
- **Local Files source**: one configured folder of `.cbz`/`.zip` chapters and image
  folders, scanned (natural page order, `ComicInfo.xml` metadata, covers) and imported
  into the library with a startup refresh that never deletes chapters.
- **Browse screen**: pick that folder once, browse its series as a cover grid, and add
  series to a shelf through a confirmation sheet (with a duplicate warning); linked
  series are badged and link back to their Library entry.
- **Demo library**: a debug-only ten-title library so the UI can be explored without real
  data (see below).

Not built yet: the reader UI, the MangaDex source, updates and settings screens.

## Build and run

Requires **Flutter 3.50.1** (Dart 3.14) and Visual Studio Build Tools with the **Desktop
development with C++** workload, including the CMake component. Flutter resolves
`cmake.exe` from the Visual Studio installation, so a standalone CMake on `PATH` is not
enough.

```powershell
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run -d windows
```

Generated `*.g.dart`/`*.freezed.dart` files are not committed; regenerate them after a
Drift table or Freezed model change.

### Demo mode

Seeds a fictional ten-title library in `%LOCALAPPDATA%\MORI-demo` (never the real data
root). It is debug-only and compiled out of release builds:

```powershell
flutter run -d windows --dart-define=MORI_DEMO=true
```

## Quality gates

```powershell
dart format --set-exit-if-changed .
flutter analyze
flutter test
flutter build windows --debug
```

CI runs the same steps on `windows-latest`; see
[`.github/workflows/ci.yml`](.github/workflows/ci.yml).

## Project layout

```text
lib/app/       bootstrap, router, shell, theme
lib/core/      database connection and tables, logging, platform utilities
lib/data/      Drift repositories, mappers, chapter writer
lib/domain/    entities, read models, repository contracts
lib/features/  feature-first screens and providers (home, library, browse)
```

## Documentation

- [`AGENTS.md`](AGENTS.md) — non-negotiables, conventions and changelog workflow (read
  first)
- [`docs/DESIGN.md`](docs/DESIGN.md) — visual contract, tokens, motion, component states
- [`docs/DATABASE.md`](docs/DATABASE.md) — schema, indexes, migrations, backup format
- [`docs/SOURCES.md`](docs/SOURCES.md) — source adapter contract and politeness policy
- [`CONTRIBUTING.md`](CONTRIBUTING.md) — build, quality gates and pull request flow
- [`SECURITY.md`](SECURITY.md) — private vulnerability reporting
- [`CHANGELOG.md`](CHANGELOG.md) — version history

## License

Licensed under the Apache License 2.0 (see LICENSE)
