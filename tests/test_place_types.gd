extends RefCounted
## Books and Market types: Shelf Order, Torn Page, Fair Scales, Exact Change. Rules, solvers, generators, starters, dealer gating, strings.
var t
const TYPES := ["shelf_order", "torn_page", "fair_scales", "exact_change"]
func run() -> void:
	var c := Content.new()
	c.load_all()
	t.check(c.validate().is_empty(), "content validates with the place types")
	for type in TYPES:
		var starters: Array = c.job_order.get(type, [])
		t.check(starters.size() == 3, "%s has 3 starter boards" % type)
		for id in starters:
			t.check(JobGenerator.verify(c.jobs[id]), "starter verifies: " + id)
			t.check(JobGenerator.verify(c.jobs[id]) and c.jobs[id].min_moves > 0, "starter needs moves: " + id)
		t.check(c.jobs[starters[0]].has("hint_key"), "%s first board has a tutorial" % type)
	_shelf()
	_torn()
	_scales()
	_change()
	_generators()
	_dealer(c)
	_strings()

func _shelf() -> void:
	var lv := JobGenerator.generate("shelf_order", 5, 3, 0)
	t.check(ShelfLogic.count_solutions(int(lv.n), lv.clues, 2) == 1, "shelf clues have one answer")
	t.check(ShelfLogic.is_solved(lv, lv.solution) and not ShelfLogic.is_solved(lv, lv.start), "shelf solution solves, start does not")
	var o: Array = lv.start.duplicate()
	var guard := 0
	while not ShelfLogic.is_solved(lv, o) and guard < 20:
		guard += 1
		var h := ShelfLogic.hint(lv, o)
		o = ShelfLogic.swapped(o, int(h.slot), int(h.from))
	t.check(ShelfLogic.is_solved(lv, o) and guard <= int(lv.min_moves), "shelf hints solve within min_moves (%d)" % guard)
	t.check(ShelfLogic.swaps_needed(lv.start, lv.solution) == int(lv.min_moves), "shelf min_moves is the swap distance")
	var bad: Dictionary = lv.duplicate(true)
	bad.solution = lv.start
	t.check(not ShelfLogic.validate(bad).is_empty(), "shelf validator rejects a wrong solution")

func _torn() -> void:
	var lv := JobGenerator.generate("torn_page", 7, 3, 1)
	var st := TornLogic.new_state(lv)
	t.check(not TornLogic.is_solved(st), "torn page starts torn")
	t.check(TornLogic.turned(TornLogic.turned(TornLogic.turned(TornLogic.turned(st, 0), 0), 0), 0).rots == st.rots, "four turns come back")
	var guard := 0
	while not TornLogic.is_solved(st) and guard < 60:
		guard += 1
		var h := TornLogic.hint(st)
		st = TornLogic.swapped(st, int(h.slot), int(h.other)) if h.kind == "swap" else TornLogic.turned(st, int(h.slot))
	t.check(TornLogic.is_solved(st), "torn hints solve the page")
	t.check(guard == int(lv.min_moves), "torn hints take min_moves (%d vs %d)" % [guard, int(lv.min_moves)])
	t.check(TornLogic.placed_count(st) == lv.slots.size(), "all pieces home when solved")

func _scales() -> void:
	var lv := JobGenerator.generate("fair_scales", 9, 3, 0)
	var s := ScalesLogic.new_state(lv)
	t.check(ScalesLogic.diff(lv, s) != 0, "scales start unbalanced")
	t.check(ScalesLogic.is_solved(lv, lv.solution), "scales stored solution balances")
	var guard := 0
	while not ScalesLogic.is_solved(lv, s) and guard < 40:
		guard += 1
		var h := ScalesLogic.hint(lv, s)
		while int(s[int(h.weight)]) != int(h.to):
			s = ScalesLogic.cycled(s, int(h.weight))
	t.check(ScalesLogic.is_solved(lv, s), "scales hints solve it")
	t.check(ScalesLogic.cycled(ScalesLogic.cycled(ScalesLogic.cycled(s, 0), 0), 0)[0] == s[0], "three taps cycle a weight back")

func _change() -> void:
	var lv := JobGenerator.generate("exact_change", 11, 3, 0)
	var s := ChangeLogic.new_state(lv)
	var guard := 0
	while not ChangeLogic.is_solved(lv, s) and guard < 30:
		guard += 1
		var h := ChangeLogic.hint(lv, s)
		var r := ChangeLogic.add(lv, s, int(h.add)) if h.has("add") else ChangeLogic.remove(s, int(h.remove))
		s = r.state
	t.check(ChangeLogic.is_solved(lv, s) and guard == int(lv.opt), "change hints pay with the fewest coins (%d)" % guard)
	t.check(not ChangeLogic.add(lv, [0, 0, 0, 0].slice(0, lv.coins.size()), 0).has("nothing"), "add returns a result")
	var over := {"coins": [1, 2, 5], "target": 3, "limit": 5, "opt": 2, "min_moves": 2}
	t.check(ChangeLogic.add(over, [0, 1, 0], 2).reason == "change_over", "too much is refused")
	var full := {"coins": [1, 2, 5], "target": 9, "limit": 2, "opt": 3, "min_moves": 3}
	t.check(ChangeLogic.add(full, [1, 1, 0], 0).reason == "change_full", "a full pouch is refused")
	var m := ChangeLogic.min_coins([1, 3, 4], 6)
	t.check(m[6] == 2 and ChangeLogic.greedy_count([1, 3, 4], 6) == 3, "odd coins: 3+3 beats greedy 4+1+1")
	var tricky := 0
	for sd in 12:
		var g := JobGenerator.generate("exact_change", 40 + sd, 3, 0)
		if ChangeLogic.greedy_count(g.coins, int(g.target)) > int(g.opt):
			tricky += 1
	t.check(tricky >= 10, "harder change boards usually trap the biggest-coin habit (%d/12)" % tricky)

func _generators() -> void:
	for type in TYPES:
		var bad := 0
		var empty := 0
		for d in range(1, 5):
			for tw in range(0, 4):
				for sd in 6:
					var lv := JobGenerator.generate(type, 100 + sd, d, tw)
					if lv.is_empty():
						empty += 1
						continue
					if not JobGenerator.verify(lv):
						bad += 1
					if JSON.stringify(JobGenerator.generate(type, 100 + sd, d, tw)) != JSON.stringify(lv):
						bad += 1
		t.check(empty == 0 and bad == 0, "%s: 96 boards valid and deterministic (empty %d, bad %d)" % [type, empty, bad])
	t.check(int(JobGenerator.generate("shelf_order", 3, 1, 0).n) < int(JobGenerator.generate("shelf_order", 3, 4, 0).n), "shelf grows with difficulty")
	t.check(int(JobGenerator.generate("torn_page", 3, 1, 0).slots.size()) < int(JobGenerator.generate("torn_page", 3, 4, 0).slots.size()), "torn page grows with difficulty")

func _dealer(c: Content) -> void:
	var w := WorldState.new().setup(c)
	var prog := Progression.new().setup(c)
	var dealer := PuzzleDealer.new().setup(c, prog, w)
	var ids := dealer.available_types().map(func(x): return x.id)
	for type in TYPES:
		t.check(not ids.has(type), "%s is not dealt at the start" % type)
	var gates := {"shelf_order": "shop_shelves_project", "torn_page": "shop_window_project", "fair_scales": "mk_awning_project", "exact_change": "mk_crates_project"}
	for type in gates:
		w.completed[gates[type]] = true
		ids = dealer.available_types().map(func(x): return x.id)
		t.check(ids.has(type), "%s appears after %s" % [type, gates[type]])
	var js := FileAccess.get_file_as_string("res://src/ui/jobs/job_screen.gd")
	t.check(js.contains("ShelfBoard.new()") and js.contains("TornBoard.new()") and js.contains("ScalesBoard.new()") and js.contains("ChangeBoard.new()"), "job screen maps the four types")

func _strings() -> void:
	var en = Content.read_json("res://data/i18n/en.json")
	var ar = Content.read_json("res://data/i18n/ar.json")
	var keys := ["job.shelf.status", "job.torn.status", "job.scales.status", "job.scales.balanced", "job.change.status", "job.shelf.hint_slot", "job.torn.hint_swap",
		"job.torn.hint_turn", "job.scales.hint_right", "job.scales.hint_left", "job.scales.hint_off", "job.change.hint_add", "job.change.hint_remove",
		"hint.shelf_first", "hint.shelf_plain", "hint.torn_first", "hint.torn_plain", "hint.scales_first", "hint.scales_plain", "hint.change_first", "hint.change_plain",
		"reject.change_over", "reject.change_full"]
	for type in TYPES:
		keys.append("job.%s.title" % type)
		keys.append("job.%s.btn" % type)
	for k in keys:
		t.check(en.has(k) and ar.has(k), "i18n " + k)
