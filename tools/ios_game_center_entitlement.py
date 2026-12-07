#!/usr/bin/env python3
"""Add the Game Center entitlement to an exported Godot iOS Xcode project.

Godot 4.3's iOS exporter has no Game Center capability switch, and its
entitlements template only substitutes the push-notification placeholder, so the
entitlement has to be added to the generated file after the export and before
the archive.

Usage:
    godot --headless --export-release iOS build/ios/LittleLines.ipa   # or export the Xcode project
    python3 tools/ios_game_center_entitlement.py build/ios
    xcodebuild ...                                                     # archive from there

The script is idempotent: running it twice changes nothing. It looks for
godot_ios/godot_ios.entitlements inside the given directory (that is the file
Godot writes) and falls back to any single *.entitlements file it finds.
"""

from __future__ import annotations

import plistlib
import sys
from pathlib import Path

KEY = "com.apple.developer.game-center"


def find_entitlements(root: Path) -> Path:
    preferred = root / "godot_ios" / "godot_ios.entitlements"
    if preferred.is_file():
        return preferred
    matches = sorted(root.rglob("*.entitlements"))
    if len(matches) == 1:
        return matches[0]
    if not matches:
        raise SystemExit(
            f"no .entitlements file under {root}. Export the Xcode project first "
            f"(the exporter writes godot_ios/godot_ios.entitlements)."
        )
    listing = "\n  ".join(str(m) for m in matches)
    raise SystemExit(f"more than one .entitlements file under {root}:\n  {listing}")


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__.strip().splitlines()[-1], file=sys.stderr)
        print("usage: ios_game_center_entitlement.py <export-dir>", file=sys.stderr)
        return 2

    path = find_entitlements(Path(argv[1]))
    with path.open("rb") as fh:
        data = plistlib.load(fh)

    if data.get(KEY) is True:
        print(f"already set in {path}")
        return 0

    data[KEY] = True
    with path.open("wb") as fh:
        plistlib.dump(data, fh, fmt=plistlib.FMT_XML)

    print(f"added {KEY} to {path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
