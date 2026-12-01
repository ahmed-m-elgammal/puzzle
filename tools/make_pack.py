#!/usr/bin/env python3
"""Build packs/manifest.json from packs/source/*.json.
Each source file is a content pack (see docs/OTA.md). The pack file is copied to packs/ and listed with its
sha256. Bump "version" inside a source file to publish an update. Then validate with tools/validate_packs.sh."""
import hashlib, json, glob, os, sys
root = os.path.join(os.path.dirname(__file__), "..", "packs")
base = sys.argv[1] if len(sys.argv) > 1 else ""   # optional absolute URL prefix, else relative to manifest
entries = []
for src in sorted(glob.glob(os.path.join(root, "source", "*.json"))):
    data = open(src, "rb").read()
    pack = json.loads(data)
    assert pack.get("format") == 1 and pack.get("id") and int(pack.get("version", 0)) >= 1, src
    name = "%s-%d.json" % (pack["id"], int(pack["version"]))
    open(os.path.join(root, name), "wb").write(data)
    entries.append({"id": pack["id"], "version": int(pack["version"]), "url": (base + name),
                    "sha256": hashlib.sha256(data).hexdigest(), "size": len(data), "min_app": int(pack.get("min_app", 1))})
json.dump({"format": 1, "packs": entries}, open(os.path.join(root, "manifest.json"), "w"), indent=2)
print("manifest.json with %d pack(s)" % len(entries))
# Sign the manifest. The app only trusts a manifest whose manifest.json.sig verifies against data/ota_public.pem.
# The private key is NOT in the repo: pass its path in OTA_PRIVATE_KEY (keep it offline).
import subprocess, base64
key = os.environ.get("OTA_PRIVATE_KEY", "")
if not key:
    sys.exit("OTA_PRIVATE_KEY is not set: the manifest is unsigned and the app will ignore it")
mf = os.path.join(root, "manifest.json")
sig = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key, mf], check=True, capture_output=True).stdout
open(mf + ".sig", "w").write(base64.b64encode(sig).decode())
print("signed manifest.json.sig")
