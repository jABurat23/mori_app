# Contributing to MORI

MORI is pre-alpha and the API, schema and UI can change without notice. Thanks for
helping anyway. Read [`AGENTS.md`](AGENTS.md) first: it holds the architectural
non-negotiables, code conventions and the changelog rule. The design, database and source
contracts live in [`docs/`](docs/).

## Prerequisites

- **Flutter 3.50.1** (Dart 3.14), matching `pubspec.yaml` and CI.
- **Windows 10/11** with Visual Studio Build Tools and the **Desktop development with
  C++** workload, including the CMake component. Flutter resolves `cmake.exe` from the
  Visual Studio installation, so a standalone CMake on `PATH` is not enough.
- Git.

## Build and run

```powershell
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run -d windows
```

Generated `*.g.dart` and `*.freezed.dart` files are not committed; regenerate them after
changing a Drift table or a Freezed model.

Run the app with a fictional demo library (it uses `%LOCALAPPDATA%\MORI-demo`, never the
real data root, and is compiled out of release builds):

```powershell
flutter run -d windows --dart-define=MORI_DEMO=true
```

## Quality gates

Every change must pass, in this order:

```powershell
dart format --set-exit-if-changed .
flutter analyze
flutter test
flutter build windows --debug
```

CI runs the same commands on `windows-latest` (`.github/workflows/ci.yml`). A pull request
with red CI is not merged.

Tests do not touch the network: use the repository fakes and fixtures. Database tests use
a real in-memory Drift database (`NativeDatabase.memory()`), not mocks.

## Branch and pull request flow

1. Work on a **branch**, not on `main`.
2. Open a **pull request**. Fill in what changed, why, and how you tested it.
3. **CI must be green** before the pull request is merged. After the first push to the
   public repository, `main` changes only through pull requests.
4. Keep the pull request focused; unrelated refactors belong in their own pull request.

Use [Conventional Commits](https://www.conventionalcommits.org/) for commit subjects, for
example `feat(library): add shelf counts` or `fix(reader): keep progress on resize`.

## Every change updates the changelog and the version

`CHANGELOG.md` is append-only history and one entry per commit:

- Add a new `## [x.y.z] - YYYY-MM-DD` entry at the top, in the same commit as the change.
- Use Keep a Changelog categories (`Added`, `Changed`, `Deprecated`, `Removed`, `Fixed`,
  `Security`, `Breaking`); omit empty ones.
- Bump `version:` in `pubspec.yaml` to the same value (`0.MINOR.PATCH+1` until 1.0):
  a new user-visible feature is a **minor** bump, everything else is a **patch**.
- Never edit or reorder a released entry.

## Save the prompt with the work

Every builder prompt is stored **verbatim** under `docs/prompts/`, named
`<version>-<slug>.md`, in the **same commit** as the change it describes. Do not
reconstruct a prompt from memory; if its text is missing, stop and ask for it.

## Source policy

MORI's repository contains **no scrapers for third-party manga sites**. The main
repository may contain:

- the **Local Files** source (CBZ/folders on disk), and
- sources that use an **official public API** with terms that allow a client.

Third-party or community extensions, and any logic that scrapes a site without an
official API, do not belong here. There is also no backend, no account system and no
telemetry; do not add one.

## License

MORI is licensed under the Apache License 2.0; see [`LICENSE`](LICENSE) and
[`NOTICE`](NOTICE). Contributions are accepted under the Apache License 2.0.
