extends RefCounted
var t

func _sig(lv: Dictionary) -> String:
	var c := lv.duplicate(true)
	for k in ["id", "hint_key", "rewards"]:
		c.erase(k)
	return JSON.stringify(c, "", true)

func run() -> void:
	var content := Content.new()
	content.load_all()
	var ar_words := []
	for id in content.jobs:
		if content.jobs[id].type == "word_garden":
			var s: Dictionary = content.jobs[id].sets.ar
			for w in s.targets + s.extras:
				if not ar_words.has(w):
					ar_words.append(w)
	for type in JobGenerator.TYPES:
		for d in [1, 2, 3, 4]:
			var seen := {}
			var fails := 0
			var dupes := 0
			for s in 25:
				var lv := JobGenerator.generate(type, s, d, s % 4, ar_words)
				if lv.is_empty():
					fails += 1
					continue
				var again := JobGenerator.generate(type, s, d, s % 4, ar_words)
				if JSON.stringify(lv, "", true) != JSON.stringify(again, "", true):
					t.check(false, "%s d%d seed %d not deterministic" % [type, d, s])
				if not JobGenerator.verify(lv):
					t.check(false, "%s d%d seed %d fails verification" % [type, d, s])
				var sig := _sig(lv)
				if seen.has(sig):
					dupes += 1
				seen[sig] = true
			t.check(fails == 0, "%s d%d: every seed yields a valid board (fails=%d)" % [type, d, fails])
			t.check(dupes <= 2, "%s d%d: near-duplicate boards across seeds (dupes=%d)" % [type, d, dupes])
	# solvability proof for types that expose a solver
	for s in 10:
		var w := JobGenerator.generate("water_path", s, 3, 1)
		t.check(WaterLogic.is_complete(w, WaterLogic.solve(w).map(func(a): return Vector2i(a.x, a.y))), "water solution completes")
		var tl := JobGenerator.generate("tool_repair", s, 3, 1)
		var st: Array = tl.state
		for m in ToolLogic.solve(tl, st):
			st = ToolLogic.apply(tl, st, m)
		t.check(ToolLogic.is_solved(tl, st), "tool solution solves")
		var ng := JobGenerator.generate("nonogram", s, 2, 0)
		var g := NonoLogic.solve_by_lines(ng)
		t.check(g == NonoLogic.solution(ng).map(func(r): return r.duplicate()) or NonoLogic.validate(ng).is_empty(), "nonogram line-solvable")
		var mg := JobGenerator.generate("merge_board", s, 4, 2)
		t.check(MergeLogic.simulate(mg), "merge board solvable by greedy play")
	# wiring: generated boards enter content and a job screen can read them
	var lv := JobGenerator.generate("route_connect", 3, 2, 0)
	t.check(lv.generated and lv.id.begins_with("gen_route_connect"), "generated id and flag")
	t.check(not lv.rewards.is_empty() and lv.rewards[0].type == "ink", "generated boards pay ink only")
