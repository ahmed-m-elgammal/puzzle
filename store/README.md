# Little Lines App Store listing workflow

Verified app identifier: `com.littleline.game`, matching the iOS export preset and live App Store listing. Current US title: `Cozy Puzzle: Little Lines`. The current US description is preserved in `fastlane/metadata/en-US/description.txt`.

This folder contains localized Fastlane metadata. The workflow that pushes it is installed at
`.github/workflows/ios-metadata.yml`: manual only (`workflow_dispatch`), dry run by default, and write mode refuses
unless `game_fixes_ready=true`.

Which languages it pushes is read from `data/i18n/locales.json`, the manifest the game itself reads, mapped to App
Store locales by the `STORE_LOCALES` map in the workflow (en-US, ar-SA, es-ES, fr-FR, de-DE). A language added to the
manifest therefore reaches the store with no second list to edit: give it a folder here and it is included. A folder
for a locale the manifest does not name is refused, and a manifest language with no folder yet is reported in a dry
run and blocks a write, so a listing can never be published with only some of the game's languages.

## Exact fields and timing

- Immediate live edit: en-US promotional text only.
- Next editable version / review / release: name, subtitle, keywords, promotional text, description and release notes for every locale the manifest names, including any localization App Store Connect does not have yet (fastlane `--languages` creates it).
- Not included: screenshots, binary upload, category, or App Review submission.

The workflow has a dry-run input (default on) that only writes proposed fields to the run summary and does not contact App Store Connect. Write mode also requires `game_fixes_ready=true`. It explicitly skips binary upload and screenshots, sets metadata upload on, disables review submission and screenshot overwrite, and removes the temporary API-key JSON from runner temp on exit. No private key is committed.

## When the game fixes are ready

Preview first:

```sh
gh workflow run ios-metadata.yml -f dry_run=true -f game_fixes_ready=false
```

Only after the fixed build is ready, use the write mode:

```sh
gh workflow run ios-metadata.yml -f dry_run=false -f game_fixes_ready=true
```

The first command is a local illustration only; nothing has been run as part of preparing this folder.
