# Builder prompts

Every builder prompt is part of the repository's history. The prompt that produced a
change is reviewed alongside the code, so it lives in the same commit.

## Rules

1. **Save the prompt with its work.** Every builder prompt is saved verbatim under
   `docs/prompts/` in the SAME commit as the change it describes.
2. **Never reconstruct a prompt.** If the text of the prompt you are executing is not in
   your context, read it from `docs/prompts/` or stop and ask. Do not rebuild it from
   memory or from an earlier brief.

## Naming scheme

`<version>-<slug>.md`

- `<version>` is the version the work ships as and must match `CHANGELOG.md` and
  `pubspec.yaml` (for example `0.5.2`).
- `<slug>` is a short kebab-case description of the change (for example
  `freezed-entities`).
- The file contains the complete prompt text, unedited: no summary, no re-wrapping and
  no added commentary.

## Why

The prompt defines the scope and the acceptance criteria. Saving it with the commit makes
the intent reviewable later, keeps the code and the request in sync, and gives the next
agent the exact text instead of a paraphrase.
