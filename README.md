# MORI

**Your library. Your pace.**

A standalone manga and manhwa reader for Windows. Local-first, no accounts, no backend.

> **Status:** pre-implementation. The blueprint is locked; no application code exists yet.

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

Flutter is not yet installed on this machine. First:

1. Install Flutter (stable) and Visual Studio 2022 with the **Desktop development with
   C++** workload plus CMake.
2. `flutter doctor -v` — resolve every Windows toolchain issue.
3. Then scaffold: `flutter create --platforms=windows --org dev.mori --project-name mori .`

See `AGENTS.md` §4 before creating directories, and §6 before your first commit.

---

## Licence

Not yet chosen. All upstream references (Mihon, Tachiyomi, Keiyoushi, Mangayomi,
Suwayomi) are acknowledged in `docs/DESIGN.md` §11; `THIRD_PARTY_NOTICES.md` will be
added when the first dependency lands.
