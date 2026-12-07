# Game Center, achievements, leaderboard and return nudges

How the shipped code works, what a headless run proves, and exactly what is left for a device, TestFlight and
App Store Connect. The design came from `docs/game-center-notifications-plan.md`; this file records where the build
followed it and where it deliberately differs.

## The shape

The in-game layer is the source of truth. Game Center and local notifications are mirrors and helpers around it:

| Piece | File | Store needed? |
| --- | --- | --- |
| 30 achievement definitions | `data/achievements.json` | no |
| Achievement rules (pure) | `src/core/meta/achievements.gd` | no |
| Event hooks | `src/services/game.gd` (`meta_event`, `note_merge`, `note_deco_placed`, `_grant`) | no |
| Collection list + toast | `src/ui/screens/collection_screen.gd`, `src/app/main.gd` | no |
| Return-nudge planner (pure) | `src/core/meta/nudge_plan.gd` | no |
| Nudge service | `src/services/notify.gd` + `src/services/notify_bridge.gd` | plugin on device |
| Endless-sort score (pure) | `src/core/meta/sort_score.gd` | no |
| Game Center mirror | `src/services/platform.gd` + `src/services/gc_bridge.gd` | plugin on device |
| Save v3 | `src/core/save/save_service.gd` (`_v2_to_v3`) | no |

The two bridges (`gc_bridge.gd`, `notify_bridge.gd`) are loaded at runtime and only when the plugin is present.
Nothing else in the project references a native class name, so the web build, desktop and the headless tests are
unaffected. `gc_bridge.gd` reaches the three static GameKit calls through `Expression` on purpose: writing
`GKAchievement.report_achievement(...)` directly is a parse error in every build without the plugin.

## Achievements

30 definitions, each on a real signal, each reachable from content data (asserted by `tests/test_achievements.gd`,
not promised). Signals: `puzzle_completed`, `commission_completed`, `visitor_helped`, `rewards_granted`,
`place_visited`, `letter_read`, `resident_talked`, `merge`, `deco_placed`, `named`.

Two targets in the plan were wrong in the safe direction. The plan counted only projects and visitors and concluded
that 10 of 18 decorations and 7 of 8 keepsakes were obtainable. Job-puzzle rewards also grant decorations and one
keepsake (`market_keepsake`), so all 18 decorations, all 8 keepsakes and all 7 outfits are obtainable. The targets were set
to the real numbers (18 and 8) rather than lowering the content; nothing in the content needed fixing.

Game Center ids are fixed now and must match App Store Connect exactly:

```
com.littleline.game.ach_first_puzzle        com.littleline.game.ach_first_project
com.littleline.game.ach_garden_whole        com.littleline.game.ach_visit_books
com.littleline.game.ach_books_whole         com.littleline.game.ach_visit_market
com.littleline.game.ach_market_whole        com.littleline.game.ach_all_projects
com.littleline.game.ach_first_letter        com.littleline.game.ach_five_letters
com.littleline.game.ach_all_letters         com.littleline.game.ach_first_visitor
com.littleline.game.ach_all_visitors        com.littleline.game.ach_all_residents
com.littleline.game.ach_first_merge         com.littleline.game.ach_chain_top
com.littleline.game.ach_all_chains          com.littleline.game.ach_first_keepsake
com.littleline.game.ach_all_keepsakes       com.littleline.game.ach_first_outfit
com.littleline.game.ach_name_garden         com.littleline.game.ach_name_resident
com.littleline.game.ach_deco_5              com.littleline.game.ach_deco_all
com.littleline.game.ach_night               com.littleline.game.ach_all_types
com.littleline.game.ach_endless_first       com.littleline.game.ach_endless_20
com.littleline.game.ach_three_stamps        com.littleline.game.ach_clean_run
```

## Leaderboard

One board, endless sorting only: `com.littleline.game.endless_sort`.

```
score = round( (objects * 100 + difficulty * 50) * min_moves / moves )
```

Counts only a generated sorting level finished with zero hints, zero undos and zero restarts (undo rewinds `moves`,
which is the only real exploit). The local best is kept and shown whether or not Game Center is on; a submission
queues in the save and flushes on the next sign-in. Best-score boards only accept improvements, so a late submit is
safe. One submission per level id, and only when it beats the submitted best.

## Return nudges

Two at most, planned at pause and handed to iOS before the app closes.

**Deliberate difference from the plan (section 6.3).** The plan computes `days_away = today - last_active_date` on
every pause and schedules when it is >= 3. A pause happens while the player is in the app, so `days_away` is always
0 there and no nudge would ever be scheduled; iOS cannot wake the game to schedule one later. `NudgePlan` therefore
schedules ahead at pause: the first nudge for three days after the last active day, the second for ten, both at
18:30 local inside 09:00-20:30, and a day that has already gone by is dropped instead of fired late. Same numbers,
same copy, same cap. The delay is computed with the device's current UTC offset and Godot 4.3 has no timezone
database for a future date, so a clock change in between moves the fire time by an hour (17:30 or 19:30), still
inside quiet hours, and the next pause re-plans with the fresh offset.

- Permission is asked on a small card on the next project the player restores, once per install and for every save
  that has not been asked yet, including one that finished the content before this build ("Not now" sets `asked_at`
  and the card never returns).
- Copy is chosen from what is true in the save: a waiting visitor, then an unread letter, then the nearest
  unfinished project, then the fallback. The second nudge is the gentle generic one.
- The copy is rendered at schedule time in the player's language, and a language switch re-renders the pending
  nudges in place.
- A tapped nudge opens the place (or the letter) it names, if that still exists, and the page otherwise.
- Quiet hours, the cap, and the clock-moved guards are all in `NudgePlan`, tested headless with a fake clock.

## What a headless run proves, and what it does not

Proven by `godot --headless --script tests/run_tests.gd` (3525 checks, 0 failures):

- the 30 definitions are valid, every event and prop they match on is one the game really emits, every target is
  reachable from content data, every Game Center id is unique and prefixed;
- counters, distinct counters, `when` / `at_least` matching, unlock-once, and the JSON round trip of the state;
- a v2 save migrates to v3 with every piece of progress intact, and a v0 save walks the whole chain;
- the score arithmetic, its bounds and its refusals (hand-made level, hint, undo, restart, moves below the optimum);
- nudge calendar maths, the 3 and 10 day schedule, the two-nudge cap, quiet hours, the rebase guards and the copy
  priority order, in both locales.

Not provable here, and still open:

- **Anything Game Center.** No native singletons exist in the web build or on the desktop, so sign-in, achievement
  banners, score submission, the native panels and the entitlement can only be checked on a device or TestFlight.
- **Whether local notifications arrive.** Scheduling, permission state and payloads are testable headless with a
  fake clock; delivery with the app closed, the banner layout in Arabic and behaviour after a reboot are device-only.
- **The iOS release workflow itself** has never run (`docs/IMPLEMENTATION_STATUS.md`). Expect the first upload to
  surface unrelated problems before this code is exercised.

## Steps that need a Mac, a device and App Store Connect

1. **Install Godot Apple Plugins** (Game Center module) under `res://addons/`. It is a GDExtension with
   prebuilt binaries; take it from Godot's AssetLib tab in the editor (asset 4552, version 1.11, listed for
   Godot 4.3). The GitHub release asset that the Asset Library points at currently returns 404 and the
   repository publishes no releases or tags, so AssetLib is the only route that gives you binaries; do not
   vendor the source tree on its own, a `.gdextension` without its `ios` libraries fails the export.
   `Platform._plugin_present()` looks for `GKAchievement`/`GameCenterManager` in ClassDB or for a
   `godot_apple_plugins*.gdextension` under `res://addons/`.
   **The iOS CI workflow does this for you** (`.github/workflows/ios-testflight.yml`, step "Install Godot Apple
   Plugins"): it downloads the pinned release from the Xibbon build of the project and copies
   `GodotApplePluginsRuntime` and `GodotApplePluginsGameCenter` into `addons/` at build time. Nothing is vendored
   in the repo, and nothing has to be installed by hand for a CI build. For a local editor build, use AssetLib.
   **Correction to what this file used to say:** a GDExtension addon needs no `plugins/<AddonName>` entry in
   the iOS preset. That option is only generated for `.gdip` iOS plugins (see `get_plugins()` in Godot's
   `platform/ios/export/export_plugin.cpp`); the exporter picks up the `.gdextension` for the `ios` feature
   on its own. Nothing to hand-write in `export_presets.cfg`.

2. **Install a notification plugin** that has a Godot 4.3 build: `godot-notification-scheduler` (v5 line; v6 targets
   4.7). `Notify._plugin_present()` only checks that `res://addons` exists, then `notify_bridge.gd` finds the
   scheduler script by its `has_post_notifications_permission` method and the `NotificationData`/`CustomData`
   classes next to it. If the plugin layout differs, the one place to adjust is `_find()` in `notify_bridge.gd`.
   The fallback if no 4.3 build exists is a small `.gdip` wrapper over `UNUserNotificationCenter` behind the same
   four calls (`has_permission`, `request`, `schedule`, `cancel_all`).
3. **Entitlement.** Godot 4.3's iOS exporter has no Game Center capability toggle (its only capabilities are
   access_wifi, push_notifications, performance_gaming_tier and performance_a12) and its entitlements template
   only substitutes the push placeholder, so `com.apple.developer.game-center` has to be added to the exported
   project by hand. Either:
   - export the Xcode project (`application/export_project_only=true`, or the editor's "Export PCK/ZIP" off and
     project-only on), then run `python3 tools/ios_game_center_entitlement.py build/ios`, which adds the key to
     `godot_ios/godot_ios.entitlements` and is safe to run twice, then `xcodebuild archive` plus `-exportArchive`; or
   - export as usual from the editor, open `godot_ios.xcodeproj` in Xcode, add the Game Center capability under
     Signing & Capabilities, and archive from Xcode.
   Either way, verify with `codesign -d --entitlements :- Payload/LittleLines.app` on the exported IPA.

4. **App ID and profile.** Enable Game Center on the App ID, then regenerate the provisioning profile stored as
   `IOS_PROVISIONING_PROFILE_BASE64`, or signing fails with a mismatch.
5. **App Store Connect.** Enable Game Center on the app record, then create all 30 achievements and the one
   leaderboard with the ids above, each with English and Arabic text.
6. **iOS 17.** `export_presets.cfg` now sets `application/min_ios_version="17.0"`, which the Godot Apple Plugins
   Game Center module requires. This drops iOS 13-16 devices; the App Store Connect install-base number is the only
   place to see what that costs.
7. **Device pass.** Signed out at launch, sign in from Settings, unlock an achievement, submit a clean endless sort,
   open both panels, kill and relaunch signed out, then signed in. Then a notification pass: grant, background the
   app, check the two nudges arrive at 18:30, tap one, confirm it opens the right place, then switch language and
   confirm the pending nudge is re-rendered.
