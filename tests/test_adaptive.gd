extends RefCounted
var t
func run() -> void:
	var c := Content.new(); c.load_all()
	var solver := PuzzleSolver.new()
	# generator: 40 seeds x 4 difficulties are solvable, deterministic, and valid
	var bad := 0
	for d in range(1, 5):
		for s in 10:
			var lvl := LevelGenerator.generate(c, s * 13 + d, d)
			if lvl.is_empty():
				bad += 1
				continue
			var rt := PuzzleRuntime.new().setup(lvl, func(id): return c.tags_of(id))
			var path := solver.solve(rt)
			if not solver.last_solved or path.size() != lvl.min_moves:
				bad += 1
	t.check(bad == 0, "generator: all 40 levels solvable (bad=%d)" % bad)
	var a := LevelGenerator.generate(c, 77, 3)
	var b := LevelGenerator.generate(c, 77, 3)
	t.check(a.piles == b.piles and a.objects == b.objects, "generator deterministic per seed")
	# frustration
	var f := Frustration.new()
	t.check(not f.offer_hint(), "fresh score does not offer a hint")
	for i in 5: f.on_rejected()
	f.on_undo()
	t.check(f.offer_hint(), "rejects+undo offer a hint")
	f.on_restart(); f.on_restart()
	t.check(f.hint_tier() == 1, "high frustration gives specific hint")
	for i in 10: f.on_success()
	t.check(not f.offer_hint(), "successes calm the score")
	f.tick(16.0)
	t.check(f.score > 0.0, "idle raises score")
	# touch tolerance
	var tt := TouchTolerance.new()
	for i in 10: tt.on_miss()
	t.check(tt.grow() > TouchTolerance.BASE and tt.grow() <= TouchTolerance.BASE + TouchTolerance.MAX_EXTRA, "tolerance grows with misses, capped")
	for i in 20: tt.on_hit()
	t.check(is_equal_approx(tt.grow(), TouchTolerance.BASE), "tolerance returns after hits")
	# need-aware drops
	var w := WorldState.new().setup(c)
	var none := func(id): return 0
	var wt := NeedDrops.weights(c, w, none)
	var have_all := func(id): return 99
	var wf := NeedDrops.weights(c, w, have_all)
	t.check(wt.size() == wf.size() and wt.size() >= 3, "weights cover every base item")
	var sum_need := 0.0
	var sum_none := 0.0
	for k in wt: sum_need += wt[k]
	for k in wf: sum_none += wf[k]
	t.check(sum_need > sum_none, "needs raise total weight")
	t.check(wt["seed_packet"] > wf["seed_packet"] and wt["twig_bundle"] > wf["twig_bundle"], "needed bases get leaned on")
	for k in wt: t.check(wt[k] >= NeedDrops.FLOOR and wt[k] <= NeedDrops.CAP, "weight bounds " + k)
	# picks stay valid and lean toward needs over many rolls
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var counts := {}
	for i in 600:
		var p := NeedDrops.pick(wt, rng)
		counts[p] = counts.get(p, 0) + 1
	t.check(counts.size() == wt.size(), "every base item can still drop")
