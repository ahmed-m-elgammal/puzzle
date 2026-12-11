class_name ContentPack
extends RefCounted
## Data-only OTA content packs. A pack is plain JSON that ADDS content to the built-in data.
## It never carries code (no GDScript, no PCK), never overrides or removes built-in ids,
## and is only used when the existing Content.validate() passes with it applied.

const FORMAT := 1
const MAX_PACK_BYTES := 2 * 1024 * 1024
const ARRAY_KEYS := {"items": "items", "chains": "chains", "projects": "projects", "residents": "residents",
	"keepsakes": "keepsakes", "outfits": "outfits", "decorations": "decorations", "pages": "pages"}
const PAGE_PATCH_KEYS := ["available", "projects", "residents"]

static func sha256_of(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()

## True when `sig_b64` (base64 RSA-SHA256, PKCS#1 v1.5, as made by `openssl dgst -sha256 -sign`) is a valid signature of `bytes`
## under the public key in `pem`. Any problem (bad key, bad base64, wrong signature) is simply false.
static func verify_signature(bytes: PackedByteArray, sig_b64: String, pem: String) -> bool:
	if bytes.size() == 0 or pem.strip_edges() == "" or sig_b64.strip_edges() == "":
		return false
	var key := CryptoKey.new()
	if key.load_from_string(pem, true) != OK:
		return false
	var sig := Marshalls.base64_to_raw(sig_b64.strip_edges())
	if sig.size() == 0:
		return false
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return Crypto.new().verify(HashingContext.HASH_SHA256, ctx.finish(), sig, key)

## Pack URLs must stay on the manifest's own host folder (https), never elsewhere.
static func url_allowed(url: String, manifest_url: String) -> bool:
	if not url.begins_with("http"):
		return not url.contains("..") and not url.contains(":")
	return url.begins_with(manifest_url.get_base_dir() + "/") and not url.contains("..")

## Checks size and hash of downloaded bytes, then parses. Returns {"pack": Dictionary, "errors": Array}.
static func parse_verified(bytes: PackedByteArray, expected_sha256: String) -> Dictionary:
	if bytes.size() == 0 or bytes.size() > MAX_PACK_BYTES:
		return {"pack": {}, "errors": ["pack size %d is outside 1..%d bytes" % [bytes.size(), MAX_PACK_BYTES]]}
	if expected_sha256 == "" or sha256_of(bytes) != expected_sha256.to_lower():
		return {"pack": {}, "errors": ["pack hash does not match the manifest"]}
	var parsed = JSON.parse_string(bytes.get_string_from_utf8())
	if not (parsed is Dictionary):
		return {"pack": {}, "errors": ["pack is not a JSON object"]}
	return {"pack": parsed, "errors": []}

## Applies a pack to an already loaded Content. Returns error strings (empty means applied).
## On any error the caller must throw this Content away and load a clean one.
static func apply(c: Content, pack: Dictionary) -> Array:
	var errs: Array = []
	if int(pack.get("format", 0)) != FORMAT:
		return ["unsupported pack format %s" % str(pack.get("format", "none"))]
	for forbidden in ["script", "scripts", "gdscript", "pck", "code", "exec"]:
		if pack.has(forbidden):
			return ["pack contains forbidden key %s" % forbidden]
	var maps := {"items": c.items, "chains": c.chains, "projects": c.projects, "residents": c.residents,
		"keepsakes": c.keepsakes, "outfits": c.outfits, "decorations": c.decorations, "pages": c.pages}
	for key in ARRAY_KEYS:
		for d in pack.get(key, []):
			if not (d is Dictionary) or not d.has("id"):
				errs.append("%s entry without id" % key)
				continue
			if maps[key].has(d.id):
				errs.append("%s %s already exists (packs cannot override built-in content)" % [key, d.id])
				continue
			maps[key][d.id] = d
			if key == "projects":
				c.project_order.append(d.id)
			elif key == "pages":
				c.page_order.append(d.id)
	var lv_map: Dictionary = pack.get("levels", {})
	for page_id in lv_map:
		if not c.pages.has(page_id):
			errs.append("levels for missing page %s" % page_id)
			continue
		if not c.level_order.has(page_id):
			c.level_order[page_id] = []
		for lv in lv_map[page_id]:
			if c.levels.has(lv.id):
				errs.append("level %s already exists" % lv.id)
				continue
			c.levels[lv.id] = lv
			c.level_order[page_id].append(lv.id)
	var job_map: Dictionary = pack.get("jobs", {})
	for jt in job_map:
		if not c.job_order.has(jt):
			errs.append("unknown job type %s (new puzzle types need an app update)" % jt)
			continue
		for lv in job_map[jt]:
			if c.jobs.has(lv.id):
				errs.append("job %s already exists" % lv.id)
				continue
			if lv.get("type", "") != jt:
				errs.append("job %s has type %s but is listed under %s" % [lv.id, lv.get("type", ""), jt])
				continue
			c.jobs[lv.id] = lv
			c.job_order[jt].append(lv.id)
	var patch: Dictionary = pack.get("page_patch", {})
	for page_id in patch:
		if not c.pages.has(page_id):
			errs.append("page_patch for missing page %s" % page_id)
			continue
		for k in patch[page_id]:
			if not PAGE_PATCH_KEYS.has(k):
				errs.append("page_patch key %s is not allowed" % k)
			elif k == "available":
				c.pages[page_id]["available"] = bool(patch[page_id][k])
			else:
				var arr: Array = c.pages[page_id].get(k, [])
				for v in patch[page_id][k]:
					if not arr.has(v):
						arr.append(v)
				c.pages[page_id][k] = arr
	var story: Dictionary = pack.get("story", {})
	for lt in story.get("letters", []):
		c.letters.append(lt)
	for tl in story.get("talk", []):
		c.talk.append(tl)
	for v in story.get("visitors", []):
		if c.visitors.has(v.id):
			errs.append("visitor %s already exists" % v.id)
		else:
			c.visitors[v.id] = v
			c.visitor_order.append(v.id)
	if not errs.is_empty():
		return errs
	errs.append_array(validate_i18n(pack.get("i18n", {})))
	if not errs.is_empty():
		return errs
	return c.validate()

## New keys only, and every key must exist in both languages.
static func validate_i18n(i18n: Dictionary) -> Array:
	var errs: Array = []
	var primary := Locales.primary()
	var base: Dictionary = i18n.get(primary, {})
	if base.is_empty():
		for code in i18n:
			if not (i18n[code] as Dictionary).is_empty():
				errs.append("string pack has %s text but no %s text" % [code, primary])
		return errs
	for code in i18n:
		if code == primary:
			continue
		var other: Dictionary = i18n.get(code, {})
		for k in base:
			if not other.has(k):
				errs.append("string %s has no %s text" % [k, code])
		for k in other:
			if not base.has(k):
				errs.append("string %s has no %s text" % [k, primary])
	return errs

## Full pipeline used by the game and tests. Loads built-ins, applies packs in order, validates.
## A pack that fails is skipped and reported; the result is always a valid Content.
static func build_content(packs: Array, root: String = "res://data") -> Dictionary:
	var c := Content.new()
	c.load_all(root)
	var applied: Array = []
	var rejected: Array = []
	var strings := {}
	for code in Locales.codes():
		strings[code] = {}
	for p in packs:
		var trial := Content.new()
		trial.load_all(root)
		for a in applied:
			apply(trial, a)
		var errs := apply(trial, p)
		if errs.is_empty():
			c = trial
			applied.append(p)
			for l in strings:
				for k in p.get("i18n", {}).get(l, {}):
					strings[l][k] = p.i18n[l][k]
		else:
			rejected.append({"id": str(p.get("id", "?")), "errors": errs})
	return {"content": c, "applied": applied, "rejected": rejected, "strings": strings}
