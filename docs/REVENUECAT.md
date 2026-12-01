# RevenueCat plumbing (OFF by default)

Status: generic plumbing only. No paywall, no price, nothing in the game is gated. Untested: no real keys, no device, and the native plugin is NOT installed in the repo yet. The 13 headless tests cover the service logic with a fake backend only.

## Is there an official Godot SDK?
No official RevenueCat Godot SDK was found. RevenueCat's own SDK reference lists none, and a RevenueCat staff reply in their community forum says they had no plans to support Godot (that thread is from 2023, last activity Apr 2025: https://community.revenuecat.com/sdks-51/revenuecat-godot-integration-3334 ). I cannot confirm today that nothing has changed; check https://www.revenuecat.com/docs/platform-resources/sdk-reference before installing.
Route chosen: the community plugin godot-x/revenuecat (MIT), which wraps the official native iOS and Android RevenueCat SDKs: https://github.com/godot-x/revenuecat , Asset Library https://godotengine.org/asset-library/asset/4493 . Two risks: it is a community project, and its README lists Godot 4.7 as its target while this game is on Godot 4.3, so compatibility with 4.3 is unverified. If it does not work on 4.3, options are moving the game to the Godot version it targets, or another plugin behind the same service. Because gameplay only talks to `Purchases`, swapping the plugin means changing one adapter class.
Other route noted: werdnahull/purchases-godot (older GDScript port, Android only). Not used.

## How the code is arranged
- `src/services/purchases.gd` (`Purchases`): the only thing gameplay should use. Held as `Game.purchases`, started in `main.gd`.
- Backends: `NoopBackend` (web, desktop, disabled, no key, or plugin missing: every call fails cleanly) and `RevenueCatBackend` (iOS/Android only, adapts the plugin singleton `GodotxRevenueCat`).
- API: `is_active()`, `has_entitlement(id)`, `is_full_garden()` (the "Full Garden" unlock stub, entitlement id from config), `buy_full_garden()`, `restore_purchases()`; signals `entitlements_changed`, `purchase_finished(ok, message)`, `restore_finished(ok, restored, message)`.
- Gentle rule: owned entitlements are cached on the device (user://purchases_cache.json) and a failed or empty refresh never removes them.
- No-op on web: the web build never loads the plugin.

## Where to paste keys
Public SDK keys only (RevenueCat calls them public API keys; they are meant to ship in the app: https://www.revenuecat.com/docs/projects/authentication ). NEVER put a secret API key (sk_...) anywhere in this repo or the app.
1. Local/dev: copy `data/purchases_config.template.json` to `data/purchases_config.json` (gitignored), set `"enabled": true`, fill `ios_api_key` (starts `appl_`) and `android_api_key` (starts `goog_`).
2. CI builds: set GitHub repository VARIABLES (not secrets) `REVENUECAT_IOS_API_KEY` and `REVENUECAT_ANDROID_API_KEY` (Settings > Secrets and variables > Actions > Variables). Both release workflows write `data/purchases_config.json` from them before exporting. If neither is set, the build has purchases off.
3. `entitlement_id` (default `full_garden`) and `full_garden_product_id` (default `full_garden`) in the config must match what you create below.

## RevenueCat dashboard setup (one-time)
1. Create a RevenueCat project, add an iOS app and an Android app using the same bundle id / package name as `PACKAGE_ID` (`com.littleline.game`) (see docs/RELEASE_SECRETS.md).
2. Create the product in each store: a NON-CONSUMABLE (iOS) / one-time in-app product (Google Play) with id `full_garden`. Products: https://www.revenuecat.com/docs/offerings/products-overview
3. In RevenueCat add the product, create an Entitlement named `full_garden` and attach the product: https://www.revenuecat.com/docs/getting-started/entitlements
4. Optionally add an Offering for later paywalls. Not needed by the current code.
5. Copy each app's public API key into the variables above.
6. Test with RevenueCat's Test Store or store sandbox accounts before any real release.

## Plugin install (not done yet, needs a Godot 4.3 compatibility check)
Install `godotx_revenuecat` per its README (addons/, android/revenuecat, ios/plugins/revenuecat), enable it in Project Settings > Plugins, tick it in the Android (Gradle build) and iOS export presets. Then run a debug build on a real device with a sandbox account. I have not done any of this.

## Monetization package
Ali has not chosen one. Suggested option A (free, one-time Full Garden unlock, cosmetics) fits this plumbing: one non-consumable and one entitlement. Cosmetic packs would be more products and entitlements, still no new code in the service. What "Full Garden" actually unlocks is undecided, so nothing checks it, and any paywall UI waits for that decision (and must stay gentle: no countdowns, nothing earned is taken away).
