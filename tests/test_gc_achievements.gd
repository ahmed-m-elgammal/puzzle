extends RefCounted
## Achievement definitions: shape, ids, i18n, reachability from the shipped content, and the rules.
## Spec: docs/game-center-notifications-plan.md §4 (list, schema, §4.3 reachability).
##
## The point of the audit is the class of mistake the plan calls out: an achievement that can never be
## earned because its target is above what the content hands out, or one that unlocks early because its
## text promises "every" but its target is lower than what is reachable. Every number here is computed
## from data/projects.json, data/levels/*.json, data/story.json and data/pages.json.
##
## Definition shape the game uses: event (string or array), and one of
##   count: N          N matching events
##   distinct: prop    N distinct values of prop
##   at_least: {prop: N}   a state threshold carried by the event
##   when: {prop: value}   a condition; with page_complete it means that place's whole project list
var t
const U := preload("res://tests/gc_util.gd")
const INF := 100000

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
	t.check(list.size() == 30, "30 achievement definitions (plan §4.4): found %d" % list.size())
	if list.is_empty():
		return

	# ---------- what the shipped content can actually hand out (plan §4.3) ----------
	# Every reward table counts: projects, story visitors AND the garden/market job levels.
	var src := _sources(c)
	var decos: Dictionary = src.decoration.ids
	var keeps: Dictionary = src.keepsake.ids
	var outfits: Dictionary = src.outfit.ids
	print("  reachable decorations %d/%d (projects %d, visitors %d, jobs %d)" % [decos.size(), c.decorations.size(), src.decoration.project, src.decoration.visitor, src.decoration.job])
	print("  reachable keepsakes   %d/%d (projects %d, visitors %d, jobs %d)" % [keeps.size(), c.keepsakes.size(), src.keepsake.project, src.keepsake.visitor, src.keepsake.job])
	t.check(decos.size() == c.decorations.size(), "every defined decoration is obtainable from a reward table: %d of %d" % [decos.size(), c.decorations.size()])
	t.check(keeps.size() == c.keepsakes.size(), "every defined keepsake is obtainable from a reward table: %d of %d" % [keeps.size(), c.keepsakes.size()])
	t.check(outfits.size() == c.outfits.size(), "every defined outfit is obtainable: %d of %d" % [outfits.size(), c.outfits.size()])

	var fam := {
		"puzzle_completed": {"max": INF, "what": "finished puzzles"},
		"commission_completed": {"max": c.projects.size(), "what": "the %d projects" % c.projects.size()},
		"visitor_helped": {"max": c.visitors.size(), "what": "the %d visitors" % c.visitors.size()},
		"rewards_granted": {"max": INF, "what": "granted rewards"},
		"place_visited": {"max": c.pages.size(), "what": "the %d places" % c.pages.size()},
		"letter_read": {"max": c.letters.size(), "what": "the %d letters" % c.letters.size()},
		"resident_talked": {"max": c.residents.size(), "what": "the %d residents" % c.residents.size()},
		"merge": {"max": INF, "what": "merges"},
		"deco_placed": {"max": decos.size(), "what": "the %d obtainable decorations" % decos.size()},
		"named": {"max": c.residents.size() + 1, "what": "the garden name plus %d resident names" % c.residents.size()},
	}
	var at_least_max := {
		"completed": c.projects.size(), "keepsakes": keeps.size(), "outfits": outfits.size(),
		"decorations": decos.size(), "placed": decos.size(), "chains_top": c.chains.size(),
	}
	var distinct_max := {
		"visitor": c.visitors.size(), "resident": c.residents.size(), "type": PuzzleDealer.TYPES.size(),
		"letter": c.letters.size(), "place": c.pages.size(), "project": c.projects.size(),
	}

	var ach_s := U.script_at(U.find_file(["res://src/core/meta/achievements.gd"], ["counters", "unlocked"]))
	var known_events := _known_events(ach_s)
	var event_props := _event_props(ach_s)
	if not event_props.is_empty():
		print("  the code declares props for %d events" % event_props.size())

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
		t.check(d.has("event"), "achievement %s declares an event (plan §4.1 schema)" % aid)
		t.check(d.has("count") or d.has("when") or d.has("at_least") or d.has("distinct"),
			"achievement %s says what makes it unlock (count, distinct, at_least or when)" % aid)

		# --- the trigger signals exist in the code, not only in the data file ---
		var evs := _events_of(d)
		t.check(not evs.is_empty(), "achievement %s listens to at least one event" % aid)
		for ev in evs:
			used_events[ev] = true
			t.check(fam.has(ev), "achievement %s uses an event the game has: '%s'" % [aid, ev])
			if not known_events.is_empty():
				t.check(known_events.has(ev), "achievement %s event '%s' is in Achievements.EVENTS" % [aid, ev])
			# every prop it matches on has to be carried by that event
			if event_props.has(ev):
				var carried: Array = event_props[ev]
				for k in d.get("when", {}):
					t.check(carried.has(str(k)), "achievement %s matches '%s' on %s, which that event carries" % [aid, k, ev])
				for k in d.get("at_least", {}):
					t.check(carried.has(str(k)), "achievement %s needs '%s' on %s, which that event carries" % [aid, k, ev])
				if d.has("distinct"):
					t.check(carried.has(str(d.distinct)), "achievement %s counts distinct '%s', which %s carries" % [aid, str(d.distinct), ev])

		# --- content ids in the conditions exist ---
		_check_ids(aid, d, c)

		# --- the target is reachable, and a promise of "everything" means everything ---
		var target := _target(d, c)
		var bound := _bound(d, c, fam, at_least_max, distinct_max)
		t.check(target >= 1, "achievement %s has a positive target: %d" % [aid, target])
		t.check(target <= int(bound.max), "achievement %s target %d is reachable: max is %d (%s)" % [aid, target, int(bound.max), str(bound.what)])
		var wording := (str(en.get(str(d.get("name_key", "")), "")) + " " + str(en.get(str(d.get("desc_key", "")), ""))).to_lower()
		var says_all := wording.contains("every") or wording.contains("whole") or wording.contains(" all ") or wording.contains("all ")
		if says_all and int(bound.max) < 1000:
			t.check(target == int(bound.max),
				"achievement %s promises everything in its own text, so its target must equal what is reachable: target %d, reachable %d (%s)" % [aid, target, int(bound.max), str(bound.what)])

		# --- i18n ---
		for f in ["name_key", "desc_key"]:
			var key := str(d.get(f, ""))
			t.check(key != "", "achievement %s has %s" % [aid, f])
			if key == "":
				continue
			t.check(en.has(key), "achievement %s %s in en: %s" % [aid, f, key])
			t.check(ar.has(key), "achievement %s %s in ar: %s" % [aid, f, key])
			if en.has(key) and ar.has(key):
				t.check(str(ar[key]) != str(en[key]), "achievement %s %s is translated, not copied: %s" % [aid, f, key])
				t.check(U.has_arabic(str(ar[key])), "achievement %s %s is really Arabic: %s" % [aid, f, key])

		# --- Game Center id: permanent once created in App Store Connect (plan §3.3) ---
		var gc := str(d.get("gc_id", ""))
		t.check(gc == "com.littleline.game.ach_" + aid, "achievement %s gc_id follows com.littleline.game.ach_<id>: %s" % [aid, gc])
		t.check(not gc_ids.has(gc), "achievement gc_id is unique: " + gc)
		gc_ids[gc] = true

	# --- every event the data uses is emitted somewhere in the game code ---
	var code := U.source_text("res://src")
	for ev in used_events:
		var emitted := code.contains("meta_event(\"%s\"" % ev) or code.contains("track(\"%s\"" % ev) or code.contains("observe(\"%s\"" % ev)
		t.check(emitted, "event '%s' is emitted by the game code (Game.meta_event, track or observe)" % ev)

	# --- Content loads the file, and the game's own validator is clean on it (plan §4.1) ---
	var loaded = c.get("achievements")
	t.check(loaded is Array and (loaded as Array).size() == 30, "Content loads data/achievements.json as 30 definitions: got %s" % (str((loaded as Array).size()) if loaded is Array else str(typeof(loaded))))
	if ach_s != null and U.arity(ach_s, "validate_defs") == 1:
		var errs: Array = ach_s.call("validate_defs", list)
		for e in errs:
			print("  validate_defs: ", e)
		t.check(errs.is_empty(), "Achievements.validate_defs finds nothing wrong with the shipped definitions")

	_type_vocabulary(ach_s, c, list)
	_audit_rules(ach_s, list, c)

# --------------------------------------------------------------------------------------------------

## event may be a string or an array of strings.
func _events_of(d: Dictionary) -> Array:
	var out: Array = []
	var e = d.get("event", "")
	if e is Array:
		for x in e:
			out.append(str(x))
	elif str(e) != "":
		out.append(str(e))
	return out

## What the definition counts as its target.
func _target(d: Dictionary, c: Content) -> int:
	var target := 1
	if d.has("count"):
		target = maxi(target, int(d.count))
	for k in d.get("at_least", {}):
		target = maxi(target, int(d.at_least[k]))
	var w = d.get("when", {})
	if w is Dictionary and bool(w.get("page_complete", false)):
		var pg := str(w.get("page", ""))
		if c.pages.has(pg):
			target = maxi(target, (c.pages[pg].get("projects", []) as Array).size())
	return target

## The tightest maximum the achievement has to respect.
func _bound(d: Dictionary, c: Content, fam: Dictionary, at_least_max: Dictionary, distinct_max: Dictionary) -> Dictionary:
	var out := {"max": INF, "what": "unbounded"}
	for ev in _events_of(d):
		if fam.has(ev) and int(fam[ev].max) < int(out.max):
			out = {"max": int(fam[ev].max), "what": str(fam[ev].what)}
	for k in d.get("at_least", {}):
		if at_least_max.has(str(k)) and int(at_least_max[str(k)]) < int(out.max):
			out = {"max": int(at_least_max[str(k)]), "what": "%s reachable" % str(k)}
	if d.has("distinct") and distinct_max.has(str(d.distinct)):
		if int(distinct_max[str(d.distinct)]) < int(out.max):
			out = {"max": int(distinct_max[str(d.distinct)]), "what": "%s values" % str(d.distinct)}
	# a per-place achievement is bounded by that place, not by all three
	var w = d.get("when", {})
	if w is Dictionary and w.has("page") and c.pages.has(str(w.page)):
		var n := (c.pages[str(w.page)].get("projects", []) as Array).size()
		if n < int(out.max):
			out = {"max": n, "what": "the %d projects in %s" % [n, str(w.page)]}
	return out

## Content ids named in the conditions have to exist.
func _check_ids(aid: String, d: Dictionary, c: Content) -> void:
	var w = d.get("when", {})
	if w is Dictionary:
		if w.has("place"):
			t.check(c.pages.has(str(w.place)), "achievement %s names an existing place: %s" % [aid, str(w.place)])
		if w.has("page"):
			t.check(c.pages.has(str(w.page)), "achievement %s names an existing page: %s" % [aid, str(w.page)])
		if w.has("kind") and str(w.kind) in ["sort", "generated_sort", "generated_job", "job"]:
			pass   # a puzzle kind the game really emits
	var dist = d.get("distinct", "")
	if str(dist) != "":
		t.check(["visitor", "resident", "type", "letter", "place", "project"].has(str(dist)), "achievement %s counts distinct '%s', a prop the game carries" % [aid, str(dist)])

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

## The code's own list of events it can emit, if it keeps one (plan §4.3).
func _known_events(s: GDScript) -> Dictionary:
	var out := {}
	if s == null:
		return out
	for k in U.constants(s):
		var v = U.constants(s)[k]
		if v is Array and str(k).to_lower().contains("event"):
			for e in v:
				out[str(e)] = true
	return out

## The props each event carries, as the code declares them.
func _event_props(s: GDScript) -> Dictionary:
	if s == null:
		return {}
	for k in U.constants(s):
		var v = U.constants(s)[k]
		if v is Dictionary and str(k).to_lower().contains("props"):
			return v
	return {}

## The rules themselves: unlock exactly once, counters and distinct sets, save round trip.
func _audit_rules(s: GDScript, list: Array, c: Content) -> void:
	if s == null:
		t.check(false, "src/core/meta/achievements.gd exists and compiles headless (plan §4.1)")
		return
	var o = U.make(s)
	if o == null:
		t.check(false, "Achievements can be instantiated without the scene tree (plan §4.1: pure rules)")
		return
	o.call("setup", list)
	if not o.has_method("observe"):
		t.check(false, "Achievements has observe(event, props) -> Array (plan §4.1); methods: %s" % str(U.method_names(s)))
		return

	var once := _first(list, "single")
	var multi := _first(list, "counted")
	var dist := _first(list, "distinct")
	var thr := _first(list, "at_least")
	print("  rules: single=%s counted=%s distinct=%s threshold=%s" % [
		str(once.get("id", "-")), str(multi.get("id", "-")), str(dist.get("id", "-")), str(thr.get("id", "-"))])

	# a single-shot achievement unlocks once, on the first event
	if not once.is_empty():
		var props: Dictionary = _props_for(once, 0)
		var got1 = o.call("observe", _events_of(once)[0], props)
		t.check(got1 is Array and got1.has(str(once.id)), "observe() unlocks %s on its first event" % str(once.id))
		var got2 = o.call("observe", _events_of(once)[0], props)
		t.check(got2 is Array and got2.is_empty(), "observe() does not unlock %s twice" % str(once.id))

	# a counted achievement waits for its count
	if not multi.is_empty():
		var want := int(multi.count)
		var unlocked_at := -1
		for i in want + 2:
			var got = o.call("observe", _events_of(multi)[0], _props_for(multi, i))
			if got is Array and got.has(str(multi.id)) and unlocked_at < 0:
				unlocked_at = i + 1
		t.check(unlocked_at == want, "counted achievement %s unlocks on event %d (count %d), not before" % [str(multi.id), want, want])

	# a distinct achievement counts values, not repeats
	if not dist.is_empty():
		var want2 := int(dist.count)
		var early := 0
		for i in want2 + 3:
			var rep = o.call("observe", _events_of(dist)[0], _props_for(dist, 0))   # the same value again and again
			if rep is Array and rep.has(str(dist.id)):
				early += 1
		t.check(early == 0, "repeating one value never unlocks distinct achievement %s" % str(dist.id))
		var unlocked_at := -1
		for i in range(1, want2 + 3):
			var got = o.call("observe", _events_of(dist)[0], _props_for(dist, i))
			if got is Array and got.has(str(dist.id)) and unlocked_at < 0:
				unlocked_at = i + 1   # value 0 was already seen above
		t.check(unlocked_at == want2, "distinct achievement %s unlocks on its %dth distinct value: got %d" % [str(dist.id), want2, unlocked_at])

	# a threshold achievement waits for the threshold
	if not thr.is_empty():
		var key := str(thr.at_least.keys()[0])
		var want3 := int(thr.at_least[key])
		var early: Dictionary = _props_for(thr, 0)
		early[key] = want3 - 1
		var r1 = o.call("observe", _events_of(thr)[0], early)
		t.check(r1 is Array and not r1.has(str(thr.id)), "threshold achievement %s does not unlock one short of %d %s" % [str(thr.id), want3, key])
		var at: Dictionary = _props_for(thr, 0)
		at[key] = want3
		var r2 = o.call("observe", _events_of(thr)[0], at)
		t.check(r2 is Array and r2.has(str(thr.id)), "threshold achievement %s unlocks at %d %s" % [str(thr.id), want3, key])

	# save round trip
	if o.has_method("to_dict") and o.has_method("from_dict"):
		var d = o.call("to_dict")
		t.check(typeof(d) == TYPE_DICTIONARY, "Achievements.to_dict() returns a dictionary")
		var o2 = U.make(s)
		if o2 != null:
			o2.call("setup", list)
			o2.call("from_dict", d)
			t.check(JSON.stringify(o2.call("to_dict")) == JSON.stringify(d), "achievement state survives to_dict/from_dict")
			if not once.is_empty():
				t.check(bool(o2.call("is_unlocked", str(once.id))), "an unlocked achievement is still unlocked after a save round trip")
	else:
		t.check(false, "Achievements has to_dict/from_dict (plan §4.1)")

func _props_for(d: Dictionary, i: int) -> Dictionary:
	var p: Dictionary = {}
	for k in d.get("when", {}):
		p[str(k)] = d.when[k]
	for k in d.get("at_least", {}):
		p[str(k)] = int(d.at_least[k])
	if d.has("distinct"):
		p[str(d.distinct)] = "value_%d" % i
	return p

func _first(list: Array, kind: String) -> Dictionary:
	for d in list:
		if typeof(d) != TYPE_DICTIONARY:
			continue
		match kind:
			"single":
				if int(d.get("count", 0)) == 1 and not d.has("distinct") and not d.has("at_least"):
					return d
			"counted":
				if d.has("count") and not d.has("distinct") and int(d.count) >= 3:
					return d
			"distinct":
				if d.has("distinct") and int(d.get("count", 0)) >= 2:
					return d
			"at_least":
				if d.has("at_least"):
					for k in d.at_least:
						if int(d.at_least[k]) >= 2:
							return d
	return {}

## The "type" vocabulary all_types counts must be one set on both paths: what the game records when a puzzle is
## played, and what a save's backfill reads. When they diverged, an endless run reported the generator's own type
## (basic_sort, stack_sort), the vocabulary grew to 18 values for a target of 16, and a player who had finished 13
## real kinds could unlock "Sixteen Ways to Play" early. This checks the size against the achievement's own target,
## computed from the real content rather than a hand-written list.
func _type_vocabulary(ach_s: GDScript, c: Content, list: Array) -> void:
	if ach_s == null or not U.method_names(ach_s).has("type_for"):
		t.check(false, "Achievements.type_for(kind, level) exists, so live play and the backfill count one vocabulary")
		return
	var target := 0
	for d in list:
		if str(d.get("distinct", "")) == "type":
			target = int(d.get("count", 1))
	t.check(target > 0, "an achievement counts distinct puzzle types, with a target: %d" % target)

	var live := {}      # what Game records when a puzzle is played
	for id in c.levels:
		var lv: Dictionary = c.levels[id]
		var kind := "generated_sort" if bool(lv.get("generated", false)) else "sort"
		live[str(ach_s.call("type_for", kind, lv))] = true
	for id in c.jobs:
		live[str(ach_s.call("type_for", "job", c.jobs[id]))] = true
	t.check(not live.has(""), "every type the game records is a real type, not an empty string")
	live.erase("")
	print("  puzzle type vocabulary: %d values %s" % [live.size(), str(live.keys())])
	t.check(live.size() == target, "the live type vocabulary is exactly the achievement's target of %d: got %d %s" % [target, live.size(), str(live.keys())])

	var backfill := {}  # what a save's backfill reads for the same progress
	for id in c.levels:
		backfill[str(ach_s.call("type_for", "sort", c.levels[id]))] = true
	for id in c.jobs:
		backfill[str(ach_s.call("type_for", "job", c.jobs[id]))] = true
	backfill.erase("")
	t.check(backfill.size() == live.size(), "the backfill counts the same vocabulary as live play: %d vs %d" % [backfill.size(), live.size()])
	for v in backfill:
		t.check(live.has(v), "the backfill's type '%s' is one that live play also records" % str(v))

	for g in ["basic_sort", "stack_sort"]:
		t.check(str(ach_s.call("type_for", "generated_sort", {"type": g})) == "sort", "an endless run (%s) counts as sort, not a type of its own" % g)
	t.check(str(ach_s.call("type_for", "generated_job", {"type": "nonogram"})) == "nonogram", "a generated job keeps its own type")
