#!/usr/bin/env python3
"""Create the Little Lines Game Center achievements and leaderboard through the App Store Connect API.

Reads the game's own data (data/achievements.json and data/i18n/*.json) so the ids and copy cannot
drift from what the app reports, and creates only what is missing, so it is safe to run twice.

Endpoints are the v2 Game Center ones from Apple's App Store Connect OpenAPI specification
(https://developer.apple.com/sample-code/app-store-connect/app-store-connect-openapi-specification.zip),
fetched 2026-12-07. The v1 create endpoints for achievements and leaderboards are marked deprecated in
that specification, so this uses v2: create the achievement, create its first version, then its
localizations.

Usage:
    python3 tools/asc_game_center_setup.py --dry-run      # print the plan, touch nothing (default)
    python3 tools/asc_game_center_setup.py --apply        # create what is missing

Environment (never printed):
    APPSTORE_API_KEY_ID, APPSTORE_API_ISSUER_ID, APPSTORE_API_PRIVATE_KEY
    PACKAGE_ID (bundle id, default com.littleline.game)
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

import jwt  # PyJWT, installed by the workflow

API = "https://api.appstoreconnect.apple.com"
POINTS = 33
LOCALES = ("en-US", "ar-SA")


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


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true", help="create what is missing (default is a dry run)")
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
    have_ach = {(a.get("attributes") or {}).get("vendorIdentifier") for a in existing_ach}
    existing_lb = paged(f"/v1/gameCenterDetails/{detail_id}/gameCenterLeaderboardsV2?limit=200", tok)
    have_lb = {(b.get("attributes") or {}).get("vendorIdentifier") for b in existing_lb}
    print(f"existing: {len(have_ach)} achievements, {len(have_lb)} leaderboards")

    created = skipped = failed = 0

    for a in achievements:
        vendor = a["gc_id"]
        if vendor in have_ach:
            skipped += 1
            continue
        hidden = bool(a.get("hidden"))
        payload = {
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
                    # The v2 create request requires a versions relationship. Nothing can exist yet,
                    # so it is sent empty and the version is created straight after.
                    "versions": {"data": []},
                },
            }
        }
        print(f"+ achievement {vendor} ({'hidden' if hidden else 'visible'})")
        if not apply:
            created += 1
            continue
        code, body = call("POST", "/v2/gameCenterAchievements", payload, tok)
        if code not in (200, 201):
            print(f"  FAILED {code}: {json.dumps(body)[:400]}")
            failed += 1
            continue
        ach_id = body["data"]["id"]
        code, vbody = call(
            "POST",
            "/v2/gameCenterAchievementVersions",
            {"data": {"type": "gameCenterAchievementVersions",
                      "relationships": {"achievement": {"data": {"type": "gameCenterAchievements", "id": ach_id}}}}},
            tok,
        )
        if code not in (200, 201):
            print(f"  version FAILED {code}: {json.dumps(vbody)[:400]}")
            failed += 1
            continue
        version_id = vbody["data"]["id"]
        for locale in LOCALES:
            name = i18n[locale].get(a["name_key"], "")
            desc = i18n[locale].get(a["desc_key"], "")
            if not name or not desc:
                print(f"  {locale}: missing copy in i18n, skipped")
                continue
            code, lbody = call(
                "POST",
                "/v2/gameCenterAchievementLocalizations",
                {"data": {"type": "gameCenterAchievementLocalizations",
                          "attributes": {"locale": locale, "name": name,
                                         "beforeEarnedDescription": desc,
                                         "afterEarnedDescription": desc},
                          "relationships": {"version": {"data": {"type": "gameCenterAchievementVersions",
                                                                 "id": version_id}}}}},
                tok,
            )
            if code not in (200, 201):
                print(f"  {locale} localization FAILED {code}: {json.dumps(lbody)[:300]}")
                failed += 1
        created += 1

    lb_vendor = "com.littleline.game.endless_sort"
    if lb_vendor in have_lb:
        print(f"= leaderboard {lb_vendor} already exists")
        skipped += 1
    else:
        print(f"+ leaderboard {lb_vendor}")
        if apply:
            code, body = call(
                "POST",
                "/v2/gameCenterLeaderboards",
                {"data": {"type": "gameCenterLeaderboards",
                          "attributes": {"referenceName": "endless_sort",
                                         "vendorIdentifier": lb_vendor,
                                         "defaultFormatter": "INTEGER",
                                         "submissionType": "BEST_SCORE",
                                         "scoreSortType": "DESC",
                                         "scoreRangeStart": "1",
                                         "scoreRangeEnd": "1000000"},
                          "relationships": {"gameCenterDetail": {"data": {"type": "gameCenterDetails", "id": detail_id}},
                                            "versions": {"data": []}}}},
                tok,
            )
            if code not in (200, 201):
                print(f"  FAILED {code}: {json.dumps(body)[:400]}")
                failed += 1
            else:
                lb_id = body["data"]["id"]
                code, vbody = call(
                    "POST",
                    "/v2/gameCenterLeaderboardVersions",
                    {"data": {"type": "gameCenterLeaderboardVersions",
                              "relationships": {"leaderboard": {"data": {"type": "gameCenterLeaderboards", "id": lb_id}}}}},
                    tok,
                )
                if code in (200, 201):
                    version_id = vbody["data"]["id"]
                    for locale in LOCALES:
                        name = i18n[locale].get("lb.title", "Endless sorting best")
                        code, lbody = call(
                            "POST",
                            "/v2/gameCenterLeaderboardLocalizations",
                            {"data": {"type": "gameCenterLeaderboardLocalizations",
                                      "attributes": {"locale": locale, "name": name},
                                      "relationships": {"version": {"data": {"type": "gameCenterLeaderboardVersions",
                                                                             "id": version_id}}}}},
                            tok,
                        )
                        if code not in (200, 201):
                            print(f"  {locale} localization FAILED {code}: {json.dumps(lbody)[:300]}")
                            failed += 1
                else:
                    print(f"  version FAILED {code}: {json.dumps(vbody)[:400]}")
                    failed += 1
        else:
            created += 1

    print(f"\n{'would create' if not apply else 'created'}: {created}, already there: {skipped}, failed: {failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
