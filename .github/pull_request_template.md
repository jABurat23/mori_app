# Pull request

## What and why

<!-- What does this change, and why is it needed? Link the issue if there is one. -->

## How I tested

<!-- Commands run, manual checks, and anything a reviewer should try. -->

```text
dart format --set-exit-if-changed .
flutter analyze
flutter test
```

## Checklist

- [ ] `dart format --set-exit-if-changed .` passes
- [ ] `flutter analyze` is clean
- [ ] `flutter test` passes; new logic has a unit test and new widgets have a widget or
      golden test
- [ ] `CHANGELOG.md` has a new version entry at the top and `pubspec.yaml` has the same
      version
- [ ] Relevant doc updated (`docs/DESIGN.md`, `docs/DATABASE.md` or `docs/SOURCES.md`)
- [ ] The builder prompt is saved verbatim under `docs/prompts/<version>-<slug>.md`
- [ ] A schema change regenerated or added the snapshot and the schema-lock test is green
- [ ] No new dependency was added without a note in the PR explaining why
- [ ] New interactive components implement the eight states from `docs/DESIGN.md`
- [ ] New collection surfaces implement empty / loading / error / loaded
- [ ] Works at 1100px width and at 150% display scaling
- [ ] Keyboard reachable, focus ring visible, tooltip present for icon-only controls
