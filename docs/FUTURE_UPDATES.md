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
