# Little Lines App Store listing workflow

Verified app identifier: `com.littleline.game`, matching the iOS export preset and live App Store listing. Current US title: `Cozy Puzzle: Little Lines`. The current US description is preserved in `fastlane/metadata/en-US/description.txt`.

This folder contains a manual-only, dry-run-by-default App Store metadata workflow and localized Fastlane metadata. It is not installed as a GitHub Actions workflow yet. To activate it, copy `store/ios-metadata.yml` to `.github/workflows/` and leave the metadata paths as they are.

## Exact fields and timing

- Immediate live edit: en-US promotional text only.
- Next editable version / review / release: en-US name, subtitle, keywords, unchanged description, release notes; ar-SA name, subtitle, keywords, promotional text, translated description, and release notes.
- Not included: screenshots, binary upload, category, or App Review submission.

The workflow has a dry-run input (default on) that only writes proposed fields to the run summary and does not contact App Store Connect. Write mode also requires `game_fixes_ready=true`. It explicitly skips binary upload and screenshots, sets metadata upload on, disables review submission and screenshot overwrite, and removes the temporary API-key JSON from runner temp on exit. No private key is committed.

## When the game fixes are ready

After the files are committed and the workflow is activated, preview first:

```sh
gh workflow run ios-metadata.yml -f dry_run=true -f game_fixes_ready=false
```

Only after the fixed build is ready, use the write mode:

```sh
gh workflow run ios-metadata.yml -f dry_run=false -f game_fixes_ready=true
```

The first command is a local illustration only; nothing has been run as part of preparing this folder.
