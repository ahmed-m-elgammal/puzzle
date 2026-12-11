class_name Content
extends RefCounted
## Loads and validates all static game data (JSON under res://data). Never mutates player progress.

var items: Dictionary = {}      # id -> def
var chains: Dictionary = {}     # id -> def
var projects: Dictionary = {}   # id -> def
var project_order: Array = []
var residents: Dictionary = {}
var letters: Array = []
var visitors: Dictionary = {}
var visitor_order: Array = []
var talk: Array = []
var zones: Dictionary = {}
var decorations: Dictionary = {}
var keepsakes: Dictionary = {}    # id -> def (data/keepsakes.json)
var outfits: Dictionary = {}      # id -> def (data/outfits.json)
var pages: Dictionary = {}
var page_order: Array = []
var levels: Dictionary = {}     # id -> def
var level_order: Dictionary = {}  # page_id -> [ids]
var jobs: Dictionary = {}         # id -> def (garden job puzzles: water_path, tool_repair, pattern_plant)
var job_order: Dictionary = {}    # type -> [ids]
var theme: Dictionary = {}
var audio_events: Dictionary = {}
var achievements: Array = []     # data/achievements.json (in-game achievements, the source of truth)

static func read_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Content: cannot open %s" % path)
		return null
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed == null:
		push_error("Content: invalid JSON in %s" % path)
	return parsed

func load_all(root: String = "res://data") -> void:
	for it in read_json(root + "/items.json").get("items", []):
		items[it.id] = it
	for c in read_json(root + "/chains.json").get("chains", []):
		chains[c.id] = c
	for p in read_json(root + "/projects.json").get("projects", []):
		projects[p.id] = p
		project_order.append(p.id)
	for r in read_json(root + "/residents.json").get("residents", []):
		residents[r.id] = r
	var dd: Dictionary = read_json(root + "/decorations.json")
	for z in dd.get("zones", []):
		zones[z.id] = z
	for d in dd.get("decorations", []):
		decorations[d.id] = d
	for k in read_json(root + "/keepsakes.json").get("keepsakes", []):
		keepsakes[k.id] = k
	for o in read_json(root + "/outfits.json").get("outfits", []):
		outfits[o.id] = o
	var sj = read_json(root + "/story.json")
	if sj is Dictionary:
		letters = sj.get("letters", [])
		talk = sj.get("talk", [])
		for v in sj.get("visitors", []):
			visitors[v.id] = v
			visitor_order.append(v.id)
	for pg in read_json(root + "/pages.json").get("pages", []):
		pages[pg.id] = pg
		page_order.append(pg.id)
		if pg.has("level_file"):
			var ld: Dictionary = read_json(root + "/" + pg.level_file)
			level_order[pg.id] = []
			for lv in ld.get("levels", []):
				levels[lv.id] = lv
				level_order[pg.id].append(lv.id)
	var jf = read_json(root + "/levels/jobs.json")
	if jf is Dictionary:
		for jt in jf:
			job_order[jt] = []
			for lv in jf[jt]:
				jobs[lv.id] = lv
				job_order[jt].append(lv.id)
	# place-specific puzzle sets (baked by tests/bake_market.gd) join the same per-type queues, tagged with their place
	for extra in ["market_jobs", "garden_types", "place_types"]:
		var mf = read_json(root + "/levels/%s.json" % extra)
		if mf is Dictionary:
			for jt in mf:
				if not job_order.has(jt):
					job_order[jt] = []
				for lv in mf[jt]:
					_ints(lv)
					jobs[lv.id] = lv
					job_order[jt].append(lv.id)
	_grow_word_bank()
	theme = read_json(root + "/theme.json")
	audio_events = read_json(root + "/audio_events.json").get("events", {})
	var af = read_json(root + "/achievements.json")
	if af is Dictionary:
		achievements = af.get("achievements", [])

## Every word a word-garden level ships joins the dictionary, in both languages. The bank file is what the generator
## draws from; this makes it complete at run time, so a word one level teaches is accepted everywhere it can be spelled.
func _grow_word_bank() -> void:
	for loc in Locales.codes():
		var words := []
		for id in jobs:
			if str(jobs[id].get("type", "")) != "word_garden":
				continue
			var s: Dictionary = jobs[id].get("sets", {}).get(loc, {})
			for w in s.get("targets", []) + s.get("extras", []):
				words.append(w)
		WordLogic.add_words(loc, words)

## JSON numbers load as floats; vine boards use tile numbers as dictionary keys, so make them whole numbers.
static func _ints(lv: Dictionary) -> void:
	var ty: String = lv.get("type", "")
	if ty == "vine_trail":
		for k in ["blocked", "solution"]:
			var a := []
			for v in lv[k]:
				a.append(int(v))
			lv[k] = a
		lv["start"] = int(lv.start)
	elif ty in ["shelf_order", "torn_page", "fair_scales", "exact_change"]:
		for k in lv.keys():
			if lv[k] is Array and k in ["start", "solution", "slots", "rots", "weights", "coins"]:
				lv[k] = lv[k].map(func(v): return int(v))
		for k in ["n", "cols", "rows", "fixed", "target", "limit", "opt", "min_moves"]:
			if lv.has(k):
				lv[k] = int(lv[k])
		if ty == "shelf_order":
			for c in lv.clues:
				for k in ["a", "b"]:
					if c.has(k):
						c[k] = int(c[k])

func item(id: String) -> Dictionary:
	return items.get(id, {})

## The tier of one item: its merge tier, or 1 for an item with no merge chain. Sortable items have no merge_tier
## and can still reach the workbench board, so nothing may read merge_tier without this default.
func tier(it: Dictionary) -> int:
	return maxi(1, int(it.get("merge_tier", 1)))

func next_tier_item(item_id: String) -> String:
	var it := item(item_id)
	if it.get("kind", "") != "merge":
		return ""
	var chain: Dictionary = chains.get(it.merge_chain_id, {})
	for t in chain.get("tiers", []):
		if int(t.tier) == int(it.merge_tier) + 1:
			return t.item_id
	return ""

func tags_of(item_id: String) -> Array:
	return item(item_id).get("tags", [])

func color(token: String) -> Color:
	return Color.html(theme.colors.get(token, "#ff00ff"))

## Returns an Array of error strings; empty means content is valid.
func _reward_ref_err(owner: String, rw: Dictionary) -> String:
	match rw.get("type", ""):
		"keepsake":
			if not keepsakes.has(rw.get("id", "")): return "%s rewards missing keepsake %s" % [owner, rw.get("id", "")]
		"outfit":
			if not outfits.has(rw.get("id", "")): return "%s rewards missing outfit %s" % [owner, rw.get("id", "")]
		"decoration":
			if not decorations.has(rw.get("id", "")): return "%s rewards missing decoration %s" % [owner, rw.get("id", "")]
	return ""

func validate() -> Array:
	var errs: Array = []
	for id in chains:
		var seen := []
		for t in chains[id].tiers:
			if not items.has(t.item_id):
				errs.append("chain %s references missing item %s" % [id, t.item_id])
			seen.append(int(t.tier))
		if chains[id].tiers.size() < 3:
			errs.append("chain %s has fewer than 3 tiers" % id)
	for pid in projects:
		var p: Dictionary = projects[pid]
		for r in p.requirements:
			if not items.has(r.item_id):
				errs.append("project %s needs missing item %s" % [pid, r.item_id])
		for pre in p.prerequisites:
			if not projects.has(pre):
				errs.append("project %s has missing prerequisite %s" % [pid, pre])
		for rw in p.rewards:
			if rw.type == "decoration" and not decorations.has(rw.id):
				errs.append("project %s rewards missing decoration %s" % [pid, rw.id])
	for id in items:
		var it: Dictionary = items[id]
		if it.get("tags", []).has("category:golden"):
			if not chains.has(it.get("merge_chain_id", "")):
				errs.append("golden item %s has missing chain" % id)
	for oid in outfits:
		if not residents.has(outfits[oid].get("resident_id", "")):
			errs.append("outfit %s has missing resident" % oid)
	for pid2 in projects:
		for rw2 in projects[pid2].get("rewards", []):
			var e := _reward_ref_err("project " + pid2, rw2)
			if e != "": errs.append(e)
	for jid2 in jobs:
		for rw3 in jobs[jid2].get("rewards", []):
			var e2 := _reward_ref_err("job " + jid2, rw3)
			if e2 != "": errs.append(e2)
	for lid in levels:
		var lv: Dictionary = levels[lid]
		var obj_ids := {}
		for o in lv.objects:
			if not items.has(o.item_id):
				errs.append("level %s uses missing item %s" % [lid, o.item_id])
			obj_ids[o.instance_id] = true
		var cap := 0
		var cids := {}
		for c in lv.containers:
			if c.capacity <= 0:
				errs.append("level %s container %s has invalid capacity" % [lid, c.id])
			cap += int(c.capacity)
			cids[c.id] = true
		for c in lv.containers:
			if c.has("locked_by") and not cids.has(c.locked_by):
				errs.append("level %s container %s locked by missing container" % [lid, c.id])
		if cap < lv.objects.size():
			errs.append("level %s capacity %d is below object count %d" % [lid, cap, lv.objects.size()])
		var in_piles := 0
		for pile in lv.piles:
			for oid in pile:
				in_piles += 1
				if not obj_ids.has(oid):
					errs.append("level %s pile references missing object %s" % [lid, oid])
		if in_piles != lv.objects.size():
			errs.append("level %s piles hold %d objects but %d are defined" % [lid, in_piles, lv.objects.size()])
		for rw in lv.rewards:
			if rw.type == "item" and not items.has(rw.id):
				errs.append("level %s rewards missing item %s" % [lid, rw.id])
	for jid in jobs:
		var jv: Dictionary = jobs[jid]
		for rw in jv.get("rewards", []):
			if rw.type == "item" and not items.has(rw.id):
				errs.append("job %s rewards missing item %s" % [jid, rw.id])
		if jv.type == "water_path":
			errs.append_array(WaterLogic.validate(jv))
		elif jv.type == "pattern_plant":
			errs.append_array(PlantLogic.validate(jv))
		elif jv.type == "route_connect":
			errs.append_array(RouteLogic.validate(jv))
		elif jv.type == "spot_find":
			errs.append_array(SpotLogic.validate(jv))
		elif jv.type == "word_garden":
			errs.append_array(WordLogic.validate(jv))
		elif jv.type == "merge_board":
			errs.append_array(MergeLogic.validate(jv))
		elif jv.type == "nonogram":
			errs.append_array(NonoLogic.validate(jv))
		elif jv.type == "memory_sequence":
			errs.append_array(ChimeLogic.validate(jv))
		elif jv.type == "vine_trail":
			errs.append_array(VineLogic.validate(jv))
		elif jv.type == "seed_rows":
			errs.append_array(SeedLogic.validate(jv))
		elif jv.type == "shelf_order":
			errs.append_array(ShelfLogic.validate(jv))
		elif jv.type == "torn_page":
			errs.append_array(TornLogic.validate(jv))
		elif jv.type == "fair_scales":
			errs.append_array(ScalesLogic.validate(jv))
		elif jv.type == "exact_change":
			errs.append_array(ChangeLogic.validate(jv))
		elif jv.type == "tool_repair":
			errs.append_array(ToolLogic.validate(jv))
			if not items.has(jv.tool):
				errs.append("job %s uses missing tool item %s" % [jid, jv.tool])
	for pgid in pages:
		for pid in pages[pgid].get("projects", []):
			if not projects.has(pid):
				errs.append("page %s references missing project %s" % [pgid, pid])
	for pgid in pages:
		var pgd: Dictionary = pages[pgid]
		var ua: String = pgd.get("unlock_after", "")
		if ua != "" and not projects.has(ua):
			errs.append("page %s unlocks after missing project %s" % [pgid, ua])
		for rid in pgd.get("residents", []):
			if not residents.has(rid):
				errs.append("page %s has missing resident %s" % [pgid, rid])
		for pid in pgd.get("projects", []):
			if projects.has(pid) and projects[pid].page_id != pgid:
				errs.append("project %s is listed on %s but says %s" % [pid, pgid, projects[pid].page_id])
	for jid in jobs:
		var jp: String = jobs[jid].get("place", "")
		if jp != "" and not pages.has(jp):
			errs.append("job %s is for missing place %s" % [jid, jp])
	errs.append_array(Story.validate(self))
	if achievements.is_empty():
		errs.append("no achievements defined")
	errs.append_array(Achievements.validate_defs(achievements))
	return errs
