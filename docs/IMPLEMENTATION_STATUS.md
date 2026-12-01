# Status (only items that were run are marked done)

Done and run (headless, 1675 tests passing; screenshots at 800x360, 2400x1080 and 2048x1536 landscape):
- Core: content data (10 solver-verified sort levels), puzzle/merge/economy/world/save cores, adaptive features (reverse-scramble generator, frustration-based hint offers, need-aware drops, adaptive touch tolerance, local event log).
- Garden jobs: Watering paths (8), Tool repair (6, A* solver), Pattern planting (6), all data-driven with solvers/verifiers and hint integration. Tool repair pays tools that unlock 3 extra garden spots (flower bed, herb patch, hedge).
- Endowment: rename the garden and residents (20 chars), place decorations anywhere on the ground or in slots, Share button that exports the garden as a PNG (capture tested headless; the browser download itself is not).
- Random puzzle dealer (src/core/dealer/puzzle_dealer.gd): one registry table (TYPES), no 3 in a row, sorting first for 2 puzzles, garden-need weighting, frustration-aware. Puzzles tab removed; Next puzzle / Previous puzzle (replays the most recent puzzle, same seed).
- Time-of-day lighting: dawn/day/dusk/night from the local clock with a settings override, fireflies, shadows, reduced-motion variant.
- More puzzle types: Route and connect, Spot and find, Wind chimes (6 levels each, solvers/verifiers, hint integration).
- Story: 13 letters and memories, 3 visitors who ask for one item (no deadline), rotating resident dialogue, all EN and AR.
- Places: Lantern Lane Books (4 jobs, 2 residents, 3 tools with their own puzzles), a gate in the garden fence and a door in the shop, a hand-drawn map with faded places to come. Decorating and visitors are garden-only.
- Responsive: margins filled on wide and tall screens, safe-area insets on native builds (not run on a device).
- Web build on GitHub Pages with versioned asset names (cache busting). Android debug APK export existed for an earlier UI and has not been rebuilt since.

Not verified: touch targets are about 37 to 41 dp at 800x360 (under 48 dp), 2778x1284 was not reviewed, real phone touch, fullscreen and orientation lock on a phone (iOS Safari has no fullscreen API), Arabic/RTL visuals, audio on device, the share download in a real browser, need-aware drops over a full playthrough, lighting over a real day.

Known gaps: deal history and the last frustration score are in memory only (reset on reload). Endless generated puzzles pay rewards on every play. Dawn and dusk look alike. The herb patch name card overlaps its art at 800x360. Watering paths 3-stamp threshold is strict (exact shortest).
Not started, awaiting Ali's pick (candidates listed in docs/FUTURE_UPDATES.md): Elo rating, Bayesian knowledge tracing, bandit, resident utility AI, layered adaptive music.
Parked: gentle seasonal decoration shelf (no countdowns).

## Audio (added)
Built and run headless: music loop per place (garden, bookshop) and time of day (day, dusk, night; dawn uses day), ambience layer (birds and breeze, breeze, crickets), softer SFX files, crossfades, start after first tap, Music and Sound effects toggles, Music volume and Effects volume sliders (saved), reduced motion lowers ambience. All files are original and generated (CC0), recorded in docs/AUDIO.md. Tests: tests/test_audio.gd (files exist and load, loops are long, every event has a file, size under 2 MB, docs list every file).
Not verified: how it sounds (no ears here), real phone and mobile browser playback, iOS silent switch, loudness balance on real speakers.

## Picture by numbers (nonogram), new puzzle type
Built and run: 6 levels (5x5 up to 7x8) of resident doodles (Pip, Marmalade, Bramble, Wren, Quill, Pip's flower), every one solvable by line logic alone (proved by the validator and by tests). Tap or drag to fill, Cross mode, finished clues dim, hint (mistake first, then a missing cell), undo, restart, reveal with the resident's name. Wrong fills only cost a stamp (3 stamps up to 2 wrong). Dealer plug-in row, JobScreen board, content validator hook, rewards, en and ar strings. Tests: tests/test_nono.gd. Not verified: real finger dragging on a phone (headless input events only), clue legibility on very small phones.

## Word garden, new puzzle type
Built and run: 6 levels (4 letters up to 7) in English and Arabic, each with its own letter set and word list (English: RAIN, BUDS, LEAF, ROSE, PLANT, GARDEN sets; Arabic sets flagged for Ali to confirm in docs/ARABIC_WORDS.md). Tap or drag across the letter ring to spell, Check / Clear / Shuffle, found words fill their slots, bonus words accepted, hints reveal a letter (gentle) or glow the next word (specific), undo, restart. Arabic: right-to-left slot order, isolated-letter tiles, the bottom bar keeps button order (Hint and Undo on the right) and right-aligns the message so the ring never covers the buttons. Dealer plug-in row, JobScreen board, content validator hook (every target must be spellable from the letters, both locales), rewards, en and ar strings. Tests: tests/test_word.gd (166 checks). Not verified: real finger dragging on a phone (headless input events only), whether the Arabic word choices feel right to a native speaker.

## Merge basket, new puzzle type
Built and run: 6 levels on a 4x3 board, goals from the three existing merge chains (seeds, wood, paper): grow a flower pot, a garden basket, a sketch map, mixed baskets up to a garden basket plus an illustrated sign. The basket deals one piece at a time (it waits when the board is full, nothing is ever deleted), drag or tap-select/tap-target to merge two matching pieces into the next tier, tier pips on every piece, new-discovery flash, undo (60 steps), restart, goals panel with have/need, hints (glowing pair or glowing basket). Dealer plug-in row, JobScreen board, content validator hook (chains known, goals growable, greedy-play solvability proof per level), rewards, en and ar strings. Tests: tests/test_merge.gd; headless play finishes levels with 0 misses in exactly min_moves steps. Not verified: real finger dragging on a phone (headless input events only).

## Release plumbing (added 2026-12-01), all UNTESTED on devices and with real keys
- Content estimate: docs/CONTENT_ESTIMATE.md (estimate, not measured on players).
- OTA content packs (data only): src/core/content/content_pack.gd, src/services/pack_service.gd, docs/OTA.md. Headless logic tests pass; live download from a real manifest not exercised.
- Purchases service (RevenueCat adapter, off by default, no UI, nothing gated): src/services/purchases.gd, docs/REVENUECAT.md. Native plugin not installed; Godot 4.3 compatibility unverified.
- Manual GitHub workflows for Android AAB and iOS TestFlight: never run. See docs/RELEASE_SECRETS.md.


## Buttonbrook Market
- Done and tested in code: MarketArt scene (day/dusk/night), 5 stalls, Tansy and Fig, visitors per place (Story.active_visitor takes a place), market puzzle set baked by tests/bake_market.gd from JobGenerator into data/levels/market_jobs.json, data via tools/gen_market.py, strings in tools/i18n_market.py (EN+AR), tests/test_market.gd.
- Untested on a real phone. Arabic market strings are authored by the builder and need a native review. No market music or ambience yet (garden loop plays).
- Player-facing wording: generated puzzles are titled "A fresh puzzle" (was "Endless puzzle").

## Garden puzzle types
- Vine Trail and Seed Rows built with solvers, generators, hints, EN+AR strings, starters and tests (tests/test_garden_types.gd). Untested on a real phone. Arabic strings need Ali's review. No Books or Market types yet (approved for garden only).


## Books and Market puzzle types (built, tested headless, not tested on a real phone)
Shelf Order, Torn Page (Books), Fair Scales, Exact Change (Market). Generators, solvers, hints, tutorials on first boards, 12 baked starters, EN+AR strings. Verified by automated tests and desktop-rendered screenshots only. Touch feel (tap to swap, drag to swap pieces) is untested on a phone. Arabic strings are authored by the builder and need Ali's review. Fair Scales tray shows Latin "R"/"L" letters on used weights in Arabic too (to fix).

## Performance pass (2026-12-01), measured on desktop software rendering only, NOT on a phone
- low_processor_mode on: a screen that is not changing is not re-rendered.
- Job boards, map, Pip bubble, merge view redraw at most 30 fps (was every frame). DButton no longer runs _process unless glowing (before: every button on screen redrew every frame).
- After 20 s without a touch ambient animation slows to 6 fps, after 2 min to 2 fps; first touch restores it.
- App goes to background: save, mute, 5 fps cap; restored on return.
- Known remaining cost: the garden scene is ~1070 draw calls per redraw built by GDScript (wobbly doodle lines recomputed each frame). Caching static layers into textures is the next big battery win and has not been done.
- Probe: JOB=perf2 tests/shoot_jobs.gd. Guards: tests/test_perf.gd.
