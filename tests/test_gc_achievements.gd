extends RefCounted
## Achievement definitions: shape, ids, i18n, and reachability from the shipped content.
## Spec: docs/game-center-notifications-plan.md §4 (the list, the schema, and §4.3 reachability).
##
## The point of this suite is the class of mistake the plan calls out: an achievement that can
## never be earned because its target is above what the content actually hands out (only 10 of 18
## decorations and 7 of 8 keepsakes are obtainable today). Every target is checked against a maximum
## computed from data/projects.json, data/levels/*.json, data/story.json and data/pages.json, never
## against a number copied from the plan.
var t
const U := preload("res://tests/gc_util.gd")

func run() -> void:
	print("SUITE test_gc_achievements")
	var c := Content.new()
	c.load_all()
	var en = Content.read_json("res://data/i18n/en.json")
	var ar = Content.read_json("res://data/i18n/ar.json")
	if typeof(en) != TYPE_DICTIONARY or typeof(ar) != TYPE_DICTIONARY:
		t.check(false, "i18n tables load")
		return

	var raw = Content.read_json("res://data/achievements.json")
	if typeof(raw) != TYPE_DICTIONARY:
		t.check(false, "data/achievements.json exists and is a JSON object (plan §4.1)")
		return
	var list: Array = raw.get("achievements", [])
	if list.is_empty():
		for k in raw:
			if raw[k] is Array:
				list = raw[k]
				break
	t.check(list.size() == 30, "30 achievement definitions (plan §4.4): found %d" % list.size())
	if list.is_empty():
		return

	# ---------- what the shipped content can actually hand out (plan §4.3) ----------
	# Every reward table counts: projects, story visitors AND the garden/market job levels.
	# (The plan counted projects and visitors only and concluded 10 of 18 decorations and 7 of 8
	# keepsakes; the job rewards carry the rest, so all of them are reachable.)
	var src := _sources(c)
	var decos: Dictionary = src.decoration.ids
	var keeps: Dictionary = src.keepsake.ids
	var outfits: Dictionary = src.outfit.ids
	print("  reachable decorations %d/%d (projects %d, visitors %d, jobs %d)" % [decos.size(), c.decorations.size(), src.decoration.project, src.decoration.visitor, src.decoration.job])
	print("  reachable keepsakes   %d/%d (projects %d, visitors %d, jobs %d)" % [keeps.size(), c.keepsakes.size(), src.keepsake.project, src.keepsake.visitor, src.keepsake.job])
	print("  reachable outfits     %d/%d" % [outfits.size(), c.outfits.size()])
	t.check(decos.size() == c.decorations.size(), "every defined decoration is obtainable from a reward table: %d of %d" % [decos.size(), c.decorations.size()])
	t.check(keeps.size() == c.keepsakes.size(), "every defined keepsake is obtainable from a reward table: %d of %d" % [keeps.size(), c.keepsakes.size()])
	t.check(outfits.size() == c.outfits.size(), "every defined outfit is obtainable: %d of %d" % [outfits.size(), c.outfits.size()])

	var fam := {
		"puzzle_completed": {"max": 100000, "what": "a finished puzzle"},
		"commission_completed": {"max": c.projects.size(), "what": "the %d projects" % c.projects.size()},
		"place_visited": {"max": c.pages.size(), "what": "the %d places" % c.pages.size()},
		"letter_read": {"max": c.letters.size(), "what": "the %d letters" % c.letters.size()},
		"visitor_helped": {"max": c.visitors.size(), "what": "the %d visitors" % c.visitors.size()},
		"resident_talked": {"max": c.residents.size(), "what": "the %d residents" % c.residents.size()},
		"merge": {"max": 100000, "what": "merges"},
		"named": {"max": c.residents.size() + 1, "what": "the garden name plus %d resident names" % c.residents.size()},
		"deco_placed": {"max": decos.size(), "what": "the %d obtainable decorations" % decos.size()},
	}
	var known_events := _known_events()

	var ids := {}
	var gc_ids := {}
	var used_events := {}
	for d in list:
		if typeof(d) != TYPE_DICTIONARY:
			t.check(false, "achievement entry is an object: %s" % str(d))
			continue
		var aid := str(d.get("id", ""))
		if aid == "":
			t.check(false, "achievement entry has an id: %s" % str(d))
			continue
		t.check(not ids.has(aid), "achievement id is unique: " + aid)
		ids[aid] = true
		for f in ["event", "count", "name_key", "desc_key"]:
			t.check(d.has(f), "achievement %s declares '%s' (plan §4.1 schema)" % [aid, f])

		# --- the trigger signal exists in the code, not only in the data file ---
		var ev := str(d.get("event", ""))
		if ev != "":
			used_events[ev] = true
			t.check(fam.has(ev), "achievement %s uses a known event '%s' (plan §4.4 signal column)" % [aid, ev])
			if not known_events.is_empty():
				t.check(known_events.has(ev), "achievement %s event '%s' is in the code's known-events list" % [aid, ev])

		# --- match ids exist in content ---
		var mt: Variant = d.get("match", {})
		if typeof(mt) == TYPE_DICTIONARY:
			for k in mt:
				_check_match(aid, str(k), mt[k], c)
		elif typeof(mt) == TYPE_STRING and str(mt) != "":
			t.check(false, "achievement %s has a bare string match '%s'; the audit cannot resolve it (expected an object of content ids)" % [aid, str(mt)])

		# --- target is reachable ---
		var target := int(d.get("count", 1))
		t.check(target >= 1, "achievement %s has a positive count: %d" % [aid, target])
		var bound := _bound_for(ev, d, fam, decos, keeps, outfits, c)
		if bound.has("max"):
			t.check(target <= int(bound.max),
				"achievement %s target %d is reachable: max is %d (%s)" % [aid, target, int(bound.max), str(bound.what)])
			# an achievement that promises everything must actually be everything
			var wording := (str(en.get(str(d.get("name_key", "")), "")) + " " + str(en.get(str(d.get("desc_key", "")), ""))).to_lower()
			var says_all := wording.contains("every") or wording.contains("whole") or wording.contains(" all ") or wording.begins_with("all ")
			if says_all and int(bound.max) < 1000:
				t.check(target == int(bound.max),
					"achievement %s promises everything in its own text, so its target must equal what is reachable: target %d, reachable %d (%s)" % [aid, target, int(bound.max), str(bound.what)])

		# --- i18n ---
		var nk := str(d.get("name_key", ""))
		var dk := str(d.get("desc_key", ""))
		if nk != "":
			t.check(en.has(nk), "achievement %s name key in en: %s" % [aid, nk])
			t.check(ar.has(nk), "achievement %s name key in ar: %s" % [aid, nk])
			if en.has(nk) and ar.has(nk):
				t.check(str(ar[nk]) != str(en[nk]), "achievement %s name is translated, not copied: %s" % [aid, nk])
		if dk != "":
			t.check(en.has(dk), "achievement %s desc key in en: %s" % [aid, dk])
			t.check(ar.has(dk), "achievement %s desc key in ar: %s" % [aid, dk])
			if en.has(dk) and ar.has(dk):
				t.check(str(ar[dk]) != str(en[dk]), "achievement %s desc is translated, not copied: %s" % [aid, dk])

		# --- Game Center id: permanent once created in App Store Connect (plan §3.3) ---
		var gc := str(d.get("gc_id", ""))
		if gc != "":
			t.check(gc == "com.littleline.game.ach_" + aid, "achievement %s gc_id follows com.littleline.game.ach_<id>: %s" % [aid, gc])
			t.check(not gc_ids.has(gc), "achievement gc_id is unique: " + gc)
			gc_ids[gc] = true
		else:
			t.check(false, "achievement %s has a gc_id (plan §3.3: permanent App Store Connect id)" % aid)

	# --- every event the data uses is emitted somewhere in the game code ---
	var code := U.source_text("res://src")
	for ev in used_events:
		var emitted := code.contains("meta_event(\"%s\"" % ev) or code.contains("track(\"%s\"" % ev) or code.contains("observe(\"%s\"" % ev)
		t.check(emitted, "event '%s' is emitted by the game code (Game.meta_event or track)" % ev)

	# --- Content loads and validates the file (plan §4.1) ---
	var loaded = c.get("achievements")
	t.check(typeof(loaded) == TYPE_DICTIONARY and loaded.size() == 30,
		"Content loads data/achievements.json (plan §4.1): got %s" % str(loaded if typeof(loaded) != TYPE_DICTIONARY else loaded.size()))

	_audit_core(list, c)

## Every reachable decoration / keepsake / outfit, with where it comes from.
func _sources(c: Content) -> Dictionary:
	var out := {}
	for kind in ["decoration", "keepsake", "outfit"]:
		out[kind] = {"ids": {}, "project": 0, "visitor": 0, "job": 0}
	for pid in c.projects:
		_collect(c.projects[pid].get("rewards", []), out, "project")
	for jid in c.jobs:
		_collect(c.jobs[jid].get("rewards", []), out, "job")
	for vid in c.visitors:
		_collect(c.visitors[vid].get("rewards", []), out, "visitor")
	return out

func _collect(rewards: Array, out: Dictionary, source: String) -> void:
	for rw in rewards:
		if typeof(rw) != TYPE_DICTIONARY:
			continue
		var kind := str(rw.get("type", ""))
		if not out.has(kind):
			continue
		var id := str(rw.get("id", ""))
		if not out[kind].ids.has(id):
			out[kind].ids[id] = true
			out[kind][source] = int(out[kind][source]) + 1

## Tightest maximum the achievement has to respect: its event family, narrowed when the definition
## itself is about keepsakes, decorations, outfits or a single chain.
func _bound_for(ev: String, d: Dictionary, fam: Dictionary, decos: Dictionary, keeps: Dictionary, outfits: Dictionary, c: Content) -> Dictionary:
	var out := {}
	if fam.has(ev):
		out = {"max": int(fam[ev].max), "what": str(fam[ev].what)}
	# a per-place achievement is bounded by that place's projects, not by all 15
	var mt: Variant = d.get("match", {})
	if typeof(mt) == TYPE_DICTIONARY and mt.has("page") and ev == "commission_completed":
		var pg := str(mt.page)
		if c.pages.has(pg):
			out = {"max": c.pages[pg].get("projects", []).size(), "what": "the %d projects in %s" % [c.pages[pg].get("projects", []).size(), pg]}
	var blob := JSON.stringify(d).to_lower()
	if blob.contains("keepsake") and keeps.size() < int(out.get("max", 100000)):
		out = {"max": keeps.size(), "what": "%d obtainable keepsakes" % keeps.size()}
	if blob.contains("decoration") or blob.contains("deco_"):
		if decos.size() < int(out.get("max", 100000)):
			out = {"max": decos.size(), "what": "%d obtainable decorations" % decos.size()}
	if blob.contains("outfit") and outfits.size() < int(out.get("max", 100000)):
		out = {"max": outfits.size(), "what": "%d obtainable outfits" % outfits.size()}
	return out

func _check_match(aid: String, key: String, value, c: Content) -> void:
	var pool := {}
	match key:
		"project", "project_id", "projects":
			pool = c.projects
		"page", "page_id", "place", "places":
			pool = c.pages
		"resident", "resident_id", "residents":
			pool = c.residents
		"visitor", "visitor_id", "visitors":
			pool = c.visitors
		"item", "item_id":
			pool = c.items
		"chain", "chain_id", "chains":
			pool = c.chains
		"job_type", "type", "puzzle_type":
			for ty in PuzzleDealer.TYPES:
				pool[str(ty.id)] = true
		"keepsake", "keepsakes":
			pool = c.keepsakes
		"decoration", "decorations", "deco":
			pool = c.decorations
		"outfit", "outfits":
			pool = c.outfits
		"letter", "letters":
			for lt in c.letters:
				pool[str(lt.id)] = true
		"generated", "first_time", "new_stamps", "stats", "night", "kind", "distinct", "tier", "top", "clean", "run":
			return   # a condition, not a content id
		_:
			t.check(false, "achievement %s match key '%s' is one the audit knows how to resolve" % [aid, key])
			return
	var vals: Array = value if value is Array else [value]
	for v in vals:
		if typeof(v) != TYPE_STRING:
			continue   # numbers are counts, booleans are flags
		t.check(pool.has(v), "achievement %s match %s refers to an existing id: %s" % [aid, key, v])

## The code's own list of events it can emit, if it keeps one (plan §4.3).
func _known_events() -> Dictionary:
	var out := {}
	var s := U.script_at(U.find_file(["res://src/core/meta/achievements.gd"], ["counters", "unlocked"]))
	if s == null:
		return out
	for k in U.constants(s):
		var v = U.constants(s)[k]
		if v is Array and str(k).to_lower().contains("event"):
			for e in v:
				out[str(e)] = true
	return out

## Counters increment, unlock fires exactly once, and the state survives a save round trip.
func _audit_core(list: Array, c: Content) -> void:
	var s := U.script_at(U.find_file(["res://src/core/meta/achievements.gd"], ["counters", "unlocked"]))
	if s == null:
		t.check(false, "src/core/meta/achievements.gd exists and compiles headless (plan §4.1)")
		return
	var o = U.make(s)
	if o == null:
		t.check(false, "Achievements can be instantiated without the scene tree (plan §4.1: pure rules)")
		return
	_init_with(o, c)
	if not o.has_method("observe"):
		t.check(false, "Achievements has observe(event, props) -> Array (plan §4.1); methods: %s" % str(U.method_names(s)))
		return

	# a single-shot achievement unlocks once
	var once := _first_with(list, 1)
	if not once.is_empty():
		var props: Dictionary = once.get("match", {}) if typeof(once.get("match", {})) == TYPE_DICTIONARY else {}
		var got1 = o.call("observe", str(once.event), props)
		t.check(got1 is Array and got1.has(str(once.id)), "observe() unlocks %s on its first event" % str(once.id))
		var got2 = o.call("observe", str(once.event), props)
		t.check(got2 is Array and got2.is_empty(), "observe() does not unlock %s twice" % str(once.id))

	# a counted achievement waits for its count
	var multi := _first_with(list, -1)
	if not multi.is_empty():
		var want := int(multi.count)
		var mprops: Dictionary = multi.get("match", {}) if typeof(multi.get("match", {})) == TYPE_DICTIONARY else {}
		var unlocked_at := -1
		for i in want + 2:
			var got = o.call("observe", str(multi.event), mprops)
			if got is Array and got.has(str(multi.id)) and unlocked_at < 0:
				unlocked_at = i + 1
		t.check(unlocked_at == want, "counted achievement %s unlocks on event %d (count %d), not before" % [str(multi.id), want, want])

	# save round trip
	if o.has_method("to_dict") and o.has_method("from_dict"):
		var d = o.call("to_dict")
		t.check(typeof(d) == TYPE_DICTIONARY, "Achievements.to_dict() returns a dictionary")
		var o2 = U.make(s)
		if o2 != null:
			_init_with(o2, c)
			o2.call("from_dict", d)
			var d2 = o2.call("to_dict")
			t.check(JSON.stringify(d) == JSON.stringify(d2), "achievement state survives to_dict/from_dict")
	else:
		t.check(false, "Achievements has to_dict/from_dict (plan §4.1)")

func _init_with(o, c: Content) -> void:
	for n in ["setup", "init", "configure", "load_defs", "bind"]:
		if o.has_method(n):
			var s: GDScript = o.get_script()
			if U.arity(s, n) == 1:
				o.call(n, c)
				return

func _first_with(list: Array, count: int) -> Dictionary:
	for d in list:
		if typeof(d) != TYPE_DICTIONARY:
			continue
		var n := int(d.get("count", 1))
		if count == 1 and n == 1:
			return d
		if count == -1 and n >= 3:
			return d
	return {}
