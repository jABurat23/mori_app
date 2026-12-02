# MORI

**Your library. Your pace.**

A standalone manga and manhwa reader for Windows. Local-first, no accounts, no backend.

> **Status:** scaffolded. The app builds and runs on Windows; the shell, database, and
> reader are not implemented yet (see `CHANGELOG.md`).

---

## Documents

| File | What it is |
|---|---|
| [`AGENTS.md`](AGENTS.md) | Non-negotiables, conventions, changelog workflow. **Read first.** |
| [`docs/DESIGN.md`](docs/DESIGN.md) | Colour, type, geometry, motion, component states, reader UX |
| [`docs/DATABASE.md`](docs/DATABASE.md) | SQLite/Drift schema, indexes, migrations, backup format |
| [`docs/SOURCES.md`](docs/SOURCES.md) | Source adapter contract, politeness policy, built-in sources |
| [`CHANGELOG.md`](CHANGELOG.md) | Version history — one entry per commit |

---

## Direction

- **Platform:** Windows 10/11 first, Android later.
- **Stack:** Flutter · Dart · Riverpod 3 · GoRouter · Drift/SQLite · Dio · Freezed 3.
- **UI:** fully custom. No Material defaults. Warm palette, continuous corners, spring
  motion, Mica chrome.
- **Sources:** built-in adapters only. **Local Files** and **MangaDex** for MVP.
  Third-party extensions are a later phase with a JavaScript runtime.
- **Data:** owned by the user. Removing a source never deletes a library.

---

## Getting started

Requires Flutter 3.50+ (Dart 3.14+) and Visual Studio Build Tools with the C++ desktop
toolchain — at minimum `Microsoft.VisualStudio.Component.VC.CMake.Project`. Flutter
resolves `cmake.exe` from inside the Visual Studio installation, so a standalone CMake
on `PATH` will not satisfy it.

```bash
flutter pub get
flutter run -d windows

flutter analyze
flutter test
```

See `AGENTS.md` §4 before creating directories, and §6 before your first commit.

---

## Licence

Not yet chosen. All upstream references (Mihon, Tachiyomi, Keiyoushi, Mangayomi,
Suwayomi) are acknowledged in `docs/DESIGN.md` §11; `THIRD_PARTY_NOTICES.md` will be
added when the first dependency lands.
