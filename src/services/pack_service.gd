class_name PackService
extends Node
## OTA content packs: reads cached, verified packs at boot (offline first) and, when enabled and online,
## checks a hosted manifest in the background. Newly downloaded packs apply on the NEXT launch so the
## world never changes under the player mid-session. Any failure leaves the built-in content in place.
## Data only. No code is ever downloaded or executed.

const CONFIG_PATH := "res://data/ota_config.json"
const CACHE_DIR := "user://packs"
const PUBLIC_KEY_PATH := "res://data/ota_public.pem"
const MAX_MANIFEST_BYTES := 256 * 1024
const MAX_PACKS_PER_MANIFEST := 20
signal checked(downloaded: int)

var config: Dictionary = {}
var last_status := "idle"
var _http: HTTPRequest
var _queue: Array = []
var _downloaded := 0
var _manifest_bytes := PackedByteArray()

static func load_config() -> Dictionary:
	var d = Content.read_json(CONFIG_PATH)
	return d if d is Dictionary else {"enabled": false, "manifest_url": ""}

## Reads every cached pack that still matches its recorded hash. Skips corrupt files.
static func read_cached_packs(dir: String = CACHE_DIR) -> Array:
	var out: Array = []
	var index = Content.read_json(dir + "/index.json") if FileAccess.file_exists(dir + "/index.json") else null
	if not (index is Dictionary):
		return out
	for e in index.get("packs", []):
		var path: String = "%s/%s" % [dir, e.get("file", "")]
		if not FileAccess.file_exists(path):
			continue
		var bytes := FileAccess.get_file_as_bytes(path)
		var r := ContentPack.parse_verified(bytes, str(e.get("sha256", "")))
		if r.errors.is_empty():
			out.append(r.pack)
	return out

static func write_cache_entry(entry: Dictionary, bytes: PackedByteArray, dir: String = CACHE_DIR) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var file := "%s-%d.json" % [entry.id, int(entry.version)]
	var f := FileAccess.open("%s/%s" % [dir, file], FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer(bytes)
	f.close()
	var index: Dictionary = {"packs": []}
	if FileAccess.file_exists(dir + "/index.json"):
		var cur = Content.read_json(dir + "/index.json")
		if cur is Dictionary:
			index = cur
	var kept: Array = []
	for e in index.packs:
		if e.get("id", "") != entry.id:
			kept.append(e)
	kept.append({"id": entry.id, "version": int(entry.version), "file": file, "sha256": entry.sha256})
	index.packs = kept
	var fi := FileAccess.open(dir + "/index.json", FileAccess.WRITE)
	if fi != null:
		fi.store_string(JSON.stringify(index))
		fi.close()

## Picks the manifest entries that are new or newer than the cache and fit this app build.
static func plan_downloads(manifest: Dictionary, cached_index: Dictionary, app_content_level: int) -> Array:
	var have := {}
	for e in cached_index.get("packs", []):
		have[e.id] = int(e.version)
	var out: Array = []
	if int(manifest.get("format", 0)) != ContentPack.FORMAT:
		return out
	for e in manifest.get("packs", []):
		if not (e is Dictionary) or not e.has("id") or not e.has("url") or not e.has("sha256"):
			continue
		if int(e.get("min_app", 1)) > app_content_level:
			continue
		if int(e.get("version", 0)) > int(have.get(e.id, 0)):
			out.append(e)
	return out

func check_for_updates() -> void:
	config = load_config()
	if OS.is_debug_build() and OS.get_environment("OTA_TEST_MANIFEST") != "":   # dev-only hook for the end-to-end test, never in release builds
		config["enabled"] = true
		config["manifest_url"] = OS.get_environment("OTA_TEST_MANIFEST")
	if not config.get("enabled", false) or str(config.get("manifest_url", "")) == "":
		last_status = "disabled"
		checked.emit(0)
		return
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	_http.max_redirects = 3
	add_child(_http)
	_http.request_completed.connect(_on_manifest)
	last_status = "checking"
	if _http.request(str(config.manifest_url)) != OK:
		last_status = "offline"
		checked.emit(0)

func _on_manifest(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_http.request_completed.disconnect(_on_manifest)
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.size() > MAX_MANIFEST_BYTES:
		last_status = "no manifest"
		checked.emit(0)
		return
	if not FileAccess.file_exists(PUBLIC_KEY_PATH):
		last_status = "no public key"
		checked.emit(0)
		return
	_manifest_bytes = body
	# the manifest must be signed: fetch manifest.json.sig next and check it before trusting anything in it
	_http.request_completed.connect(_on_signature)
	if _http.request(str(config.manifest_url) + ".sig") != OK:
		_http.request_completed.disconnect(_on_signature)
		last_status = "unsigned"
		checked.emit(0)

func _on_signature(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_http.request_completed.disconnect(_on_signature)
	var pem := FileAccess.get_file_as_string(PUBLIC_KEY_PATH)
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.size() > 4096 \
			or not ContentPack.verify_signature(_manifest_bytes, body.get_string_from_utf8(), pem):
		last_status = "bad signature"
		checked.emit(0)
		return
	var manifest = JSON.parse_string(_manifest_bytes.get_string_from_utf8())
	if not (manifest is Dictionary):
		last_status = "bad manifest"
		checked.emit(0)
		return
	var idx = Content.read_json(CACHE_DIR + "/index.json") if FileAccess.file_exists(CACHE_DIR + "/index.json") else {}
	_queue = plan_downloads(manifest, idx if idx is Dictionary else {}, int(config.get("app_content_level", 1)))
	_queue = _queue.filter(func(e): return ContentPack.url_allowed(str(e.url), str(config.manifest_url)))
	if _queue.size() > MAX_PACKS_PER_MANIFEST:
		_queue = _queue.slice(0, MAX_PACKS_PER_MANIFEST)
	_http.request_completed.connect(_on_pack)
	_next()

func _next() -> void:
	if _queue.is_empty():
		last_status = "up to date" if _downloaded == 0 else "%d new pack(s), applied next launch" % _downloaded
		checked.emit(_downloaded)
		return
	var e: Dictionary = _queue[0]
	var url: String = str(e.url)
	if not url.begins_with("http"):
		url = str(config.manifest_url).get_base_dir() + "/" + url
	if _http.request(url) != OK:
		_queue.clear()
		_next()

func _on_pack(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	var e: Dictionary = _queue.pop_front()
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var r := ContentPack.parse_verified(body, str(e.sha256))
		if r.errors.is_empty():
			# validate against built-ins plus already cached packs before keeping it
			var packs := read_cached_packs()
			packs = packs.filter(func(p): return p.get("id", "") != e.id)
			packs.append(r.pack)
			var built := ContentPack.build_content(packs)
			if built.rejected.is_empty():
				write_cache_entry(e, body)
				_downloaded += 1
	_next()
