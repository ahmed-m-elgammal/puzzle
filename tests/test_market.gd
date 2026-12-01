extends RefCounted
## Buttonbrook Market: data is complete, every material can be earned, every baked puzzle verifies, strings exist in EN+AR.
var t
func run() -> void:
	var c := Content.new()
	c.load_all()
	t.check(c.validate().is_empty(), "market content validates")
	var pg: Dictionary = c.pages.buttonbrook_market
	t.check(pg.available and pg.projects.size() == 5 and pg.residents.size() == 2, "market page: 5 stalls, 2 residents")
	var w := WorldState.new().setup(c)
	t.check(not w.place_open("buttonbrook_market"), "market starts closed")
	w.completed["shop_counter_project"] = true
	t.check(w.place_open("buttonbrook_market"), "opens after the bookshop counter")
	# supply: every required item is paid out by enough market puzzles
	var supply := {}
	var n_jobs := 0
	for jt in c.job_order:
		for id in c.job_order[jt]:
			var lv: Dictionary = c.jobs[id]
			if lv.get("place", "") != "buttonbrook_market":
				continue
			n_jobs += 1
			t.check(not lv.get("generated", false) and JobGenerator.verify(lv), "market puzzle verifies: " + id)
			for rw in lv.rewards:
				if rw.type == "item":
					supply[rw.id] = int(supply.get(rw.id, 0)) + int(rw.amount)
	t.check(n_jobs >= 15, "at least 15 market puzzles, got %d" % n_jobs)
	var need := {}
	for pid in pg.projects:
		for rq in c.projects[pid].requirements:
			need[rq.item_id] = int(need.get(rq.item_id, 0)) + int(rq.amount)
	for iid in need:
		t.check(int(supply.get(iid, 0)) >= int(need[iid]), "enough %s earnable (%d of %d)" % [iid, int(supply.get(iid, 0)), int(need[iid])])
	# stalls chain in order
	t.check(c.projects.mk_awning_project.prerequisites.is_empty() and c.projects.mk_lights_project.prerequisites == ["mk_buttons_project"], "stall order")
	# visitors have their own queue per place
	var gv := Story.active_visitor(c, w, "buttonbrook_market")
	t.check(gv.is_empty(), "no market visitor before the awning")
	w.completed["mk_awning_project"] = true
	t.check(Story.active_visitor(c, w, "buttonbrook_market").get("id", "") == "olive", "olive visits after the awning")
	t.check(Story.active_visitor(c, w).get("id", "") != "olive", "market visitors never show in the garden")
	var inv := {"twig_bundle": 1}
	var res := Story.give(c, w, "olive", func(i): return inv.get(i, 0), func(i, k): inv[i] -= k; return true)
	t.check(res.ok and w.visitors_done.has("olive"), "olive can be helped")
	# art source has every stall and resident
	var src := FileAccess.get_file_as_string("res://src/ui/world/market_art.gd")
	for pid in pg.projects:
		var node: String = c.projects[pid].node
		t.check(src.count('"%s": Rect2' % node) == 1 and src.count('"%s": Vector2' % node) >= 1, "market art has stall " + node)
	for rid in pg.residents:
		t.check(src.count('"%s": Vector2' % rid) >= 1 and src.count('"%s":\n' % rid) >= 1, "market draws " + rid)
		t.check(OutfitOverlay.ANCHORS.has(rid), "outfit anchor for " + rid)
	# strings in both languages
	var en = Content.read_json("res://data/i18n/en.json")
	var ar = Content.read_json("res://data/i18n/ar.json")
	var keys: Array = []
	for pid in pg.projects:
		var pr: Dictionary = c.projects[pid]
		keys += [pr.title_key, pr.desc_key, pr.reaction_key]
		for rq in pr.requirements:
			keys.append(c.item(rq.item_id).name_key)
	for rid in pg.residents:
		keys.append(c.residents[rid].name_key)
		keys += c.residents[rid].lines
	for tl in c.talk:
		if pg.residents.has(tl.resident):
			keys.append(tl.key)
	for l in c.letters:
		if l.from in pg.residents or l.from.begins_with("visitor:") and c.visitors[l.from.substr(8)].get("place", "") == "buttonbrook_market":
			keys += [l.title_key, l.body_key]
	for vid in ["olive", "basil"]:
		var v: Dictionary = c.visitors[vid]
		keys += [v.name_key, v.ask_key, v.thanks_key]
	for k in keys:
		t.check(en.has(k) and ar.has(k) and str(ar[k]) != "", "market string " + str(k))
