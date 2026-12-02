# Changelog

All notable changes to MORI are documented here.

**Format:** [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
**Versioning:** `0.MINOR.PATCH` until 1.0, then [SemVer](https://semver.org/).

> **Project convention:** every commit adds a new version entry at the top of this file.
> The entry and the `pubspec.yaml` version bump ship in the same commit. See
> `AGENTS.md` §6. Released entries are never edited.

---

## [0.2.1] - 2026-12-02

### Removed
- Stray `.gitignore.mori.bak` left over from the `flutter create` scaffold, when the
  existing `.gitignore` was temporarily moved aside to avoid being overwritten.

---

## [0.2.0] - 2026-12-02

Project scaffold. MORI now compiles and runs as a Windows desktop app.

### Added
- Flutter 3.50.1 Windows project using the layered structure from `AGENTS.md` §4.
- Pinned dependency set: Riverpod 3.5.0, GoRouter 18.1.5, Drift 2.35.4, Dio 5.11.1,
  Freezed 3.1.0, `window_manager` 0.7.2, `flutter_acrylic` 1.1.4, Phosphor 2.1.0.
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
- `flutter_secure_storage` — unused in the scaffold, and its Windows plugin requires the
  C++ ATL component. It returns with the source-credentials work.

### Notes
- Import `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`;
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
- Adding a plugin that uses ATL (e.g. `flutter_secure_storage`) additionally needs
  `Microsoft.VisualStudio.Component.VC.ATL`, or the build fails on `atlstr.h`.

---

## [0.1.1] - 2026-12-02

### Changed
- Line endings normalised to LF for text files via `.gitattributes`, so Windows
  checkouts stop producing CRLF noise in every diff.

### Notes
- Binary assets (covers, fonts, icons, backups) marked `binary` to stop Git attempting
  to diff or convert them.

---

## [0.1.0] - 2026-12-02

Initial project definition. No application code yet.

### Added
- `docs/DESIGN.md` — locked the **quiet-premium** direction: warm MORI palette with
  Apple interaction grammar (continuous corners, spring motion, Mica chrome).
- `docs/SOURCES.md` — `SourceAdapter` contract, normalised models, error taxonomy,
  host-enforced politeness policy, Local Files and MangaDex source specs, extension
  design constraints.
- `docs/DATABASE.md` — full Drift-ready schema, indexes, FTS5, migration and backup
  policy.
- `AGENTS.md` — contribution rules, non-negotiables, and the mandatory changelog
  workflow.
- `README.md` and `.gitignore` — project entry point and Flutter/Windows ignore rules.

### Changed
- Light-theme palette corrected for contrast: `Sage` (4.29:1) and `Terracotta`
  (2.97:1) no longer used for text; added `Sage Ink` (4.73:1) and `Terracotta Ink`
  (4.90:1).
- Caption text floor raised from 11px to 12px for legibility at 100% Windows scaling.
- Motion durations raised from a flat 120ms to an asymmetric 100–260ms set.
- `Ctrl+K` redefined as a command palette rather than a search field.

### Removed
- Third-party Kotlin/APK extension runtime from the MVP scope. Sources are built-in
  adapters; extensions are a later phase with a JavaScript runtime.

### Notes
- MVP source set is **Local Files** + **MangaDex**. Aggregator scrapers are explicitly
  out of scope and, when added, will be user-installed and JS-based.
- `cached_network_image` rejected for Windows; MORI owns its disk image cache.

---

<!--
Template for the next entry:

## [0.2.0] - YYYY-MM-DD
### Added
-
### Changed
-
### Fixed
-
### Breaking
-
-->
