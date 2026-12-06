# Little Lines: Game Center, achievements and return nudges

Implementation plan for the next iOS build. Read against the repo at `main` (pushed 2026-12-06) and the live web build at https://ahmed-m-elgammal.github.io/puzzle/.

Scope: plan only. No game code, no repo changes, no pushes. A layout fix is in flight in the same repo, so every step below names the files it touches and avoids the responsive-layout code paths (`src/ui/screens/*`, `apply_safe_area`, `_fit_scroll`).

---

## 1. What the code actually does today

Grounding for everything that follows. Verified by reading the files listed.

| Thing | Where | What it means for this work |
| --- | --- | --- |
| Engine | `project.godot`: `config/features=("4.3", "GL Compatibility")`; CI pins `GODOT_VERSION: 4.3.0` | Every plugin choice must work on 4.3, or the engine must move first. |
| Autoloads | `Loc`, `Sfx`, `Music`, `Game` | A new `Platform` service and a notification service slot in here. |
| Save | `src/core/save/save_service.gd`: `CURRENT_VERSION := 2`, atomic write, `.bak`, `migrate()` loop with `_v0_to_v1`, `_v1_to_v2` | New state needs version 3 plus `_v2_to_v3`. The loop already handles forward migration. |
| Profile | `Game.profile()` returns `settings, tutorial, inventory, merge, world, progress, puzzle_in_progress, events`; `_apply_profile()` reads them back | Add `meta`, `notify`, `platform` keys here and to `_apply_profile`. |
| Puzzle completion | `Game.finish_puzzle(level_id, rt)` and `Game.finish_job(job_id, step_count, stamps)`; generated sorts go through `Game._finish_generated()` | Single choke point for "a puzzle was finished". Already emits `track("puzzle_completed", ...)`. |
| Puzzle stats | `src/ui/puzzle/puzzle_screen.gd`: `stats := {"hints", "undos", "restarts", "rejects"}`, `frustration`, `t_start` | The only place that knows hint/undo/restart counts. It calls `Game.finish_puzzle(level_id, rt)` without them, so the signature needs a third argument. |
| Endless sorting | `PuzzleDealer.TYPES` has 16 types; `sort` deals hand-made levels first (`Progression.next_level`), then `Game.start_generated(seed, difficulty)` -> `LevelGenerator.generate()` | There is no separate "endless sorting mode" today. Endless is what `sort` becomes once the 10 hand-made levels are done. |
| Generated level shape | `LevelGenerator._attempt()` returns `{id, page_id, type, difficulty, containers, objects, tray, rewards, hint_key, piles, generated:true}`; `generate()` adds `min_moves` and `stamps` from the solver | `min_moves` (solver optimum), `objects.size()`, `difficulty` are the score inputs, all already present. |
| Projects / places | `WorldState`: `completed`, `is_page_complete(page_id)`, `place_open()`, `open_places()`; `data/pages.json`: 3 places, 15 projects (6 garden, 4 bookshop, 5 market) | Place and project achievements read straight from here. |
| Story | `Story.unread_letters()`, `active_visitor(place)`, `give()`, `talk_key()` (increments `world.talk_count[rid]`); `data/story.json`: 19 letters, 5 visitors, 20 talk lines | Letter, visitor and resident achievements. Note `Game.mark_letter_read()` currently emits no event. |
| Merge | `MergeRuntime.merge()` returns `{ok, item, cell, new_discovery}`; `discover()` tracks first discovery; 3 chains x 4 tiers in `data/chains.json` | Chain achievements read `merge.discovered`. `src/ui/workbench/workbench_screen.gd` is where a merge succeeds. |
| Rewards | `RewardService.grant()` handles `item, ink, stickers, decoration, keepsake, outfit` | Keepsake/outfit/decoration counters can be derived from `WorldState`. |
| Background / foreground | `src/app/main.gd::_notification()` already handles `NOTIFICATION_APPLICATION_PAUSED` (save, mute, 5 fps) and `NOTIFICATION_APPLICATION_FOCUS_IN` (restore) | This is exactly the hook for scheduling nudges on pause and detecting a return on launch. No new lifecycle plumbing needed. |
| Router | `main.gd::go(screen, args)`, `start_level(id)`, `show_toast(key, args)`, `_on_puzzle_finished()` | Achievement toast and notification deep-link routing land here. |
| Settings UI | `src/ui/screens/settings_overlay.gd` builds toggle rows in a `for key in ["music","sfx","haptics","reduced_motion"]` loop | Two more rows (Game Center, Nudges) fit the existing pattern. |
| Collection | `src/ui/screens/collection_screen.gd` shows keepsakes and letters | Achievements list belongs here as a third section, offline, no platform needed. |
| iOS preset | `export_presets.cfg` preset 2: `min_ios_version="13.0"`, `bundle_identifier="com.littleline.game"`, `targeted_device_family=0` (iPhone), no `plugins/*` keys | Plugin enable flags and deployment target are set here. |
| iOS CI | `.github/workflows/ios-testflight.yml`: Godot 4.3.0 on `macos-26`, exports the IPA directly with `godot --headless --export-release "iOS"`, uploads with `altool` | There is no Xcode project step today. That is the crux of the Game Center problem (section 3). |
| Docs claim | `docs/IMPLEMENTATION_STATUS.md`: the release workflows "never run" | The first TestFlight upload is itself unproven. Plan for that. |
| Tests | `godot --headless --script tests/run_tests.gd` (`docs/BUILD.md`); `tests/*` excluded from export | Every new rule below gets a headless test. This is where most of the risk actually gets retired. |
| `docs/FUTURE_UPDATES.md` | Already proposes the shape: in-game layer first as source of truth, thin store adapters, opt-in, gentle, no streaks, "plugin/SDK choice must be checked when we get there" | This plan keeps that shape and settles the open question. |

Two things the docs promise that the code does not do yet: `mark_letter_read()` emits no event, and nothing records decoration placement, renaming, talking to a resident, or a merge outside the workbench screen. Each is a one or two line addition, listed in section 4.

---

## 2. Decisions this plan asks for

1. **iOS deployment target.** The lightest Game Center path (Godot Apple Plugins) needs iOS 17.0. The preset says 13.0. Raising it drops iPhone 8/X and older. Alternative: a hand-written plugin keeps 13.0. This is a product call, not a technical one.
2. **Android now or later.** Recommend later. Reasons in section 3.4.
3. **What "endless sorting" means for the leaderboard.** Recommend: score a single clean generated sort (smallest build), and only add a multi-puzzle run if the board feels too luck-driven after TestFlight.

---

## 3. Game Center

### 3.1 Which Godot iOS path works today

Checked live (2026-12-06):

| Option | State | Verdict |
| --- | --- | --- |
| **Official `godot-sdk-integrations/godot-ios-plugins`** (GameCenter module) | Repo is alive and the GameCenter module still gets PRs (achievement refactor, `GKLeaderboard.submitScore` migration, scene-based presentation fixes, through Apr 2026). But the Releases page has **no 4.x binaries**: latest is `3.5-stable`, Sep 2022. 4.x means building the xcframework yourself from Godot headers, and open issues #47 and #85 document repeated 4.x build failures and undefined symbols. | Works, but you pay a build-toolchain tax with no release artifact to pin. Not first choice. |
| **Godot Apple Plugins** (`migueldeicaza/GodotApplePlugins`, maintained by Xibbon/Xogot) | GDExtension with prebuilt binaries, separate `GodotApplePluginsGameCenter` module, `.gdextension` declares `compatibility_minimum = 4.2` (so 4.3 is in range), listed in the Godot Asset Library as "Godot 4.3+", with a written Game Center integration guide that names the entitlement requirement. **Requires iOS 17.0 / macOS 14.** Its GitHub releases API currently returns nothing, so the addon comes from the Asset Library or Store. | **Recommended.** No native compile, no engine change. Costs the iOS 17 minimum. |
| **GameCenterKit** (`keremvatandas/godot-ios-gamecenter`) | Prebuilt addon, tiny signal-first API, MIT, v1.0.1 (Sep 2026), in the Godot Asset Store. Compatibility: Godot **4.5 to 4.7** only (`compatibility_minimum = "4.5"`). | Cleanest API, but forces an engine upgrade from 4.3 to 4.5+. Not near a release. |
| **Hand-written plugin** (~200 lines Objective-C++ `.gdip`: authenticate, report achievement, submit score, show panels) | Built against Godot 4.3 iOS headers on the same macOS CI runner. Keeps iOS 13, no third-party dependency, one more thing to maintain. | Fallback if the spike in 3.2 fails, or if iOS 13 support matters. |

Recommendation: **Godot Apple Plugins, with a one-day TestFlight spike before committing**, and the hand-written plugin as the fallback. Do not upgrade the engine for GameCenterKit.

### 3.2 The spike (do this first, it gates the build)

On a branch, on a real device through TestFlight:

1. Install the addon under `res://addons/`, add its Game Center `.gdextension` to the iOS export.
2. Add the Game Center capability to the App ID in the Apple developer portal, then regenerate the provisioning profile that the workflow stores as `IOS_PROVISIONING_PROFILE_BASE64`.
3. Add the entitlement (see 3.3), export, and confirm it is in the signed app: `codesign -d --entitlements :- Payload/LittleLines.app` must contain `com.apple.developer.game-center`.
4. Call authenticate, report one achievement, submit one score, open both native panels.
5. Kill and relaunch while signed out, then signed in, and confirm nothing breaks or blocks play.

If steps 1 to 3 do not work in a day, switch to the hand-written plugin. Either way the GDScript adapter interface in 3.5 does not change.

### 3.3 Export preset and Xcode project

Verified in the Godot 4.3 source (`platform/ios/export/export_plugin.cpp` and `misc/dist/ios_xcode/godot_ios/godot_ios.entitlements`): the iOS exporter's only capability toggles are `capabilities/access_wifi`, `capabilities/push_notifications`, `capabilities/performance_gaming_tier`, `capabilities/performance_a12`, and the entitlements template contains exactly one placeholder, `$entitlements_push_notifications`. **There is no Game Center entitlement option in 4.3.** Newer engine versions are reported to expose a preset entitlement toggle, but I could not verify that in the 4.6 exporter source, so treat it as unverified until someone checks the actual engine build.

Consequences for this repo, given CI exports an IPA with no Xcode step:

- **Preset changes** (`export_presets.cfg`, preset 2):
  - `plugins/<AddonName>=true` (iOS plugin enable flag; the exporter writes one per installed plugin).
  - `application/min_ios_version="17.0"` if Godot Apple Plugins is used (or leave 13.0 with the hand-written plugin).
  - `application/targeted_device_family` stays iPhone-only unless iPad is wanted.
- **Entitlement, two workable routes:**
  - **Route A (smallest):** export an Xcode project instead of an IPA in CI. Set `application/export_project_only=true`, export to a folder, patch `godot_ios.entitlements` to add `<key>com.apple.developer.game-center</key><true/>`, keep `CODE_SIGN_ENTITLEMENTS` pointing at it, then `xcodebuild archive` plus `xcodebuild -exportArchive` with an `ExportOptions.plist` (method `app-store-connect`, team ID). Roughly half a day of CI work, and it changes the shape of the release job.
  - **Route B:** export the Xcode project once by hand on a Mac, add the capability in Xcode (which creates the entitlements file and sets the build setting), commit the resulting `godot_ios.entitlements` change if Godot's template directory is vendored, or document the manual step and archive from that Mac. Slower per release, but no CI surgery.
  - Either way: the App ID needs the Game Center capability and the stored profile must be regenerated, or signing will fail with a mismatch.
- **App Store Connect:** enable Game Center on the app record, then create every achievement and the one leaderboard with the exact identifiers used in code (use `com.littleline.game.ach_<id>` so code and console never drift), each with English and Arabic display text. Achievements can be added after release too, but the IDs are permanent.
- **Settings toggle:** authenticate only when the player turns Game Center on in Settings, or opens the achievements screen. Never at launch. A sign-in wall on a cozy puzzle game is exactly what `docs/FUTURE_UPDATES.md` says to avoid.

### 3.4 Android at the same time?

No, and here is why, plainly:

- The Android export in this repo is stale (`docs/IMPLEMENTATION_STATUS.md`: an old debug APK from an earlier UI; no keystore, no AAB, no Play listing).
- Play Games Services needs its own console setup: a Play Console app, Play Games Services configuration, its own achievement and leaderboard IDs, and a linked tester track.
- `godot-sdk-integrations/godot-play-game-services` does support Godot 4.3+, so the work is available whenever it is wanted.

Ship iOS first, behind the same adapter interface, and the Android adapter becomes a 1 to 2 day job in the following release. The in-game achievements layer is what makes that cheap, and it is the part that must ship first anyway.

---

## 4. In-game achievements layer (the source of truth)

Offline, platform-free, and the thing that makes Game Center a mirror rather than a dependency. Matches `docs/FUTURE_UPDATES.md`.

### 4.1 New and changed files

| File | Change |
| --- | --- |
| `data/achievements.json` (new) | Definitions: `{id, event, match, count, name_key, desc_key, hidden, gc_id}`. Data-driven like every other content file. |
| `src/core/meta/achievements.gd` (new, `class_name Achievements`) | Pure rules. `observe(event: String, props: Dictionary) -> Array` returns newly unlocked ids. Holds `counters`, `unlocked`. `to_dict()` / `from_dict()`. No scene tree, matching the `src/core` rule in `docs/ARCHITECTURE.md`. |
| `src/core/meta/nudge_plan.gd` (new, `class_name NudgePlan`) | Pure planner for section 6. Takes profile facts and a `now` timestamp, returns the notification to schedule or `{}`. Fully headless-testable. |
| `src/core/save/save_service.gd` | `CURRENT_VERSION := 3`, add `_v2_to_v3(p)` that creates `meta = {"counters": {}, "unlocked": {}}`, `notify = {...}`, `platform = {...}`. |
| `src/services/game.gd` | `var meta: Achievements`; build in `_build_services()`; add to `profile()` and `_apply_profile()`; add `func meta_event(name: String, props := {}) -> void` that calls `meta.observe()` and emits `signal achievement_unlocked(id: String)`; save on unlock. |
| `src/core/content/content.gd` | Load and validate `achievements.json` (every `name_key`/`desc_key` exists in both locales, every event name is known, every target is reachable from content data). |
| `src/ui/screens/collection_screen.gd` | Third section: unlocked and locked achievements, locked ones shown as a faint outline with their hint text (no spoilers for `hidden`). |
| `src/app/main.gd` | One toast on unlock (`Game.achievement_unlocked`), reusing `show_toast` with a new `toast.achievement` key and honoring reduced motion. Deep-link routing for notification taps in section 6. |
| `src/ui/screens/settings_overlay.gd` | Two rows: "Game Center" (on/off plus status text) and "Come-back nudges" (on/off plus status). Both call `Game.set_setting()` so they persist. |
| `src/ui/puzzle/puzzle_screen.gd` | Pass `stats` into `Game.finish_puzzle(level_id, rt, stats)` so hint/undo/restart achievements and the clean-run score have data. |
| `src/ui/workbench/workbench_screen.gd` | After a successful `Game.merge.merge(...)`, call `Game.meta_event("merge", {"item": res.item, "new_discovery": res.new_discovery})`. |
| `src/ui/world/page_screen.gd` | After a successful `place_decoration` / `place_free`, `Game.meta_event("deco_placed")`; on open with a changed `current_place`, `Game.meta_event("place_visited", {"place": place})`. |
| `src/app/main.gd::_dialog` | After `Story.talk_key(...)` is consumed, `Game.meta_event("resident_talked", {"resident": rid})`. |
| `src/services/game.gd::mark_letter_read` | Add `meta_event("letter_read", {"letter": id})` inside the existing `if not world.letters_read.has(id)` guard. |
| `data/i18n/en.json`, `data/i18n/ar.json` | `ach.<id>.name`, `ach.<id>.desc`, `toast.achievement`, the two settings rows, and the notification strings from section 6. The i18n parity test will catch gaps. |
| `tests/test_achievements.gd` (new), `tests/run_tests.gd` | Counter increments, unlock exactly once, save round trip through v2 -> v3, and the reachability audit (4.3). |

### 4.2 Save shape (version 3)

```
meta:    {counters: {"letters_read": 7, ...}, unlocked: {"ach_letters_5": 1765020000, ...}}
notify:  {permission: "unknown|granted|denied", last_active: 1765020000,
          last_active_date: "2026-12-06", nudge_count: 0, last_nudge: 0,
          asked_at: 0, pending_action: {}}
platform:{gc_enabled: false, gc_authenticated: false, best_score: 0,
          submitted_score: 0, pending_unlocks: [], pending_score: 0}
```

Everything here is small, JSON-safe, and migrated by `_v2_to_v3`. No secrets, no bank-style data, nothing that needs encryption.

### 4.3 Reachability is a test, not a promise

`tests/test_achievements.gd` must assert, from the content data alone:

- every achievement target is at most the maximum obtainable (count the rewards in `projects.json` and `story.json`, the 15 projects, the 19 letters, the 5 visitors, the 7 residents, the 16 dealer types, the 10 hand-made sort levels);
- every `match` value refers to an id that exists in content;
- every `event` is one the code actually emits (a static list in `achievements.gd` checked against the definitions).

Two targets are tight and this is exactly why the test matters: decorations obtainable today are **10** (7 from projects, 3 from visitors, out of 18 defined), and keepsakes obtainable are **7** (6 from projects, 1 from a visitor, out of 8 defined). Set the "all" achievements to those numbers, or the test will fail and say so.

### 4.4 The list (30 achievements)

Signals in the last column are the existing event names (or the one-line additions from 4.1).

| # | Name | Unlocks when | Signal |
| --- | --- | --- | --- |
| 1 | First Lines | Finish any puzzle | `puzzle_completed` with `first_time` |
| 2 | A Spot Restored | Deliver your first project | `commission_completed` |
| 3 | The Quiet Garden, Whole | Restore all 6 garden projects | `commission_completed` then `world.is_page_complete("quiet_garden")` |
| 4 | A Door in the Fence | Travel to Lantern Lane Books | `place_visited` (`world.current_place`) |
| 5 | Every Shelf in Order | Restore all 4 bookshop projects | `commission_completed` + `is_page_complete("lantern_books")` |
| 6 | Market Morning | Travel to Buttonbrook Market | `place_visited` |
| 7 | Every Stall Standing | Restore all 5 market projects | `commission_completed` + `is_page_complete("buttonbrook_market")` |
| 8 | Every Spot Restored | All 15 projects | `world.completed.size() == 15` |
| 9 | Letter Opener | Read your first letter | `letter_read` (new call in `mark_letter_read`) |
| 10 | Five Letters | Read 5 letters | `letter_read`, counter 5 |
| 11 | The Whole Postbag | Read all 19 letters | `letter_read`, counter 19 |
| 12 | A Visitor's Thanks | Help any visitor | `visitor_helped` |
| 13 | Everyone Helped | Help all 5 visitors (juniper, marlo, sage, olive, basil) | `visitor_helped`, 5 distinct ids |
| 14 | Meet the Neighbours | Talk to all 7 residents | `resident_talked`, 7 distinct ids |
| 15 | Two of a Kind | Merge two matching items | `merge` |
| 16 | Top of the Chain | Own the top tier of any chain (garden bench, garden basket, illustrated sign) | `merge` with `new_discovery`, check `merge.discovered` |
| 17 | All Three Chains | Top all three chains | `merge`, check 3/3 |
| 18 | Something to Keep | Find your first keepsake | `commission_completed` / `visitor_helped` then `world.keepsakes.size() >= 1` |
| 19 | Every Keepsake | All 7 obtainable keepsakes | same, target 7 (see 4.3) |
| 20 | A Little Something to Wear | Unlock an outfit | reward `outfit` in `RewardService.grant`, `world.owned_outfits.size() >= 1` |
| 21 | Home Sweet Home | Give the garden your own name | `named` after `WorldState.set_garden_name` returns non-empty |
| 22 | A Name for a Friend | Rename a resident | `named` with `kind == "resident"` |
| 23 | A Little Dressing Up | Place 5 decorations | `deco_placed`, `placed.size() + free_placed.size() >= 5` |
| 24 | Every Spot Dressed | Place all 10 obtainable decorations | `deco_placed`, target 10 (see 4.3) |
| 25 | After Dark | Be in a place while it is night | `place_visited` while `Lighting.at_hour(Lighting.hour_now()).name == "night"`, or the `time_of_day` setting is `night` |
| 26 | Sixteen Ways to Play | Finish one puzzle of each of the 16 dealer types (15 job types plus sort) | `puzzle_completed` with `job_type`, 16 distinct values including `sort` |
| 27 | A Fresh Puzzle | Finish a generated endless sort | `puzzle_completed` with `generated == true` |
| 28 | Twenty Fresh Puzzles | Finish 20 generated puzzles | same, counter 20 |
| 29 | Neat and Tidy | Three stamps on a hand-made sort level | `puzzle_completed` with `new_stamps == 3` |
| 30 | No Help Needed | Finish a puzzle with no hint, undo or restart | `puzzle_completed` with `stats.hints + stats.undos + stats.restarts == 0` |

Keep all 30 if the content audit passes. If it flags 19 or 24, fix the target rather than dropping the achievement. If the count needs to sit lower, drop 10 (redundant with 11) and 23 (redundant with 24).

Presentation rules, from the existing design: no streaks, no timers, nothing missable, one soft toast per unlock (respecting `UI.reduced_motion()`), and the Collection list stays the source of truth even when Game Center is off.

---

## 5. Leaderboard: endless sorting score

### 5.1 Score definition

Only `generated` sort levels count. One clean puzzle is one score.

```
score = round( base * efficiency )
base       = objects * 100 + difficulty * 50     # objects 4..12, difficulty 1..4 -> base 450..1400
efficiency = min_moves / moves                    # 0..1, the solver's optimum over what the player did
```

- `min_moves` and `objects` come from `LevelGenerator.generate()` and are already stored on the level.
- `moves` is `PuzzleRuntime.moves` at completion.
- `difficulty` is the dealer's chosen 1 to 4.

**What counts:** completed generated sort levels, finished in one sitting, with **zero hints, zero undos and zero restarts** (`PuzzleScreen.stats`). Anything else scores 0 and is not submitted. This closes the only real exploit in the current rules: `PuzzleRuntime.undo()` restores a snapshot, which rewinds `moves`, so a player could otherwise undo their way to an artificially perfect move count.

**Range:** 450 to 1400. Bounded, integer, and stable across devices because it is pure arithmetic on data the level already carries.

Why this and not a cumulative run: there is no session concept in the game today (`Game.deal_next()` returns one level at a time, and the results screen offers "next"), so a cumulative score means inventing a run state, a run HUD and a run end condition. If the board feels luck-driven after TestFlight, add a 5-puzzle run that sums five clean scores and ends when the player returns to the page. That is a small, additive change; do not build it first.

### 5.2 What stops cheating

Honest answer: **not much, and no client-side scheme can.** Game Center accepts client-submitted scores and this game has no server to validate them. What this design does:

- The score is bounded by construction. A tampered client can still submit a number; it cannot submit one that looks plausible for a level it did not play without also faking the level.
- Client sanity checks before submit: `level.generated == true`, `min_moves > 0`, `moves >= min_moves`, `objects.size()` matches the level, `score <= objects*100 + difficulty*50`.
- One submission per level id (the seed), and only when the new score beats `platform.submitted_score`.
- The board is cosmetic. No reward, no unlock, no currency is tied to rank, so cheating buys nothing but a number.
- If real integrity is ever wanted: submit `{seed, difficulty, moves, min_moves}` to a tiny verifier (a Cloudflare Worker replaying `LevelGenerator` for that seed would be enough) and store the verified score server-side. Out of scope now, worth one paragraph in the store notes.

### 5.3 Offline and signed out

- `platform.best_score` is kept locally and shown on the results screen and the Collection, always.
- Submission is queued: `platform.pending_score` plus `platform.pending_unlocks` in the save, flushed on the next successful authenticate (best-score leaderboards only accept improvements, so a late submit is safe).
- Signed out: the leaderboard row shows the local best and "Sign in to Game Center to compare". Play is unchanged. No prompt, no modal, no nag.
- Authenticate only on the explicit toggle or when the player opens the achievements/leaderboard panel, never at launch.

---

## 6. Return nudges

### 6.1 Plugin

`godot-mobile-plugins/godot-notification-scheduler` (formerly `cengiz-pz/godot-ios-notification-scheduler-plugin`): one GDScript interface over Android and iOS local notifications, with `has_post_notifications_permission()`, `request_post_notifications_permission()`, `schedule(NotificationData)`, `cancel*`, `open_app_info_settings()`, and `permission_granted` / `permission_denied` / `notification_opened` / `notification_dismissed` signals. It also survives device reboots.

Two things to confirm in the spike: the newest release (v6.0) targets Godot 4.7, so install a version that matches 4.3 (the plugin's installer lets you pick the version); and check that a scheduled notification fires with the app fully closed on a device.

Fallback if no 4.3 build exists: a ~150-line `.gdip` plugin wrapping `UNUserNotificationCenter` with four methods (`request_permission`, `schedule_at(date, title, body, payload)`, `cancel_all`, `take_pending_payload`). Same GDScript interface either way, so the game code does not care.

### 6.2 When the permission is asked

Never at launch. After the **first restored project**, on the results panel or the page right after the delivery animation: a small card, not a modal, "Want a nudge if the garden misses you?" with "Yes, nudge me" and "Not now". Tapping yes calls the system prompt; tapping not now sets `notify.asked_at` and never asks again this install. The reason this timing works: the player has just felt the loop close (items spent, a place changed), which is the only moment the ask means anything.

### 6.3 The lapse trigger

Computed on every pause (`main.gd::_notification`, `NOTIFICATION_APPLICATION_PAUSED`, which already saves):

- `days_away = today_local_date - last_active_date`, using `Time.get_date_dict_from_system()` local calendar dates, not elapsed seconds. This survives DST and timezone moves; a pure timestamp difference does not.
- First nudge: `days_away >= 3`. Second and last: `days_away >= 10`. Both fire at 18:30 local, clamped into quiet hours (6.5).
- If `days_away <= 0` (clock moved back) or `days_away > 60` (clock jumped, or the save is old), rebase `last_active_date` to today and schedule nothing this run.
- `cancel_all()` before every schedule, so there is never more than the intended number pending. iOS caps pending local notifications at 64 per app; we use at most 2.

### 6.4 What the copy uses

`NudgePlan.pick(profile, now)` chooses, in priority order, and only from things that are actually true in the save:

1. **A visitor is waiting** (`Story.active_visitor(content, world, place)`): resident name, wanted item, place.
2. **An unread letter exists** (`Story.unread_letters`): resident name, place.
3. **The nearest unfinished project** (first `available` project with the fewest missing requirements): project name, one missing item, place.
4. **Fallback:** days away and place name.

Names always come from `Loc.t()` at schedule time (`project.<x>.title`, `page.<id>`, `resident.<id>.name`, `UI.item_name()`), so nothing is hard-coded. Because the text is baked into the scheduled notification, `Locale.locale_changed` must cancel and reschedule, otherwise a player who switches to Arabic keeps an English nudge.

### 6.5 Copy, English and Arabic

Keep the title under about 40 characters and the body under about 110, no emoji, no parentheses, no quotes, no leading digit or Latin token, and placeholders kept in the middle of the sentence. Those rules are what keeps Arabic rendering safe in the banner and in the notification centre (bidi mirrors brackets and reorders a leading number).

English:

| Use | Title | Body |
| --- | --- | --- |
| Visitor | `Still hoping for you` | `{resident} is still waiting in {place} for {item}.` |
| Letter | `A letter arrived` | `There is a letter from {resident} waiting in {place}.` |
| Project | `{place} misses you` | `The {project} still needs {item}. Everything else is as you left it.` |
| Fallback | `Your garden is quiet` | `It has been {days} days. Come back whenever you like.` |
| Second nudge | `No rush at all` | `Everything is as you left it in {place}.` |

Arabic (Modern Standard, warm, no imperatives that scold):

| Use | Title | Body |
| --- | --- | --- |
| Visitor | `بانتظارك في {place}` | `{resident} لا يزال ينتظر {item}. لا عجلة، فقط عندما تعود.` |
| Letter | `وصلت رسالة` | `هناك رسالة من {resident} تنتظرك في {place}.` |
| Project | `{place} يفتقدك` | `{project} ما زال يحتاج {item}. كل شيء كما تركته.` |
| Fallback | `حديقتك هادئة` | `مرّت {days} أيام. تعال متى شئت.` |
| Second nudge | `لا عجلة` | `كل شيء في {place} كما تركته.` |

RTL safety checklist for whoever implements it: run the Arabic strings through the existing `tests/test_i18n.gd` parity check, screenshot the banner on a device in both languages, and check one string with a mixed number (`مرّت 3 أيام`) and one with a long place name (`ممر بوتونبروك`) so wrapping does not drop the closing word.

### 6.6 Quiet hours

Deliveries only between **09:00 and 20:30 local**. If the computed time falls outside, move it to 10:00 the same day if it is early, or 10:00 the next day if it is late. No notification is ever scheduled inside the player's night, even for a "night" achievement.

### 6.7 The cap and the return

- `notify.nudge_count` counts nudges actually delivered. At 2, stop scheduling entirely. Nothing is scheduled again until the player comes back.
- Return detection: on `NOTIFICATION_APPLICATION_FOCUS_IN` (already handled in `main.gd::_notification`), if `nudge_count > 0` then `nudge_count = 0`, `last_active = now`, `last_active_date = today`, `cancel_all()`. The app knows it came back because the player is looking at it; no heuristic needed.
- A tapped notification carries `{"action": "page", "place": "<id>"}` (or `{"action": "letter", "id": ...}`). `Main` reads it through the plugin's `notification_opened` payload or a stored pending payload at boot, sets `world.current_place`, and routes with `go("page")`. If the target no longer exists (place not open, letter already read), fall back to the page. Never crash, never show an empty screen.
- The player can turn nudges off in Settings, which cancels everything and sets `notify.permission = "off"`. Turning it back on asks the system permission only if it was never granted.

---

## 7. Failure modes

| Case | Behaviour | Where handled |
| --- | --- | --- |
| Signed out of Game Center | Achievements unlock and show locally; unlocks and best score queue in the save; panels show "Sign in to compare"; nothing blocks play | `platform.pending_unlocks`, `pending_score`, flushed on authenticate |
| Game Center unavailable (restrictions, no network, no Apple ID) | Same as signed out; retried next launch; the toggle shows "Unavailable" | adapter returns `{ok:false}` and logs locally, never a modal |
| Notifications denied | Ask shown once, then never again; Settings row explains and offers `open_app_info_settings()`; no scheduling attempted | `notify.permission = "denied"`, checked before every schedule |
| Permission granted then revoked in iOS Settings | `has_post_notifications_permission()` false on next launch; scheduling silently stops; row updates | same check |
| Reinstall | Local save is gone (no iCloud save today), so the in-game list restarts empty while Game Center still shows server-side achievements and scores. Either state that plainly in the Collection ("synced from Game Center" vs "on this device"), or mirror down on authenticate if the chosen plugin exposes loading achievements | plan for the plain statement; check plugin capability in the spike |
| Offline device | Nudges are local and still fire; scores and unlocks queue; nothing calls the network at launch | planner is pure, adapter is fire-and-forget |
| Timezone change or DST | Fire times are computed in local calendar time and rescheduled on every pause; iOS applies DST to calendar triggers | `Time.get_date_dict_from_system()`, `cancel_all()` before each schedule |
| Clock moved backwards | `days_away <= 0` -> rebase, schedule nothing | planner guard |
| Clock jumped forward (or a save months old) | `days_away > 60` -> rebase, schedule nothing, no burst of stale nudges | planner guard |
| Two devices, one Apple ID | Game Center scores merge server-side; local progress does not; leaderboard shows the higher of the two | acceptable; mention in store notes |
| Save from an older build | `SaveService.migrate()` runs v2 -> v3 and fills the new sections with defaults | `_v2_to_v3` |

---

## 8. Build order and effort

Effort in developer-days, for someone who already knows this codebase. Ordered so the smallest shippable thing lands first, with one exception: the Game Center spike runs on day one in parallel, because it is the only step whose feasibility is unknown.

| Step | Work | Effort | Ships alone? |
| --- | --- | --- | --- |
| 0 | **Game Center spike** (3.2): plugin install, entitlement, one achievement, one score, TestFlight. Decide A or fallback here. | 1 | no, but gates everything store-side |
| 1 | Save v3 + `Achievements` core + `achievements.json` + event hooks + reachability test | 1.5 | yes (headless) |
| 2 | Achievements in the Collection, unlock toast, EN/AR strings, i18n parity | 1 | **yes: this is the first shippable slice, no store SDK at all** |
| 3 | `NudgePlan` + copy + quiet hours + cap + fake-clock tests | 1.5 | yes (headless) |
| 4 | Notification plugin, permission ask after the first project, pause/return hooks, tap routing, device test | 1.5 | yes |
| 5 | Game Center adapter: authenticate on toggle, mirror unlocks, offline queue | 1.5 | with 6 |
| 6 | Leaderboard: score function, sanity checks, submit-once, results-screen best, panel | 1 | with 5 |
| 7 | Settings rows, App Store Connect IDs and text (EN/AR), TestFlight QA pass on a device | 1 | with 5 and 6 |

Total about 10 developer-days, of which the first two (2.5 days) need no store account, no device and no Apple configuration. If the next build must contain Game Center, steps 0, 1, 5, 6 and 7 are the critical path and steps 3 and 4 can follow in the build after.

---

## 9. What cannot be verified without a device

State this plainly to whoever signs the build, because it is the honest limit of this plan:

- **Anything Game Center.** The web build has no native singletons (`Engine.has_singleton(...)` is false), so the adapter is dead code there. Sign-in, achievement banners, score submission, the native panels and the entitlement itself can only be checked on a physical device or through TestFlight.
- **The entitlement and signing.** Whether the regenerated provisioning profile and the patched entitlements file actually produce a Game Center capable signature is a `codesign` and TestFlight question, not a code question.
- **Whether local notifications actually arrive.** Scheduling, permission state and payloads are testable headless with a fake clock; delivery with the app closed, the banner layout in Arabic, and behaviour after a reboot are device-only.
- **iOS 17 minimum** if Godot Apple Plugins is chosen: the effect on installs is an App Store Connect number, not something this repo can tell you.
- **The iOS release workflow itself** has never run (`docs/IMPLEMENTATION_STATUS.md`). Expect the first upload to surface unrelated problems before any of this code is exercised.

Everything else, the achievements rules, counters, migration, score arithmetic, nudge timing, quiet hours, the two-nudge cap and the return reset, is plain GDScript and belongs in `tests/run_tests.gd`, where it can be checked in a headless run on every commit.

---

## 10. Questions for Ali

1. Is raising the iOS minimum from 13.0 to 17.0 acceptable to get Game Center with no engine upgrade? (Yes: Godot Apple Plugins, less code. No: hand-written plugin, keeps 13.0, more build work.)
2. Does Game Center have to be in the very next build, or can the in-game achievements ship first and Game Center follow one build later? The second path removes the only unknown from the critical path.
3. Are the Arabic achievement and notification strings going to get a native read-through before submission? The existing docs flag several Arabic strings as awaiting that review.

---

## 11. Sources checked (2026-12-06)

Repo and docs, read directly from `main`:
- https://github.com/ahmed-m-elgammal/puzzle (`src/services/game.gd`, `src/app/main.gd`, `src/core/save/save_service.gd`, `src/core/world/world_state.gd`, `src/core/world/story.gd`, `src/core/dealer/puzzle_dealer.gd`, `src/core/puzzle/level_generator.gd`, `src/core/puzzle/puzzle_runtime.gd`, `src/core/merge/merge_runtime.gd`, `src/core/economy/reward_service.gd`, `src/ui/puzzle/puzzle_screen.gd`, `src/ui/workbench/workbench_screen.gd`, `src/ui/screens/settings_overlay.gd`, `src/ui/world/page_screen.gd`, `src/ui/art/lighting.gd`, `export_presets.cfg`, `project.godot`, `data/*.json`, `docs/FUTURE_UPDATES.md`, `docs/IMPLEMENTATION_STATUS.md`, `docs/BUILD.md`, `docs/QA_PLAN.md`, `docs/ARCHITECTURE.md`)
- https://github.com/ahmed-m-elgammal/puzzle/blob/main/.github/workflows/ios-testflight.yml

Godot engine, for what the 4.3 iOS exporter can and cannot do:
- https://github.com/godotengine/godot/blob/4.3-stable/platform/ios/export/export_plugin.cpp (capability options and the `$entitlements_push_notifications` placeholder)
- https://github.com/godotengine/godot/blob/4.3-stable/misc/dist/ios_xcode/godot_ios/godot_ios.entitlements
- https://docs.godotengine.org/en/4.3/tutorials/export/exporting_for_ios.html
- https://docs.godotengine.org/en/4.6/tutorials/platform/ios/plugins_for_ios.html (GameCenter singleton API shape)

Plugin and SDK options:
- https://github.com/godot-sdk-integrations/godot-ios-plugins (releases page has only 3.x binaries; issues #47 and #85 on 4.x builds)
- https://github.com/migueldeicaza/GodotApplePlugins and https://xibbon.github.io/GodotApplePlugins/gamecenter_gamecenterguide.html
- https://github.com/keremvatandas/godot-ios-gamecenter (Godot 4.5 to 4.7, v1.0.1)
- https://github.com/godot-sdk-integrations/godot-play-game-services (Godot 4.3+)
- https://github.com/godot-mobile-plugins/godot-notification-scheduler and its docs/README.md
