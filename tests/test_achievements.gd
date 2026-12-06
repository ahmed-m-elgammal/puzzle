extends RefCounted
## In-game achievements: the rules, the reachability audit, the save round trip and the v2 -> v3 migration.
var t

func run() -> void:
	var c := Content.new()
	c.load_all()
	var errs := Achievements.validate_defs(c.achievements)
	for e in errs:
		print("  achievement error: ", e)
	t.check(errs.is_empty(), "achievement definitions validate")
	t.check(c.achievements.size() == 30, "30 achievements")
	_counters(c)
	_audit(c)
	_locale_keys(c)
	_round_trip(c)
	_migration()
	_reconcile(c)
	_bad_save(c)
	_types(c)

func _counters(c: Content) -> void:
	var a := Achievements.new().setup(c.achievements)
	var first := a.observe("puzzle_completed", {"kind": "sort", "type": "sort", "clean": true, "new_stamps": 1, "generated": false})
	t.check(first.has("first_puzzle"), "finishing a puzzle unlocks First Lines")
	t.check(a.observe("puzzle_completed", {"kind": "sort", "type": "sort", "clean": true, "new_stamps": 1}).is_empty(), "an unlocked achievement never unlocks twice")
	t.check(a.is_unlocked("first_puzzle"), "First Lines stays unlocked")
	# a counter achievement needs its full target
	for i in 3:
		a.observe("letter_read", {"letter": "l%d" % i, "read": i + 1})
	t.check(not a.is_unlocked("five_letters") and a.progress("five_letters") == 3, "five letters counts up but does not fire early")
	a.observe("letter_read", {"letter": "l3", "read": 4})
	a.observe("letter_read", {"letter": "l4", "read": 5})
	t.check(a.is_unlocked("five_letters"), "five letters unlocks at five")
	# distinct counting ignores repeats
	var b := Achievements.new().setup(c.achievements)
	for vid in ["juniper", "juniper", "marlo"]:
		b.observe("visitor_helped", {"visitor": vid})
	t.check(b.progress("all_visitors") == 2, "distinct visitors are counted once each")
	# when/at_least matching
	var d := Achievements.new().setup(c.achievements)
	d.observe("commission_completed", {"page": "quiet_garden", "page_complete": false, "completed": 3})
	t.check(not d.is_unlocked("garden_whole"), "a half-restored garden does not unlock the whole-garden achievement")
	d.observe("commission_completed", {"page": "quiet_garden", "page_complete": true, "completed": 6})
	t.check(d.is_unlocked("garden_whole"), "the whole garden unlocks when its last project lands")
	t.check(not d.is_unlocked("books_whole"), "another place's projects do not unlock the bookshop")
	# a non-matching prop value never fires
	var e := Achievements.new().setup(c.achievements)
	e.observe("deco_placed", {"placed": 4, "owned": 4})
	t.check(not e.is_unlocked("deco_5"), "four decorations are not five")
	e.observe("deco_placed", {"placed": 5, "owned": 5})
	t.check(e.is_unlocked("deco_5"), "five decorations unlock A Little Dressing Up")
	# the clean-run and score-facing signals
	var f := Achievements.new().setup(c.achievements)
	f.observe("puzzle_completed", {"kind": "sort", "type": "sort", "clean": false, "new_stamps": 1})
	t.check(not f.is_unlocked("clean_run"), "a hint or undo blocks the clean run")
	f.observe("puzzle_completed", {"kind": "sort", "type": "sort", "clean": true, "new_stamps": 1})
	t.check(f.is_unlocked("clean_run"), "a clean run unlocks No Help Needed")

## Every target must be reachable from the content data alone, and the numbers must be the real ones.
func _audit(c: Content) -> void:
	var decos := _reward_ids(c, "decoration")
	var keepsakes := _reward_ids(c, "keepsake")
	var outfits := _reward_ids(c, "outfit")
	print("  reachable: %d decorations, %d keepsakes, %d outfits" % [decos.size(), keepsakes.size(), outfits.size()])
	var reachable := {
		"completed": c.projects.size(), "page_complete": 1, "keepsakes": keepsakes.size(), "decorations": decos.size(),
		"outfits": outfits.size(), "placed": decos.size(), "chains_top": c.chains.size(), "clean": 1, "night": 1,
		"top": 1, "first_time": 1, "generated": 1, "read": c.letters.size(),
	}
	var distinct_sizes := {"visitor": c.visitors.size(), "resident": c.residents.size(), "type": PuzzleDealer.TYPES.size()}
	for d in c.achievements:
		var id := str(d.get("id", ""))
		for k in d.get("at_least", {}):
			t.check(int(d.at_least[k]) <= int(reachable.get(k, -1)), "%s: target %s=%s is reachable (%s)" % [id, k, str(d.at_least[k]), str(reachable.get(k, -1))])
		if d.has("distinct"):
			var size := int(distinct_sizes.get(str(d.distinct), -1))
			t.check(int(d.get("count", 1)) <= size, "%s: %s distinct targets fit the %d that exist" % [id, str(d.distinct), size])
		if d.has("count") and not d.has("distinct") and str(d.get("event", "")) == "letter_read":
			t.check(int(d.count) <= c.letters.size(), "%s: letter target fits the %d letters" % [id, c.letters.size()])
	# the two numbers the plan got wrong: job rewards also hand out decorations and a keepsake
	t.check(decos.size() == 18, "all 18 decorations are obtainable")
	t.check(keepsakes.size() == 8, "all 8 keepsakes are obtainable")
	t.check(outfits.size() == 7, "all 7 outfits are obtainable")
	# every dealer type has at least one level to play
	for ty in PuzzleDealer.TYPES:
		if ty.kind == "job":
			t.check(c.job_order.has(ty.id) and not c.job_order[ty.id].is_empty(), "dealer type %s has levels" % ty.id)
	t.check(c.levels.size() == 10, "the 10 hand-made sorting levels are still there")

## Every decoration, keepsake and outfit the content can ever grant, from any source.
func _reward_ids(c: Content, kind: String) -> Dictionary:
	var out := {}
	var scan := func(rewards: Array) -> void:
		for r in rewards:
			if str(r.get("type", "")) == kind:
				out[str(r.get("id", ""))] = true
	for pid in c.projects:
		scan.call(c.projects[pid].get("rewards", []))
	for vid in c.visitors:
		scan.call(c.visitors[vid].get("rewards", []))
	for jid in c.jobs:
		scan.call(c.jobs[jid].get("rewards", []))
	for lid in c.levels:
		scan.call(c.levels[lid].get("rewards", []))
	out.erase("")
	return out

func _locale_keys(c: Content) -> void:
	var en = Content.read_json("res://data/i18n/en.json")
	var ar = Content.read_json("res://data/i18n/ar.json")
	for d in c.achievements:
		for k in [str(d.get("name_key", "")), str(d.get("desc_key", ""))]:
			t.check(en.has(k), "en has " + k)
			t.check(ar.has(k), "ar has " + k)
	for k in ["toast.achievement", "ach.title", "ach.count", "ach.progress", "ach.hidden_hint", "settings.game_center",
			"settings.nudges", "lb.title", "lb.best", "lb.none", "lb.open", "lb.local", "lb.run",
			"gc.off", "gc.signed_in", "gc.signed_out", "gc.unavailable", "gc.error"]:
		t.check(en.has(k) and ar.has(k), "both locales have " + k)

func _round_trip(c: Content) -> void:
	var a := Achievements.new().setup(c.achievements)
	a.observe("letter_read", {"letter": "l_welcome", "read": 1})
	a.observe("visitor_helped", {"visitor": "juniper"})
	var saved = JSON.parse_string(JSON.stringify(a.to_dict()))
	var b := Achievements.new().setup(c.achievements)
	b.from_dict(saved)
	t.check(b.is_unlocked("first_letter"), "unlocks survive a JSON round trip")
	t.check(b.progress("all_visitors") == 1, "distinct sets survive a JSON round trip")
	t.check(b.unlocked_count() == a.unlocked_count(), "nothing is lost in the round trip")

func _migration() -> void:
	var sv := SaveService.new()
	var v2 := {"schema_version": 2, "settings": {"music": false, "locale": "ar"}, "tutorial": {"tut_welcome": true},
		"inventory": {"items": {"seed_packet": 3}, "ink": 40, "stickers": 2}, "merge": {"board": [], "discovered": ["sprout_pot"]},
		"world": {"completed": ["garden_path_project"], "letters_read": ["l_welcome"], "keepsakes": ["garden_keepsake"]},
		"progress": {"levels": {"garden_001": {"moves": 9, "stamps": 2}}}, "puzzle_in_progress": {}, "events": []}
	var m := sv.migrate(v2)
	t.check(int(m.get("schema_version", 0)) == 3, "a v2 save migrates to v3")
	t.check(int(m["inventory"]["items"]["seed_packet"]) == 3, "migration keeps the satchel")
	t.check(int(m["inventory"]["ink"]) == 40 and int(m["inventory"]["stickers"]) == 2, "migration keeps ink and stickers")
	t.check((m["world"]["completed"] as Array).has("garden_path_project"), "migration keeps restored projects")
	t.check((m["world"]["keepsakes"] as Array).has("garden_keepsake"), "migration keeps keepsakes")
	t.check((m["world"]["letters_read"] as Array).has("l_welcome"), "migration keeps read letters")
	t.check(int(m["progress"]["levels"]["garden_001"]["moves"]) == 9, "migration keeps puzzle records")
	t.check(bool(m["tutorial"]["tut_welcome"]) and m["settings"]["locale"] == "ar", "migration keeps flags and settings")
	t.check(m.has("meta") and m.has("notify") and m.has("platform"), "migration adds the three new sections")
	t.check(m["notify"]["permission"] == "unknown" and not bool(m["platform"]["gc_enabled"]), "the new sections start off")
	t.check(int(m["platform"]["best_score"]) == 0 and (m["platform"]["pending_unlocks"] as Array).is_empty(), "no score and nothing queued on a fresh migration")
	# a v3 save is left alone
	var again := sv.migrate(m.duplicate(true))
	t.check(int(again["schema_version"]) == 3, "a v3 save does not migrate again")
	# an old v0 save walks the whole chain
	var v0 := {"inventory": {"seed_packet": 1}, "ink": 5}
	var m0 := sv.migrate(v0)
	t.check(int(m0.get("schema_version", 0)) == 3, "a v0 save reaches v3")
	t.check(int(m0["inventory"]["items"]["seed_packet"]) == 1, "the v0 -> v1 inventory change still works")
	t.check(m0.has("meta") and m0.has("notify") and m0.has("platform"), "a v0 save gains every new section")
	# a half-written section is filled from the defaults instead of crashing a screen
	var filled := SaveService.with_defaults(SaveService.default_notify(), {"permission": "granted"})
	t.check(filled["permission"] == "granted" and filled.has("nudge_count"), "missing keys are filled from the defaults")

## A save that already finished content must still get the achievements whose events can no longer happen.
func _reconcile(c: Content) -> void:
	var full := {"completed": 15, "pages_complete": ["quiet_garden", "lantern_books", "buttonbrook_market"],
		"letters": 19, "visitors": ["v1", "v2", "v3", "v4", "v5"],
		"residents": ["r1", "r2", "r3", "r4", "r5", "r6", "r7"],
		"keepsakes": 8, "decorations": 18, "outfits": 7, "placed": 18, "puzzles": 120, "types": ["t1"],
		"chains_top": 3, "stamps3": true, "named": ["garden", "resident"]}
	var a := Achievements.new().setup(c.achievements)
	var fresh := a.reconcile(full)
	for id in ["first_project", "all_projects", "garden_whole", "books_whole", "market_whole", "first_letter",
			"all_letters", "first_visitor", "all_visitors"]:
		t.check(fresh.has(id), "an existing save backfills %s" % id)
	t.check(fresh.has("first_puzzle") and fresh.has("all_keepsakes") and fresh.has("deco_all"), "other covered facts backfill too")
	t.check(a.reconcile(full).is_empty(), "reconcile never unlocks twice")
	t.check(a.is_unlocked("all_visitors"), "a backfilled unlock stays unlocked")
	var b := Achievements.new().setup(c.achievements)
	t.check(b.reconcile({}).is_empty(), "a fresh save unlocks nothing")
	t.check(b.reconcile({"completed": 0, "letters": 0, "visitors": [], "keepsakes": 0, "decorations": 0, "outfits": 0,
		"placed": 0, "puzzles": 0}).is_empty(), "a save with nothing done unlocks nothing")
	# a missing fact is unknown, not zero: nothing outside what the save proves may unlock
	var d := Achievements.new().setup(c.achievements)
	t.check(d.reconcile({"completed": 2}) == ["first_project"], "only what the save proves unlocks")
	var e := Achievements.new().setup(c.achievements)
	e.reconcile({"letters": 3})
	t.check(e.progress("five_letters") == 3 and not e.is_unlocked("five_letters"), "backfill records partial progress")
	var f := Achievements.new().setup(c.achievements)
	f.reconcile({"letters": 3})
	f.observe("letter_read", {"letter": "x", "read": 4})
	f.observe("letter_read", {"letter": "y", "read": 5})
	t.check(f.is_unlocked("five_letters"), "live play carries on from a backfilled count")

## A save is not trusted: one wrong-typed section must not wipe the list and be written back as empty.
func _bad_save(c: Content) -> void:
	var a := Achievements.new().setup(c.achievements)
	a.from_dict({"counters": {"five_letters": 3}, "sets": {"all_visitors": 5}, "unlocked": {"first_puzzle": 1234}})
	t.check(a.progress("five_letters") == 3, "a valid counter survives a malformed section")
	t.check(a.is_unlocked("first_puzzle"), "a valid unlock survives a malformed section")
	t.check(a.progress("all_visitors") == 0, "a set that is not a list is dropped, not fatal")
	a.observe("letter_read", {"letter": "a", "read": 1})
	t.check(a.progress("five_letters") == 4, "the rules still run after a malformed load")
	var b := Achievements.new().setup(c.achievements)
	b.from_dict({"counters": "nope", "sets": [], "unlocked": "nope"})
	t.check(b.unlocked_count() == 0 and b.progress("first_puzzle") == 0, "sections of the wrong type are ignored")
	b.observe("puzzle_completed", {"kind": "sort", "type": "sort"})
	t.check(b.is_unlocked("first_puzzle"), "an empty load does not break later unlocks")

## The type vocabulary all_types counts must be exactly the target, or the achievement unlocks before it is earned.
func _types(c: Content) -> void:
	var job_types := {}
	for id in c.jobs:
		job_types[Achievements.type_for("job", c.jobs[id])] = true
	t.check(job_types.size() == 15, "the content has 15 job types")
	var v := job_types.duplicate()
	v[Achievements.type_for("sort", {})] = true
	t.check(v.size() == 16, "job types plus a hand-made sort is exactly the target of 16")
	v[Achievements.type_for("generated_sort", {"type": "basic_sort"})] = true
	v[Achievements.type_for("generated_sort", {"type": "stack_sort"})] = true
	t.check(v.size() == 16, "an endless run adds no type, so all_types cannot unlock early")
	t.check(Achievements.type_for("generated_job", {"type": "nonogram"}) == "nonogram", "a generated job keeps its own type")
	t.check(Achievements.type_for("sort", {"type": "basic_sort"}) == "sort", "a hand-made sort is always sort")
