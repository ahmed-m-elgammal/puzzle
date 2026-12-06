class_name Achievements
extends RefCounted
## Pure achievement rules. No scene tree, no platform, no store: this is the source of truth.
## Definitions come from data/achievements.json; the game calls observe(event, props) and this class
## decides what unlocks. Game Center (if the player turns it on) is a mirror of these unlocks, never a dependency.

## Every event name the game emits. A definition may only listen to these (checked by the reachability test).
const EVENTS := ["puzzle_completed", "commission_completed", "visitor_helped", "rewards_granted", "place_visited",
	"letter_read", "resident_talked", "merge", "deco_placed", "named"]

## The props each event carries. A definition may only match on these (checked by the reachability test).
const EVENT_PROPS := {
	"puzzle_completed": ["level_id", "kind", "type", "first_time", "generated", "stamps", "new_stamps", "moves", "clean",
		"keepsakes", "decorations", "outfits"],
	"commission_completed": ["project", "page", "completed", "page_complete", "keepsakes", "decorations", "outfits"],
	"visitor_helped": ["visitor", "keepsakes", "decorations", "outfits"],
	"rewards_granted": ["keepsakes", "decorations", "outfits"],
	"place_visited": ["place", "night"],
	"letter_read": ["letter", "read"],
	"resident_talked": ["resident"],
	"merge": ["item", "new_discovery", "top", "chains_top"],
	"deco_placed": ["placed", "owned"],
	"named": ["kind"],
}

var defs: Array = []                 # definitions, in data order
var by_id: Dictionary = {}           # id -> def
var counters: Dictionary = {}        # id -> int (events seen)
var sets: Dictionary = {}            # id -> {value: true} (distinct values seen)
var unlocked: Dictionary = {}        # id -> unix time
var dirty := false                   # true when counters/sets/unlocked changed since the last save

func setup(list: Array) -> Achievements:
	defs = list
	by_id = {}
	for d in defs:
		by_id[str(d.get("id", ""))] = d
	return self

func target(id: String) -> int:
	return int(by_id.get(id, {}).get("count", 1))

## 0..target for the Collection list and for tests.
func progress(id: String) -> int:
	if not by_id.has(id):
		return 0
	var d: Dictionary = by_id[id]
	if d.has("distinct"):
		return sets.get(id, {}).size()
	if d.has("count"):
		return int(counters.get(id, 0))
	return 1 if unlocked.has(id) else 0

func is_unlocked(id: String) -> bool:
	return unlocked.has(id)

func unlocked_count() -> int:
	return unlocked.size()

func total() -> int:
	return defs.size()

## Feeds one event to every definition. Returns the ids that unlocked on this call (usually none).
func observe(event: String, props: Dictionary = {}) -> Array:
	var fresh := []
	for d in defs:
		var id := str(d.get("id", ""))
		if id == "" or unlocked.has(id):
			continue
		if not _listens(d, event):
			continue
		if not _passes(d, props):
			continue
		var reached := true
		if d.has("distinct"):
			var key := str(props.get(str(d.distinct), ""))
			if key == "":
				continue
			if not sets.has(id):
				sets[id] = {}
			if sets[id].has(key):
				continue
			sets[id][key] = true
			dirty = true
			reached = progress(id) >= target(id)
		elif d.has("count"):
			counters[id] = int(counters.get(id, 0)) + 1
			dirty = true
			reached = progress(id) >= target(id)
		if reached:
			unlocked[id] = int(Time.get_unix_time_from_system())
			dirty = true
			fresh.append(id)
	return fresh

static func _listens(d: Dictionary, event: String) -> bool:
	var e = d.get("event", "")
	if e is Array:
		return (e as Array).has(event)
	return str(e) == event

static func _passes(d: Dictionary, props: Dictionary) -> bool:
	for k in d.get("when", {}):
		if not props.has(k):
			return false
		if not _same(props[k], d.when[k]):
			return false
	for k in d.get("at_least", {}):
		if not props.has(k):
			return false
		if float(props[k]) < float(d.at_least[k]):
			return false
	return true

static func _same(a: Variant, b: Variant) -> bool:
	if a is bool or b is bool:
		return _truthy(a) == _truthy(b)
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	return str(a) == str(b)

static func _truthy(v: Variant) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return float(v) != 0.0
	return str(v).to_lower() in ["true", "1", "yes"]

func to_dict() -> Dictionary:
	var s := {}
	for k in sets:
		s[k] = (sets[k] as Dictionary).keys()
	return {"counters": counters.duplicate(), "sets": s, "unlocked": unlocked.duplicate()}

## Reads the state back from a save. A save is not trusted to be well formed: each section is type-checked and
## whatever is valid is kept, so one bad value cannot wipe the list and be written back as empty on the next save.
func from_dict(d: Dictionary) -> void:
	counters = {}
	sets = {}
	unlocked = {}
	var c = d.get("counters", {})
	if c is Dictionary:
		for k in c:
			if _is_num(c[k]):
				counters[str(k)] = int(c[k])
	var st = d.get("sets", {})
	if st is Dictionary:
		for k in st:
			var vals = st[k]
			if not (vals is Array):
				continue
			var keep := {}
			for v in vals:
				keep[str(v)] = true
			sets[str(k)] = keep
	var u = d.get("unlocked", {})
	if u is Dictionary:
		for k in u:
			if _is_num(u[k]):
				unlocked[str(k)] = int(u[k])
	dirty = false

static func _is_num(v: Variant) -> bool:
	if v is int or v is float:
		return true
	return v is String and str(v).is_valid_int()

## The puzzle "type" vocabulary that all_types counts. A hand-made sort and a generated endless run are both "sort";
## a job keeps its own type. The live path and the save backfill both go through this, so they cannot count different
## sets: without it an endless run reported the generator's own type (basic_sort, stack_sort) and pushed the
## vocabulary past the target of 16, unlocking the achievement before the player had played sixteen real kinds.
static func type_for(kind: String, level: Dictionary) -> String:
	if kind.ends_with("sort"):
		return "sort"
	return str(level.get("type", ""))

## Unlocks the save has already earned. The live path only ever sees events, so progress that happened before an
## achievement existed (an upgrade from a build without them, or a store-less build catching up) would otherwise
## never unlock: those events cannot happen again. Pure: it reads the facts below, touches nothing but this object,
## and returns the ids it unlocked. Missing facts mean "not known", and a definition whose facts are missing is left
## alone rather than guessed at.
##
## props (all optional): puzzles, types, generated, clean, stamps3, merges, chains_top, completed, pages_complete,
## letters, visitors, residents, keepsakes, decorations, outfits, placed, places, night, named.
func reconcile(props: Dictionary) -> Array:
	var fresh := []
	for d in defs:
		var id := str(d.get("id", ""))
		if id == "" or unlocked.has(id):
			continue
		var r := _from_save(d, props)
		if r.is_empty():
			continue
		# Record what the save proves either way, so the Collection list shows real progress and not a zero.
		if r.has("set"):
			if not sets.has(id):
				sets[id] = {}
			for v in r.set:
				if not sets[id].has(str(v)):
					sets[id][str(v)] = true
					dirty = true
		elif d.has("count"):
			var have := int(r.get("have", 0))
			if have > int(counters.get(id, 0)):
				counters[id] = have
				dirty = true
		if int(r.get("have", 0)) >= int(r.get("need", 1)):
			unlocked[id] = int(Time.get_unix_time_from_system())
			dirty = true
			fresh.append(id)
	return fresh

## What a save proves for one definition: {have, need, set}. Empty when the facts do not cover it.
## `need` is the threshold that definition actually asks for, which is its at_least value when it has one and its
## count otherwise: an achievement that watches "at least 15 projects" must not unlock on the second.
static func _from_save(d: Dictionary, p: Dictionary) -> Dictionary:
	var ev := ""
	var e = d.get("event", "")
	if e is Array:
		if (e as Array).size() != 1:
			return {}
		ev = str((e as Array)[0])
	else:
		ev = str(e)
	var when: Dictionary = d.get("when", {})
	match ev:
		"puzzle_completed":
			if when.has("new_stamps"):
				# From a save this is the best stamps recorded on a sort level, so it can be a cumulative read of the
				# save rather than proof of one run. The live path still requires the three in the same completion.
				return {"have": 1 if bool(p.get("stamps3", false)) else 0, "need": 1} if p.has("stamps3") else {}
			if when.has("clean"):
				return {"have": int(p.clean), "need": _need(d)} if p.has("clean") else {}
			if when.has("generated") or when.has("kind"):
				return {"have": int(p.generated), "need": _need(d)} if p.has("generated") else {}
			if d.has("distinct") and str(d.distinct) == "type":
				return {"have": (p.types as Array).size(), "need": _need(d), "set": p.types} if p.has("types") else {}
			return {"have": int(p.puzzles), "need": _need(d)} if p.has("puzzles") else {}
		"commission_completed":
			if when.has("page"):
				return {"have": 1 if (p.pages_complete as Array).has(str(when.page)) else 0, "need": 1} if p.has("pages_complete") else {}
			return {"have": int(p.completed), "need": _need(d, "completed")} if p.has("completed") else {}
		"letter_read":
			return {"have": int(p.letters), "need": _need(d)} if p.has("letters") else {}
		"visitor_helped":
			return {"have": (p.visitors as Array).size(), "need": _need(d), "set": p.visitors} if p.has("visitors") else {}
		"resident_talked":
			return {"have": (p.residents as Array).size(), "need": _need(d), "set": p.residents} if p.has("residents") else {}
		"merge":
			if when.has("top"):
				return {"have": 1 if int(p.get("chains_top", 0)) >= 1 else 0, "need": 1} if p.has("chains_top") else {}
			if (d.get("at_least", {}) as Dictionary).has("chains_top"):
				return {"have": int(p.chains_top), "need": _need(d, "chains_top")} if p.has("chains_top") else {}
			return {"have": int(p.merges), "need": _need(d)} if p.has("merges") else {}
		"rewards_granted":
			# Every definition here watches one at_least key (keepsakes, decorations or outfits).
			for k in d.get("at_least", {}):
				return {"have": int(p[k]), "need": _need(d, str(k))} if p.has(k) else {}
			return {}
		"deco_placed":
			return {"have": int(p.placed), "need": _need(d, "placed")} if p.has("placed") else {}
		"named":
			return {"have": 1 if (p.named as Array).has(str(when.get("kind", ""))) else 0, "need": 1} if p.has("named") else {}
		"place_visited":
			if when.has("night"):
				return {"have": 1 if bool(p.night) else 0, "need": 1} if p.has("night") else {}
			return {"have": 1 if (p.places as Array).has(str(when.get("place", ""))) else 0, "need": 1} if p.has("places") else {}
	return {}

## The threshold a definition asks for, from the fact it measures: its at_least value, else its count.
static func _need(d: Dictionary, key: String = "") -> int:
	var least: Dictionary = d.get("at_least", {})
	if key == "":
		for k in least:
			return int(least[k])
	elif least.has(key):
		return int(least[key])
	return int(d.get("count", 1))

## Static audit of a definition list: bad events, unknown props, duplicate ids, missing keys, bad gc ids.
## Content.validate() runs it at load, and tests/test_achievements.gd runs it against the real data.
static func validate_defs(list: Array) -> Array:
	var errs := []
	var ids := {}
	var gc := {}
	for d in list:
		if not (d is Dictionary):
			errs.append("achievement entry is not an object")
			continue
		var id := str(d.get("id", ""))
		if id == "":
			errs.append("achievement without an id")
			continue
		if ids.has(id):
			errs.append("duplicate achievement %s" % id)
		ids[id] = true
		var events := []
		var e = d.get("event", "")
		if e is Array:
			events = e
		else:
			events = [str(e)]
		if events.is_empty():
			errs.append("achievement %s has no event" % id)
		var known := {}
		for ev in events:
			if not EVENTS.has(str(ev)):
				errs.append("achievement %s listens to unknown event %s" % [id, str(ev)])
			for p in EVENT_PROPS.get(str(ev), []):
				known[p] = true
		for k in d.get("when", {}):
			if not known.has(k):
				errs.append("achievement %s matches prop %s that its events never carry" % [id, k])
		for k in d.get("at_least", {}):
			if not known.has(k):
				errs.append("achievement %s needs prop %s that its events never carry" % [id, k])
			elif not (d.at_least[k] is int or d.at_least[k] is float):
				errs.append("achievement %s has a non-numeric target for %s" % [id, k])
		if d.has("distinct") and not known.has(str(d.distinct)):
			errs.append("achievement %s counts distinct %s that its events never carry" % [id, str(d.distinct)])
		if d.has("count") and int(d.count) < 1:
			errs.append("achievement %s has a target below 1" % id)
		if str(d.get("name_key", "")) == "" or str(d.get("desc_key", "")) == "":
			errs.append("achievement %s is missing name_key or desc_key" % id)
		var g := str(d.get("gc_id", ""))
		if g == "":
			errs.append("achievement %s has no Game Center id" % id)
		elif not g.begins_with("com.littleline.game.ach_"):
			errs.append("achievement %s has a Game Center id outside the com.littleline.game.ach_ prefix" % id)
		if gc.has(g):
			errs.append("duplicate Game Center id %s" % g)
		gc[g] = true
	return errs
