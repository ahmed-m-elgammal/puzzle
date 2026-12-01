extends RefCounted
var t
func run() -> void:
	var c := Content.new()
	c.load_all()
	t.check(c.validate().is_empty(), "content validates with two places")
	var w := WorldState.new().setup(c)
	t.check(w.place_open("quiet_garden") and not w.place_open("lantern_books"), "bookshop starts closed")
	t.check(not w.place_open("buttonbrook_market"), "unavailable place never opens")
	t.check(w.open_places() == ["quiet_garden"], "only the garden is open at first")
	# the bookshop's first job is locked behind the bench
	t.check(w.project_state("shop_shelves_project") == "locked", "shelves wait for the bench")
	for pid in ["garden_path_project", "greenhouse_roof_project", "garden_bench_project"]:
		w.completed[pid] = true
	t.check(w.place_open("lantern_books") and w.open_places().size() == 2, "bench restored opens the bookshop")
	t.check(w.project_state("shop_shelves_project") == "available", "shelves now available")
	# place jobs: dealt only once the place is open, and first
	var prog := Progression.new().setup(c)
	for i in range(1, 7):
		pass
	t.check(prog.next_job("tool_repair", ["quiet_garden"]) == "tool_01", "closed place jobs are not dealt")
	t.check(prog.next_job("tool_repair", w.open_places()) == "tool_07", "open place jobs come first")
	t.check(prog.job_unlocked("tool_07") and prog.job_unlocked("tool_09"), "place jobs unlock without the garden queue")
	prog.record("tool_07", 7, 3)
	t.check(prog.next_job("tool_repair", w.open_places()) == "tool_08", "next place job follows")
	t.check(prog.next_job("tool_repair") == "tool_01", "garden queue unchanged")
	# every project requirement is reachable: a merge item, or the reward of some job
	var from_jobs := {}
	for jid in c.jobs:
		for r in c.jobs[jid].get("rewards", []):
			if r.get("type", "") == "item":
				from_jobs[r.id] = true
	for pid in c.projects:
		for r in c.projects[pid].requirements:
			var it: Dictionary = c.item(r.item_id)
			t.check(it.get("kind", "") == "merge" or from_jobs.has(r.item_id), "%s: %s can be obtained" % [pid, r.item_id])
	# every spot has art nodes and labels (BookshopArt needs the Game autoload, so read its source)
	var art_src := FileAccess.get_file_as_string("res://src/ui/world/bookshop_art.gd")
	for pid in c.pages.lantern_books.projects:
		var node: String = c.projects[pid].node
		t.check(art_src.count('"%s": Vector2' % node) >= 1 and art_src.count('"%s": Rect2' % node) == 1, "bookshop art has node " + node)
	for rid in c.pages.lantern_books.residents:
		t.check(art_src.count('"%s": Vector2' % rid) >= 1 and art_src.count('"%s":\n' % rid) >= 1, "bookshop draws " + rid)
	# persistence
	w.current_place = "lantern_books"
	var w2 := WorldState.new().setup(c)
	w2.completed = w.completed.duplicate()
	w2.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	t.check(w2.current_place == "lantern_books", "current place is saved")
	var w3 := WorldState.new().setup(c)
	w3.from_dict({"current_place": "lantern_books"})
	t.check(w3.current_place == "quiet_garden", "a closed place falls back to the garden")
	# i18n parity for the new keys
	var en = Content.read_json("res://data/i18n/en.json")
	var ar = Content.read_json("res://data/i18n/ar.json")
	for k in ["page.lantern_books", "page.gate", "page.door", "map.title", "map.locked", "map.soon", "toast.arrived", "toast.place_open", "keepsake.bookshop_keepsake"]:
		t.check(en.has(k) and ar.has(k), "i18n " + k)
	for pid in c.pages.lantern_books.projects:
		var pr: Dictionary = c.projects[pid]
		for k in [pr.title_key, pr.desc_key, pr.reaction_key]:
			t.check(en.has(k) and ar.has(k), "i18n " + k)
	for it in ["feather_duster", "paste_pot", "letter_opener"]:
		t.check(en.has("item.%s.name" % it) and ar.has("item.%s.name" % it), "i18n item " + it)
