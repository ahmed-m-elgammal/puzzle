extends RefCounted
## Shared lookups for the Game Center / notifications suites. Not a suite itself.
##
## Everything here resolves at runtime on purpose: these suites must LOAD on a tree where the
## feature does not exist yet, so a missing file or method becomes a test failure with a message
## instead of a parse error that silently stops the whole runner.

## First existing path wins; otherwise scan res://src for a .gd containing every needle.
static func find_file(paths: Array, needles: Array = [], root: String = "res://src") -> String:
	for p in paths:
		if ResourceLoader.exists(p):
			return p
	if needles.is_empty():
		return ""
	var hits: Array = []
	_walk(root, hits, needles)
	return "" if hits.is_empty() else hits[0]

static func find_files(paths: Array, needles: Array = [], root: String = "res://src") -> Array:
	var out: Array = []
	for p in paths:
		if ResourceLoader.exists(p) and not out.has(p):
			out.append(p)
	if not needles.is_empty():
		var hits: Array = []
		_walk(root, hits, needles)
		for h in hits:
			if not out.has(h):
				out.append(h)
	return out

static func _walk(dir: String, out: Array, needles: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gd"):
			continue
		var txt := FileAccess.get_file_as_string(dir + "/" + f)
		var all := true
		for n in needles:
			if not txt.contains(n):
				all = false
				break
		if all:
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_walk(dir + "/" + d, out, needles)

static func script_at(path: String) -> GDScript:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as GDScript

## Instance of a script, or null when it cannot be compiled or instantiated.
static func make(s: GDScript):
	if s == null:
		return null
	if not s.can_instantiate():
		return null
	return s.new()

## Declared methods of the script (static ones included), as [{name, args:Array}].
static func methods(s: GDScript) -> Array:
	var out: Array = []
	if s == null:
		return out
	for m in s.get_script_method_list():
		out.append({"name": m.name, "args": m.args.size()})
	return out

static func arity(s: GDScript, name: String) -> int:
	for m in methods(s):
		if m.name == name:
			return int(m.args)
	return -1

static func method_names(s: GDScript) -> Array:
	var out: Array = []
	for m in methods(s):
		out.append(m.name)
	return out

## First name in `names` the script declares, or "".
static func pick_method(s: GDScript, names: Array, want_arity: int = -1) -> String:
	for n in names:
		var a := arity(s, n)
		if a >= 0 and (want_arity < 0 or a == want_arity):
			return n
	return ""

## Script constants (CONST_NAME -> value), for a known-events list if the code keeps one.
static func constants(s: GDScript) -> Dictionary:
	if s == null:
		return {}
	return s.get_script_constant_map()

## Text of every .gd under a directory, concatenated (used for "is this signal emitted anywhere" checks).
static func source_text(dir: String = "res://src") -> String:
	var acc: Array = [""]
	_collect_text(dir, acc)
	return str(acc[0])

static func _collect_text(dir: String, acc: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			acc[0] += FileAccess.get_file_as_string(dir + "/" + f) + "\n"
	for d in DirAccess.get_directories_at(dir):
		_collect_text(dir + "/" + d, acc)

## {placeholders} used by a string.
static func placeholders(s: String) -> Array:
	var out: Array = []
	var re := RegEx.new()
	re.compile("\\{([a-z_]+)\\}")
	for m in re.search_all(s):
		var k := m.get_string(1)
		if not out.has(k):
			out.append(k)
	return out

static func has_arabic(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 0x0600 and c <= 0x06FF:
			return true
	return false

## Emoji / pictograph codepoints. Arabic (0600-06FF) and the Arabic presentation forms are not emoji.
static func has_emoji(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 0x1F000 and c <= 0x1FAFF:
			return true
		if c >= 0x2600 and c <= 0x27BF:
			return true
		if c >= 0xFE0F and c <= 0xFE0F:
			return true
	return false

## "2026-12-06" -> unix time at 12:00 UTC that day, safe for any timezone within +/- 12 h.
static func day_ts(date: String) -> int:
	var parts := date.split("-")
	if parts.size() != 3:
		return 0
	return int(Time.get_unix_time_from_datetime_dict({"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2]), "hour": 12, "minute": 0, "second": 0}))

static func today_string() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(d.year), int(d.month), int(d.day)]

static func add_days(date: String, delta: int) -> String:
	var ts := day_ts(date) + delta * 86400
	var d := Time.get_datetime_dict_from_unix_time(ts)
	return "%04d-%02d-%02d" % [int(d.year), int(d.month), int(d.day)]

static func date_of(ts: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(ts)
	return "%04d-%02d-%02d" % [int(d.year), int(d.month), int(d.day)]

## Hour/minute of a unix timestamp in UTC and in the machine's local zone: the two frames an
## implementation may use when it turns a calendar time into a timestamp.
static func clock_of(ts: int) -> Dictionary:
	var u := Time.get_datetime_dict_from_unix_time(ts)
	var offset := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var l := Time.get_datetime_dict_from_unix_time(ts + offset)
	return {"utc_h": int(u.hour), "utc_m": int(u.minute), "local_h": int(l.hour), "local_m": int(l.minute)}

## A v2-shaped profile with everything the v3 migration has to carry, filled from real services.
static func build_v2_profile() -> Dictionary:
	var c := Content.new()
	c.load_all()
	var inv := Inventory.new()
	inv.add("seed_packet", 3)
	inv.add("twig_bundle", 2)
	inv.ink = 42
	inv.stickers = 7
	var mr := MergeRuntime.new().setup(c, inv)
	mr.board[0] = "twig_bundle"
	mr.discover("sprout_pot")
	var w := WorldState.new().setup(c)
	w.completed["garden_path_project"] = true
	w.completed["flower_bed_project"] = true
	w.letters_read["letter_01"] = true
	w.keepsakes["garden_keepsake"] = true
	w.owned_outfits["outfit_pip_raincoat"] = true
	w.set_garden_name("Mossy Hill")
	w.set_resident_name("pip", "Biscuit")
	w.visitors_done["juniper"] = true
	w.talk_count["pip"] = 4
	var deco_id: String = c.decorations.keys()[0]
	w.owned_decorations[deco_id] = true
	var slot: String = c.zones.values()[0].slots[0].id
	w.place_decoration(deco_id, slot)
	var prog := Progression.new().setup(c)
	prog.record("garden_001", 12, 3)
	prog.record("garden_002", 9, 2)
	return {
		"schema_version": 2,
		"settings": {"music": false, "sfx": true, "haptics": true, "reduced_motion": false, "music_vol": 0.5,
			"audio_v": 2, "sfx_vol": 0.9, "locale": "ar", "time_of_day": "dusk"},
		"tutorial": {"tut_welcome": true, "tut_merge": true},
		"inventory": inv.to_dict(),
		"merge": mr.to_dict(),
		"world": w.to_dict(),
		"progress": prog.to_dict(),
		"puzzle_in_progress": {"level_id": "garden_003", "snapshot": {"moves": 4}},
		"events": [{"event": "puzzle_completed", "props": {"level_id": "garden_001"}}],
	}

## Writes raw JSON to a path (SaveService.write would stamp the current version, so v2 fixtures must be raw).
static func write_raw(path: String, data) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()

static func remove_save(path: String) -> void:
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
