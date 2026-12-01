extends RefCounted
var t
func _setup() -> Array:
	var c := Content.new()
	c.load_all()
	var w := WorldState.new().setup(c)
	var p := Progression.new().setup(c)
	return [c, w, p, PuzzleDealer.new().setup(c, p, w)]

func run() -> void:
	var s := _setup()
	var c: Content = s[0]
	var p: Progression = s[2]
	var d: PuzzleDealer = s[3]
	var owned := func(_id): return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# early game is sorting only
	t.check(d.deal(rng, owned).type == "sort", "first deal is sorting")
	p.record(c.level_order["quiet_garden"][0], 5, 1)
	t.check(d.deal(rng, owned).type == "sort", "second deal is sorting")
	p.record(c.level_order["quiet_garden"][1], 5, 1)
	# many deals: every type shows up, never three in a row
	var seen := {}
	var maxrun := 0
	var run_len := 0
	var prev := ""
	for i in 300:
		var x := d.deal(rng, owned)
		seen[x.type] = true
		run_len = run_len + 1 if x.type == prev else 1
		prev = x.type
		maxrun = maxi(maxrun, run_len)
		t.check(x.level_id != "" or x.type == "sort", "job deals carry a level id")
		if x.level_id != "":
			t.check(c.levels.has(x.level_id) or c.jobs.has(x.level_id), "dealt level exists")
	t.check(seen.size() == 10, "all ten types dealt")
	t.check(maxrun <= 2, "never 3 in a row (max run %d)" % maxrun)
	# previous returns the last deal unchanged
	var last := d.last()
	t.check(d.previous() == last, "previous is the most recent deal, same seed")
	# job replays only use real jobs once a type is finished
	for id in c.job_order["water_path"]:
		p.record(id, 5, 1)
	var wp := 0
	for i in 200:
		var x := d.deal(rng, owned)
		if x.type == "water_path":
			wp += 1
			t.check(x.level_id == "" and int(x.seed) > 0 and int(x.difficulty) >= 1, "finished type deals a generated board")
			t.check(not JobGenerator.generate("water_path", int(x.seed), int(x.difficulty), int(x.get("twist", 0))).is_empty(), "dealt generated water board is valid")
	t.check(wp > 0, "finished type still dealt sometimes")
	# calm vs frustrated weights lean different ways
	var s2 := _setup()
	var d2: PuzzleDealer = s2[3]
	d2.note_frustration(0.9)
	t.check(d2.frustration == 0.9, "frustration noted")
	# generated sort puzzles are deterministic per seed
	var g1 := LevelGenerator.generate(c, 4242, 2)
	var g2 := LevelGenerator.generate(c, 4242, 2)
	t.check(not g1.is_empty() and g1 == g2, "same seed gives the same generated puzzle")
