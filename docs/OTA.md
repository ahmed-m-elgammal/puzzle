# OTA content packs (data only)

Ship new content without an app update. NOT tested on a real phone. Tested headless: 33 checks in `tests/test_packs.gd` (suite total 2451 passed). The live network download path (HTTPRequest) has not been exercised against a real published manifest yet.

## What it is
- The game checks a hosted manifest (`data/ota_config.json`, key `manifest_url`, default `https://ahmed-m-elgammal.github.io/puzzle/packs/manifest.json`; set `enabled` to false to switch it off).
- It downloads new versioned JSON packs, checks each file's SHA-256 against the manifest and a 2 MB size cap, then checks that the pack passes the existing `Content.validate()` together with the built-in content and any other cached packs.
- Verified packs are cached in `user://packs` and read at the NEXT launch, offline first. A pack never changes the world mid-session.
- Anything fails (no network, 404, bad hash, bad JSON, validator errors, unknown format, corrupt cache) means that pack is skipped and the built-in content runs as before.
- Packs only ADD. They cannot override or remove a built-in id, so saves stay valid and nothing earned can disappear (gentle rule).
- Code: `src/core/content/content_pack.gd` (apply/validate), `src/services/pack_service.gd` (download/cache), hooks in `Game.boot` and `Game.start_pack_check`.

## What can ship via OTA
New items, merge chains, projects, residents, keepsakes, outfits (data only), decorations (data only), new places as data (`pages`), levels for sorting (`levels`), new levels for the existing puzzle types (`jobs`: water_path, tool_repair, pattern_plant, route_connect, spot_find, memory_sequence, nonogram, word_garden, merge_board), letters, visitor scenes, resident talk lines, English and Arabic strings (new keys only, both languages required), and `page_patch` to append projects/residents to an existing place or set `available`.

## What cannot ship via OTA (needs a store release)
- Any GDScript, PCK, native library or other code. Pack keys named script/scripts/gdscript/pck/code/exec are rejected.
- New puzzle types or new mechanics (a job type the app does not know is rejected).
- New art: shapes, scenes (garden, bookshop, market), outfit/keepsake/decoration drawings and resident looks are procedural code. A pack can only reference shapes and scenes the app already knows. Buttonbrook Market now has its scene in the app. A fourth place would need its scene drawn in code, so it needs an app update before its pack can use it.
- New sounds or fonts, new settings or UI screens, changes to save format, SDK or permission changes, and purchase products.
- Changes to existing built-in content (packs cannot override ids).

## Store policy (checked against the official pages today)
- Apple App Store Review Guidelines, rule 2.5.2: apps "may not ... download, install, or execute code which introduces or changes features or functionality of the app". https://developer.apple.com/app-store/review/guidelines/
- Google Play, Device and Network Abuse policy: an app "may not modify, replace, or update itself using any method other than Google Play's update mechanism" and "may not download executable code (such as dex, JAR, .so files) from a source other than Google Play". https://support.google.com/googleplay/android-developer/answer/9888379
Downloading plain JSON data that the app already knows how to interpret is not executable code, which is why this system is data only. This is my reading of the wording, not legal advice; stay inside the "no new behavior" line: do not add pack fields that act like scripts or expressions.

## Pack format (format 1)
```json
{
  "format": 1, "id": "autumn_pack", "version": 1, "min_app": 1,
  "items": [], "chains": [], "projects": [], "residents": [],
  "keepsakes": [], "outfits": [], "decorations": [], "pages": [],
  "levels": {"quiet_garden": []},
  "jobs": {"word_garden": []},
  "page_patch": {"quiet_garden": {"projects": ["new_project_id"]}},
  "story": {"letters": [], "talk": [], "visitors": []},
  "i18n": {"en": {"key": "text"}, "ar": {"key": "نص"}}
}
```
Entry shapes are the same as the files in `data/` (see docs/DATA_DICTIONARY.md and docs/CONTENT_AUTHORING.md). A working example is `packs/examples/example_letters.json`. Every new string key must exist in en and ar.

## How to publish a pack
1. Write the pack as `packs/source/<name>.json`. Bump `version` (integer) to replace an older version of the same `id`.
2. Validate: `godot --headless --path . --script tests/validate_packs.gd` (prints PACKS applied=N rejected=0). Fix anything it rejects.
3. Build the manifest: `python3 tools/make_pack.py` (writes `packs/<id>-<version>.json` and `packs/manifest.json` with SHA-256 hashes).
4. Deploy: copy the `packs/` folder (without `source/` and `examples/`) into the Pages site as `/packs/` and push gh-pages. In the deploy recipe: `mkdir -p build/web/packs && cp packs/*.json build/web/packs/` before the gh-pages commit. Packs need no web or app rebuild.
5. Players pick it up on their next launch with network, and see it the launch after that.
To retire a pack, remove it from the manifest. Players keep what they already cached.

## Honest limits
- The manifest is SIGNED (RSA-3072, SHA-256). The app downloads `manifest.json` and `manifest.json.sig`, and ignores everything unless the signature verifies against `data/ota_public.pem` (embedded in the app). Pack files are checked against the SHA-256 in the signed manifest, must stay on the manifest's own https folder, max 20 packs, manifest max 256 KB, pack max 2 MB.
- The PRIVATE key is never in the repo. It lives at ~/ota/ota_private.pem in the builder's workspace and must be moved to Ali's own safe storage; losing it means no more OTA until an app update ships a new public key. `OTA_PRIVATE_KEY=/path/ota_private.pem python3 tools/make_pack.py` signs when publishing.
- Tested: tests/test_packs.gd (signature, tamper, wrong key, url rules) and an end-to-end run against a local server with tests/ota_e2e.gd (signed manifest downloads a good pack, a pack that tries to override built-in content is not kept, a manifest changed after signing is refused, offline leaves built-in content). Not tested: a real phone or the real GitHub Pages host (no manifest is published yet, so the app gets a 404 and does nothing).
- Content already in someone's save is never removed.
- Web builds fetch from the same Pages site; CORS is fine on the same origin. Android/iOS not tested.
