#!/usr/bin/env python3
"""Create the Little Lines Game Center achievements and leaderboard through the App Store Connect API.

Reads the game's own data (data/achievements.json and data/i18n/*.json) so the ids and copy cannot
drift from what the app reports, and fills in only what is missing, so it is safe to run twice.

Endpoints are the v2 Game Center ones from Apple's App Store Connect OpenAPI specification
(https://developer.apple.com/sample-code/app-store-connect/app-store-connect-openapi-specification.zip),
fetched 2026-12-07. The v1 create endpoints for achievements and leaderboards are deprecated in that
specification, so this uses v2: create the achievement, then localize its version.

Apple creates the first version of an achievement (or leaderboard) as part of the create call, and only
one version can be inflight at a time, so this never posts a second version for a resource that already
has one: it looks the existing version up and writes the localizations onto it. Posting a fresh version
is what failed the 2026-12-07 run with 409 STATE_ERROR.ACHIEVEMENT_INFLIGHT_VERSION_EXISTS.

Usage:
    python3 tools/asc_game_center_setup.py --dry-run      # print the plan, touch nothing (default)
    python3 tools/asc_game_center_setup.py --apply        # create and fill in what is missing

Environment (never printed):
    APPSTORE_API_KEY_ID, APPSTORE_API_ISSUER_ID, APPSTORE_API_PRIVATE_KEY
    PACKAGE_ID (bundle id, default com.littleline.game)
"""

from __future__ import annotations

import argparse
import json
import os
import time
import urllib.error
import urllib.request
from pathlib import Path

import jwt  # PyJWT, installed by the workflow

API = "https://api.appstoreconnect.apple.com"
POINTS = 33
LOCALES = ("en-US", "ar-SA")
# Version states in which localizations can still be written.
EDITABLE_STATES = (
    "PREPARE_FOR_SUBMISSION",
    "READY_FOR_REVIEW",
    "WAITING_FOR_REVIEW",
    "DEVELOPER_REJECTED",
    "REJECTED",
)

# resource type -> (version type, version relationship name, version relationship type)
VERSION_KINDS = {
    "gameCenterAchievements": ("gameCenterAchievementVersions", "achievement", "gameCenterAchievements"),
    "gameCenterLeaderboards": ("gameCenterLeaderboardVersions", "leaderboard", "gameCenterLeaderboards"),
}


def key_path() -> Path:
    key_id = os.environ["APPSTORE_API_KEY_ID"]
    p = Path(os.environ.get("APPSTORE_API_KEY_FILE", f"/tmp/AuthKey_{key_id}.p8"))
    if not p.is_file():
        raise SystemExit(f"API key file not found: {p}")
    return p


def token() -> str:
    key_id = os.environ["APPSTORE_API_KEY_ID"]
    issuer = os.environ["APPSTORE_API_ISSUER_ID"]
    private_key = key_path().read_text()
    now = int(time.time())
    payload = {"iss": issuer, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"}
    return jwt.encode(payload, private_key, algorithm="ES256", headers={"kid": key_id, "typ": "JWT"})


def call(method: str, path: str, body: dict | None = None, tok: str | None = None) -> tuple[int, dict]:
    url = path if path.startswith("http") else API + path
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", f"Bearer {tok or token()}")
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read()
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"raw": raw.decode(errors="replace")[:800]}


def paged(path: str, tok: str) -> list[dict]:
    out: list[dict] = []
    url = path
    while url:
        code, body = call("GET", url, tok=tok)
        if code != 200:
            raise SystemExit(f"GET {url} -> {code}: {json.dumps(body)[:400]}")
        out.extend(body.get("data", []))
        url = (body.get("links") or {}).get("next")
    return out


def load_game_data() -> tuple[list[dict], dict[str, dict]]:
    root = Path(__file__).resolve().parent.parent
    raw = json.loads((root / "data" / "achievements.json").read_text())
    achievements = raw["achievements"] if isinstance(raw, dict) else raw
    i18n = {}
    for locale in LOCALES:
        f = root / "data" / "i18n" / f"{locale.split('-')[0]}.json"
        i18n[locale] = json.loads(f.read_text())
    return achievements, i18n


def pick_version(versions: list[dict]) -> str | None:
    """The version to localize: the editable one, else the newest, else nothing."""
    for v in versions:
        if (v.get("attributes") or {}).get("state") in EDITABLE_STATES:
            return v["id"]
    if versions:
        return versions[0]["id"]
    return None


def ensure_version(resource_type: str, resource_id: str, tok: str) -> tuple[str | None, str]:
    """Return (version id, note). Creates a version only when the resource has none."""
    version_type, rel_name, rel_type = VERSION_KINDS[resource_type]
    versions = paged(f"/v2/{resource_type}/{resource_id}/versions?limit=50", tok)
    version_id = pick_version(versions)
    if version_id:
        state = (versions[0].get("attributes") or {}).get("state", "?")
        return version_id, f"existing version {version_id} ({state})"
    code, body = call(
        "POST",
        f"/v2/{version_type}",
        {"data": {"type": version_type, "relationships": {rel_name: {"data": {"type": rel_type, "id": resource_id}}}}},
        tok,
    )
    if code not in (200, 201):
        return None, f"version create FAILED {code}: {json.dumps(body)[:300]}"
    return body["data"]["id"], "created version"


def sync_localizations(
    resource_type: str,
    version_id: str,
    rows: dict[str, dict],
    tok: str,
    apply: bool,
) -> int:
    """Create or update one localization per locale. rows: locale -> attribute dict. Returns failures."""
    version_type = VERSION_KINDS[resource_type][0]
    collection = resource_type.replace("gameCenterAchievements", "gameCenterAchievementLocalizations").replace(
        "gameCenterLeaderboards", "gameCenterLeaderboardLocalizations"
    )
    existing = paged(f"/v2/{version_type}/{version_id}/localizations?limit=50", tok)
    have = {(l.get("attributes") or {}).get("locale"): l for l in existing}
    failures = 0
    for locale, attrs in rows.items():
        current = have.get(locale)
        if current is None:
            print(f"  localization {locale}: add")
            if not apply:
                continue
            code, body = call(
                "POST",
                f"/v2/{collection}",
                {
                    "data": {
                        "type": collection,
                        "attributes": {"locale": locale, **attrs},
                        "relationships": {"version": {"data": {"type": version_type, "id": version_id}}},
                    }
                },
                tok,
            )
            if code not in (200, 201):
                print(f"  localization {locale} FAILED {code}: {json.dumps(body)[:300]}")
                failures += 1
            continue
        old = current.get("attributes") or {}
        if all(old.get(k) == v for k, v in attrs.items()):
            print(f"  localization {locale}: up to date")
            continue
        print(f"  localization {locale}: update")
        if not apply:
            continue
        code, body = call(
            "PATCH",
            f"/v2/{collection}/{current['id']}",
            {"data": {"type": collection, "id": current["id"], "attributes": attrs}},
            tok,
        )
        if code != 200:
            print(f"  localization {locale} FAILED {code}: {json.dumps(body)[:300]}")
            failures += 1
    return failures


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true", help="create and fill in what is missing (default is a dry run)")
    ap.add_argument("--dry-run", action="store_true", help="print the plan only")
    args = ap.parse_args()
    apply = args.apply and not args.dry_run

    bundle_id = os.environ.get("PACKAGE_ID", "com.littleline.game")
    tok = token()
    print(f"mode: {'APPLY' if apply else 'DRY RUN'}")

    code, body = call("GET", f"/v1/apps?filter[bundleId]={bundle_id}&limit=1", tok=tok)
    if code != 200 or not body.get("data"):
        raise SystemExit(f"could not find app {bundle_id}: {code} {json.dumps(body)[:300]}")
    app_id = body["data"][0]["id"]
    print(f"app {bundle_id} -> {app_id}")

    code, body = call("GET", f"/v1/apps/{app_id}/gameCenterDetail", tok=tok)
    if code != 200 or not body.get("data"):
        raise SystemExit(
            f"Game Center is not enabled on this app record, or the key cannot read it: {code} "
            f"{json.dumps(body)[:300]}"
        )
    detail_id = body["data"]["id"]
    print(f"gameCenterDetail -> {detail_id}")

    achievements, i18n = load_game_data()
    existing_ach = paged(f"/v1/gameCenterDetails/{detail_id}/gameCenterAchievementsV2?limit=200", tok)
    have_ach = {(a.get("attributes") or {}).get("vendorIdentifier"): a["id"] for a in existing_ach}
    existing_lb = paged(f"/v1/gameCenterDetails/{detail_id}/gameCenterLeaderboardsV2?limit=200", tok)
    have_lb = {(b.get("attributes") or {}).get("vendorIdentifier"): b["id"] for b in existing_lb}
    print(f"existing: {len(have_ach)} achievements, {len(have_lb)} leaderboards")

    created = already = failed = 0

    for a in achievements:
        vendor = a["gc_id"]
        hidden = bool(a.get("hidden"))
        ach_id = have_ach.get(vendor)
        print(f"{'=' if ach_id else '+'} achievement {vendor} ({'hidden' if hidden else 'visible'})")
        if not apply:
            if ach_id:
                already += 1
            else:
                created += 1
            continue
        if ach_id is None:
            code, body = call(
                "POST",
                "/v2/gameCenterAchievements",
                {
                    "data": {
                        "type": "gameCenterAchievements",
                        "attributes": {
                            "referenceName": vendor,
                            "vendorIdentifier": vendor,
                            "points": POINTS,
                            "showBeforeEarned": not hidden,
                            "repeatable": False,
                        },
                        "relationships": {
                            "gameCenterDetail": {"data": {"type": "gameCenterDetails", "id": detail_id}},
                            # The v2 create request requires this relationship. Sending it empty is
                            # what tells Apple to make the achievement's first version itself.
                            "versions": {"data": []},
                        },
                    }
                },
                tok,
            )
            if code not in (200, 201):
                print(f"  create FAILED {code}: {json.dumps(body)[:400]}")
                failed += 1
                continue
            ach_id = body["data"]["id"]
            created += 1
        else:
            already += 1

        version_id, note = ensure_version("gameCenterAchievements", ach_id, tok)
        if version_id is None:
            print(f"  {note}")
            failed += 1
            continue
        print(f"  {note}")

        rows = {}
        for locale in LOCALES:
            name = i18n[locale].get(a["name_key"], "")
            desc = i18n[locale].get(a["desc_key"], "")
            if not name or not desc:
                print(f"  {locale}: missing copy in i18n, skipped")
                continue
            rows[locale] = {"name": name, "beforeEarnedDescription": desc, "afterEarnedDescription": desc}
        failed += sync_localizations("gameCenterAchievements", version_id, rows, tok, apply)

    lb_vendor = "com.littleline.game.endless_sort"
    lb_id = have_lb.get(lb_vendor)
    print(f"{'=' if lb_id else '+'} leaderboard {lb_vendor}")
    if not apply:
        if lb_id:
            already += 1
        else:
            created += 1
    else:
        if lb_id is None:
            code, body = call(
                "POST",
                "/v2/gameCenterLeaderboards",
                {
                    "data": {
                        "type": "gameCenterLeaderboards",
                        "attributes": {
                            "referenceName": "endless_sort",
                            "vendorIdentifier": lb_vendor,
                            "defaultFormatter": "INTEGER",
                            "submissionType": "BEST_SCORE",
                            "scoreSortType": "DESC",
                            "scoreRangeStart": "1",
                            "scoreRangeEnd": "1000000",
                        },
                        "relationships": {
                            "gameCenterDetail": {"data": {"type": "gameCenterDetails", "id": detail_id}},
                            "versions": {"data": []},
                        },
                    }
                },
                tok,
            )
            if code not in (200, 201):
                print(f"  create FAILED {code}: {json.dumps(body)[:400]}")
                failed += 1
                lb_id = None
            else:
                lb_id = body["data"]["id"]
                created += 1
        else:
            already += 1

        if lb_id:
            version_id, note = ensure_version("gameCenterLeaderboards", lb_id, tok)
            if version_id is None:
                print(f"  {note}")
                failed += 1
            else:
                print(f"  {note}")
                rows = {locale: {"name": i18n[locale].get("lb.title", "Endless sorting best")} for locale in LOCALES}
                failed += sync_localizations("gameCenterLeaderboards", version_id, rows, tok, apply)

    print(f"\n{'would create' if not apply else 'created'}: {created}, already there: {already}, failed: {failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
