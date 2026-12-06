# Future updates

Nothing here is built. Each item says what it needs and what to watch for. The game stays gentle: no streak resets, no countdowns, nothing earned is ever taken away.

## 1. Monetization (not started)
- Model: free to play, one optional one-time unlock, plus cosmetic packs (decorations, garden themes). No energy, no timers, no paywalled puzzles.
- Optional rewarded ads: only when the player taps "watch for a bonus". Never shown after a failure, never to continue, never interrupting a puzzle. A bonus is a few extra ink or one extra hint, never needed to progress.
- RevenueCat for purchases and entitlements (one entitlement for the unlock, consumable-free). Restore purchases button in Settings. Offline: the last known entitlement is kept.
- Work: a purchase service behind an interface (so the web build uses a no-op), settings UI, receipt/entitlement tests with a fake store, store listing compliance (privacy, ads disclosure, kids policies if relevant).
- Risks: ad SDKs often break the web build, so keep them native-only. Check the GDPR/consent flow before any ad SDK ships.

## 2. Android and iOS export and signing (not started)
- Android: an old debug APK existed for an earlier UI. Needs a fresh export with the current UI, a release keystore (kept out of the repo), AAB for Play, adaptive icon, target SDK update.
- iOS: needs a Mac and an Apple developer account, export to Xcode, signing certificates and provisioning, App Store privacy labels, TestFlight.
- Both: real-phone testing for touch, safe areas and notches, orientation lock, fullscreen, audio and battery. Everything so far was checked only in headless runs and desktop screenshots.
- Touch targets: buttons are about 37 to 41 dp at 800x360. Raise them to 48 dp before release.

## 3. Seasonal decoration shelf (parked)
- A shelf of seasonal decorations the player can collect and place. No countdowns and no "gone forever": every season's items stay available and can be earned later.
- Needs: season data, a shelf screen, a way to earn items through normal play, tests that nothing expires.

## 4. Pinker dawn (art)
- Dawn and dusk look alike today. Make dawn pinker and softer and keep dusk amber. Touches the Lighting class sky and overlay colours and the light-grid screenshot job.

## 5. Arabic and right-to-left polish
- A native-sounding rewrite of the Arabic text with a short list of terms for a native speaker to confirm.
- RTL layout checks on every screen: rail position, button order, text alignment, numbers and mixed text, the map, letters and dialogs.
- Font: check the glyph coverage and sizes in Arabic on a real phone.

## 6. More places and puzzle types
- Places are data: pages.json (unlock_after, residents, projects), a place art class, and a node table. Next candidate: Buttonbrook Market (shown faded on the map).
- Per-place decorations: placed decorations are stored per garden today, so decorating and visitors are garden-only. Store placement per place to open them up.
- Puzzle types are dealer plug-ins: a row in PuzzleDealer.TYPES, a board in JobScreen.make_board, a logic class, levels in jobs.json and a validator hook in content.gd. Ideas: jigsaw of a torn letter, a gentle sliding-lantern puzzle, a tidy-the-shelf sorter.

## 7. Daily puzzle
- One hand-picked or seeded puzzle a day, with no streak and no penalty for missing a day. Past dailies stay playable. Uses the dealer's seed and the same rewards.

## 8. Collection book
- A book of every item, decoration, keepsake, letter and resident met. Entries fill in as the player finds things, with a short note each. Builds on the Collection screen, which already shows keepsakes and letters.

## Achievements and leaderboards (Google Play Games, Apple Game Center) - at release, not now

Status: design only. Nothing built. Requested by Ali for release time. Store work (signing, accounts) stays parked until then.

### Design
1. In-game layer first, platform-independent. A small event/stat service (`Achievements`) listens to existing game signals (level completed, project restored, letter read, visitor helped, item merged, place visited) and keeps counters in the save file. An in-game Achievements list (in the Collection screen) works fully offline and is the source of truth.
2. Thin adapters at store-build time: one for Google Play Games Services, one for Apple Game Center. Each only mirrors unlocks and stat values from the in-game layer. If the platform is missing, signed out, or offline, the game works the same and syncs later. On web builds the adapters are absent.
3. Opt-in. Nothing is sent to a platform until the player turns it on in Settings. Update the privacy text when that ships.
4. Gentle only: no timers, no streak-based achievements, nothing can be lost or missed forever, no pop-up spam (one soft toast, honoring Reduced motion).
5. The Godot 4 plugin/SDK choice for Play Games and Game Center must be checked when we get there (maintained plugin versus a small custom native plugin). Not decided.

### Suggested achievements (about 20)
- First steps: First puzzle solved. First letter read. First tool made at the workbench. First thing placed in the garden.
- Places: Restore the garden path. Restore every spot in the Quiet Garden. Visit Lantern Lane Books. Restore every spot in the bookshop.
- Puzzle types (one each): sorting, water, tool repair, pattern planting, route connecting, spot finding, wind chimes.
- Story: Read 5 letters. Read every letter. Help each visitor (juniper, marlo, sage).
- Cozy: Rename the garden. Place 10 decorations. Meet every resident. See the garden at night.
- Collection: Complete one merge chain. Find every keepsake in a place.
Later with the new batch: one for each new puzzle type, and a golden variant.

### Suggested cozy leaderboards (opt-in, no rivalry)
- Spots restored (total).
- Stars gathered (total).
- Daily puzzle stars, only once a daily puzzle exists. Never framed as a streak.
Friends-only view preferred where the platform allows it.

### Work estimate and tests
Event layer plus in-game list with headless tests (counters, unlock rules, save round trip) can be done in one milestone. Adapters need a real device and store console setup, so they cannot be verified in the sandbox.

Detailed implementation plan for the achievements and leaderboards above, plus the return notifications: [docs/game-center-notifications-plan.md](game-center-notifications-plan.md).

## Adaptive systems: candidates (not started, waiting for Ali to pick)
Status in the current build is stated for each. Nothing here is built until Ali chooses.
1. Solver plus reverse-scramble generator. EXISTS for the sorting puzzle: `PuzzleSolver` (breadth-first, validates levels, finds minimum moves, drives hints) and `LevelGenerator` (builds from a solved state, checks with the solver, endless levels). Other puzzle types have their own verifiers (water, route, tool slide, planting, spot, chime, picture-by-numbers line solver) but no generators yet; adding generators for them is possible.
2. Elo-style rating (player skill versus level difficulty): MISSING. Today difficulty is a hand-set number per level plus the frustration lean in the dealer.
3. Bayesian knowledge tracing (per-skill mastery): MISSING.
4. Adaptive hints with a frustration score, offered not forced: EXISTS (`Frustration`: score from rejects, undos, restarts and time; the Hint button glows at 0.5 and gives a more specific hint at 0.8; hints are never forced). The dealer also leans toward familiar types after a frustrating puzzle. Tuned by reasoning only, not by player data.
5. Need-aware merge drops: EXISTS (`NeedDrops`: reward items lean toward what open commissions still lack, with a floor so drops stay varied).
6. Bandit (choose the next puzzle type or reward by what keeps the player playing): MISSING. The dealer is a weighted random with rules, not a learning bandit.
7. Utility AI for residents (what a resident says or does by mood and context): MISSING. Residents use fixed talk lines picked by story state.
8. Adaptive touch tolerance: EXISTS for the sorting board (`TouchTolerance` grows the tap target after taps that hit nothing). Not yet on the other boards (the spot-finding hit radius is fixed and generous).
9. Layered adaptive music: PARTLY. Music and ambience change with place and time of day and crossfade. There are no stems that add or remove layers by puzzle progress or frustration.
