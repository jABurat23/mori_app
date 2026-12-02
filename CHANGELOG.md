# Changelog

All notable changes to MORI are documented here.

**Format:** [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
**Versioning:** `0.MINOR.PATCH` until 1.0, then [SemVer](https://semver.org/).

> **Project convention:** every commit adds a new version entry at the top of this file.
> The entry and the `pubspec.yaml` version bump ship in the same commit. See
> `AGENTS.md` §6. Released entries are never edited.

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
