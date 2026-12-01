extends RefCounted
## Vine Trail and Seed Rows: rules, generators, solvers, starters, dealer gating, strings.
var t
func run() -> void:
	var c := Content.new()
	c.load_all()
	t.check(c.validate().is_empty(), "content validates with the garden types")
	for type in ["vine_trail", "seed_rows"]:
		var starters: Array = c.job_order.get(type, [])
		t.check(starters.size() == 3, "%s has 3 starter boards" % type)
		for id in starters:
			t.check(JobGenerator.verify(c.jobs[id]), "starter verifies: " + id)
	_vine()
	_seed()
	_generators()
	_dealer(c)
	_strings()

func _vine() -> void:
	var lv := JobGenerator.generate("vine_trail", 5, 2, 0)
	var p := VineLogic.new_path(lv)
	t.check(p.size() == 1 and p[0] == lv.start, "vine starts at the sprout")
	var sol: Array = lv.solution
	# replay the stored solution step by step
	for k in range(1, sol.size()):
		var r := VineLogic.step(lv, p, int(sol[k]))
		t.check(r.ok, "vine step %d accepted" % k) if not r.ok else null
		p = r.path
	t.check(VineLogic.is_solved(lv, p), "vine solved by its solution")
	# retract and cross
	var q := p.slice(0, 3)
	t.check(VineLogic.step(lv, q, q[1]).path.size() == 2, "stepping back pulls the vine in")
	t.check(not VineLogic.step(lv, q, q[0]).ok or q[0] != q[1], "vine never crosses itself")
	t.check(not VineLogic.step(lv, VineLogic.new_path(lv), 999).ok, "no jumping to a far tile")
	if not lv.blocked.is_empty():
		var head: int = lv.start
		var stone := -1
		for nb in [head + 1, head - 1, head + int(lv.cols), head - int(lv.cols)]:
			if lv.blocked.has(nb):
				stone = nb
		if stone >= 0:
			t.check(not VineLogic.step(lv, [head], stone).ok, "stones block the vine")
	t.check(VineLogic.cut_to(p, p[2]).size() == 3, "cut_to shortens the vine")
	# hints finish the puzzle from the start
	var hp := VineLogic.new_path(lv)
	var guard := 0
	while not VineLogic.is_solved(lv, hp) and guard < 60:
		guard += 1
		var h := VineLogic.hint(lv, hp)
		if h.has("next"):
			hp = VineLogic.step(lv, hp, int(h.next)).path
		else:
			hp = VineLogic.cut_to(hp, int(h.back_to))
	t.check(VineLogic.is_solved(lv, hp), "vine hints lead to a solve")
	# a dead end is recognised and the hint says where to go back to
	var dead := _dead_end_level()
	var bad := [1, 0]
	t.check(VineLogic.complete(dead, bad).is_empty(), "dead end detected")
	t.check(VineLogic.hint(dead, bad).has("back_to"), "stuck vine hint points back")
	t.check(VineLogic.stamps_for(lv, 1) == 3 and VineLogic.stamps_for(lv, 5) == 2 and VineLogic.stamps_for(lv, 9) == 1, "vine stamps")
	var broken := lv.duplicate(true)
	broken.solution = sol.slice(0, sol.size() - 1)
	t.check(not VineLogic.validate(broken).is_empty(), "validator catches a short solution")
	var jump := lv.duplicate(true)
	var s2: Array = jump.solution.duplicate()
	var tmp = s2[1]
	s2[1] = s2[s2.size() - 1]
	s2[s2.size() - 1] = tmp
	jump.solution = s2
	t.check(not VineLogic.validate(jump).is_empty(), "validator catches a jump")

## 3 wide, 1 high strip of three tiles in a row with the sprout in the middle: no vine can cover all three.
func _dead_end_level() -> Dictionary:
	return {"id": "dead", "cols": 3, "rows": 1, "blocked": [], "start": 1, "solution": [1, 0, 2], "min_moves": 1}

func _seed() -> void:
	var lv := JobGenerator.generate("seed_rows", 9, 2, 0)
	var n := int(lv.n)
	var g := SeedLogic.new_grid(lv)
	t.check(not SeedLogic.is_solved(lv, g), "seed bed starts unfinished")
	t.check(SeedLogic.count_solutions(lv.given, n, 3) == 1, "exactly one solution")
	t.check(SeedLogic.solve(lv.given, n) == lv.solution, "solver finds the stored solution")
	# a clash is shown, then cleared
	var i0 := -1
	for i in n * n:
		if int(g[i]) == 0:
			i0 = i
			break
	var first_given := -1
	for i in n * n:
		if int(g[i]) != 0 and (i / n == i0 / n or i % n == i0 % n):
			first_given = i
			break
	if first_given >= 0:
		g[i0] = g[first_given]
		t.check(SeedLogic.conflicts(lv, g).has(i0), "a repeat in a row or column is flagged")
		g[i0] = 0
	# hints fill the bed
	var guard := 0
	while not SeedLogic.is_solved(lv, g) and guard < 80:
		guard += 1
		var h := SeedLogic.hint(lv, g)
		g[int(h.cell)] = int(h.kind)
	t.check(SeedLogic.is_solved(lv, g), "seed hints lead to a solve")
	t.check(SeedLogic.stamps_for(lv, int(lv.min_moves)) == 3 and SeedLogic.stamps_for(lv, int(lv.min_moves) + 5) == 2 and SeedLogic.stamps_for(lv, int(lv.min_moves) + 20) == 1, "seed stamps")
	var two := lv.duplicate(true)
	two.given = lv.given.duplicate()
	for i in n * n:
		two.given[i] = 0
	two.min_moves = n * n
	t.check(not SeedLogic.validate(two).is_empty(), "validator rejects a bed with many solutions")
	var wrong := lv.duplicate(true)
	wrong.solution = lv.solution.duplicate()
	wrong.solution[0] = (int(wrong.solution[0]) % n) + 1
	t.check(not SeedLogic.validate(wrong).is_empty(), "validator rejects a bad solution")

func _generators() -> void:
	for type in ["vine_trail", "seed_rows"]:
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
					var again := JobGenerator.generate(type, 100 + sd, d, tw)
					if JSON.stringify(again) != JSON.stringify(lv):
						bad += 1
		t.check(empty == 0 and bad == 0, "%s: 96 boards valid and deterministic (empty %d, bad %d)" % [type, empty, bad])
	var small := JobGenerator.generate("vine_trail", 3, 1, 0)
	var big := JobGenerator.generate("vine_trail", 3, 4, 0)
	t.check(VineLogic.open_count(small) < VineLogic.open_count(big), "vine difficulty grows the board")
	t.check(int(JobGenerator.generate("seed_rows", 3, 1, 0).n) < int(JobGenerator.generate("seed_rows", 3, 4, 0).n), "seed difficulty grows the bed")

func _dealer(c: Content) -> void:
	var w := WorldState.new().setup(c)
	var prog := Progression.new().setup(c)
	var dealer := PuzzleDealer.new().setup(c, prog, w)
	var ids := dealer.available_types().map(func(x): return x.id)
	t.check(not ids.has("vine_trail") and not ids.has("seed_rows"), "garden types are not dealt at the very start")
	w.completed["greenhouse_roof_project"] = true
	ids = dealer.available_types().map(func(x): return x.id)
	t.check(ids.has("vine_trail") and not ids.has("seed_rows"), "Vine Trail appears after the greenhouse roof")
	w.completed["garden_bench_project"] = true
	ids = dealer.available_types().map(func(x): return x.id)
	t.check(ids.has("seed_rows"), "Seed Rows appears after the bench")
	var js := FileAccess.get_file_as_string("res://src/ui/jobs/job_screen.gd")
	t.check(js.contains("return VineBoard.new()") and js.contains("return SeedBoard.new()"), "job screen maps both types to their boards")

func _strings() -> void:
	var en = Content.read_json("res://data/i18n/en.json")
	var ar = Content.read_json("res://data/i18n/ar.json")
	for k in ["job.vine_trail.title", "job.vine_trail.btn", "job.seed_rows.title", "job.seed_rows.btn", "job.vine.status", "job.seed.status", "job.vine.hint_next",
			"job.vine.hint_back", "job.seed.hint_cell", "job.seed.hint_wrong", "hint.vine_first", "hint.vine_plain", "hint.seed_first", "hint.seed_plain",
			"reject.vine_crossed", "reject.seed_fixed"]:
		t.check(en.has(k) and ar.has(k), "i18n " + k)
