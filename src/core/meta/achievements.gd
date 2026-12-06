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

func from_dict(d: Dictionary) -> void:
	counters = {}
	for k in d.get("counters", {}):
		counters[str(k)] = int(d.counters[k])
	sets = {}
	for k in d.get("sets", {}):
		sets[str(k)] = {}
		for v in d.sets[k]:
			sets[str(k)][str(v)] = true
	unlocked = {}
	for k in d.get("unlocked", {}):
		unlocked[str(k)] = int(d.unlocked[k])
	dirty = false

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
