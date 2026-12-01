extends RefCounted
var t

func _solve_route(lv: Dictionary) -> Dictionary:
	var paths := {}
	for p in lv.pairs:
		var c := int(p.color)
		var sol: Array = lv.solution[str(c)]
		var first := RouteLogic.idx(lv, int(sol[0][0]), int(sol[0][1]))
		var b := RouteLogic.begin(lv, paths, first)
		paths = b.paths
		for k in range(1, sol.size()):
			var r := RouteLogic.extend(lv, paths, c, RouteLogic.idx(lv, int(sol[k][0]), int(sol[k][1])))
			if not r.ok:
				return {}
			paths = r.paths
	return paths

func run() -> void:
	var c := Content.new()
	c.load_all()
	t.check(c.job_order.get("route_connect", []).filter(func(i): return c.jobs[i].get("place", "") == "").size() == 6, "6 route levels")
	t.check(c.job_order.get("spot_find", []).filter(func(i): return c.jobs[i].get("place", "") == "").size() == 6, "6 spot levels")
	t.check(c.job_order.get("memory_sequence", []).filter(func(i): return c.jobs[i].get("place", "") == "").size() == 6, "6 chime levels")
	t.check(c.validate().is_empty(), "new levels validate")
	# route: the stored solution plays out through the real rules, and the hint finishes a blank board
	for id in c.job_order["route_connect"]:
		var lv: Dictionary = c.jobs[id]
		var paths := _solve_route(lv)
		t.check(not paths.is_empty() and RouteLogic.is_solved(lv, paths), "%s solves by its stored solution" % id)
		var hp := {}
		var guard := 0
		while not RouteLogic.is_solved(lv, hp) and guard < 60:
			guard += 1
			var h := RouteLogic.hint(lv, hp)
			if h.is_empty():
				break
			if h.reset:
				hp.erase(h.blocker)
			else:
				var first: int = h.first
				var sol: Array = lv.solution[str(int(h.color))]
				# follow the hint colour's solution cell by cell (what a player following hints would do)
				var cur: Array = hp.get(int(h.color), [])
				if cur.is_empty():
					hp = RouteLogic.begin(lv, hp, RouteLogic.idx(lv, int(sol[0][0]), int(sol[0][1]))).paths
				else:
					var nxt := -1
					for q in sol:
						var qi := RouteLogic.idx(lv, int(q[0]), int(q[1]))
						if not cur.has(qi):
							nxt = qi
							break
					if nxt >= 0:
						var r := RouteLogic.extend(lv, hp, int(h.color), nxt)
						if r.ok:
							hp = r.paths
		t.check(RouteLogic.is_solved(lv, hp), "%s hints lead to a solve" % id)
	var r1: Dictionary = c.jobs["route_01"]
	var first_end: Array = r1.pairs[0].a
	var other_end: Array = r1.pairs[1].a
	var pp: Dictionary = RouteLogic.begin(r1, {}, RouteLogic.idx(r1, int(first_end[0]), int(first_end[1]))).paths
	t.check(pp.has(1) and pp[1].size() == 1, "tapping a flower starts its path")
	t.check(RouteLogic.begin(r1, {}, 999999).is_empty(), "tapping nothing starts nothing")
	var oi := RouteLogic.idx(r1, int(other_end[0]), int(other_end[1]))
	var blocked := RouteLogic.extend(r1, {1: [oi - 1 if oi % int(r1.cols) > 0 else oi + 1]}, 1, oi)
	t.check(not blocked.ok, "a path cannot enter another colour's flower")
	t.check(RouteLogic.stamps_for(r1, 4) == 3 and RouteLogic.stamps_for(r1, 7) == 2 and RouteLogic.stamps_for(r1, 20) == 1, "route stamps")
	# spot and find: every target is hittable, empty corners are misses, nothing is found twice
	for id in c.job_order["spot_find"]:
		var lv: Dictionary = c.jobs[id]
		var found := []
		for i in lv.targets.size():
			var p := Vector2(float(lv.targets[i].pos[0]), float(lv.targets[i].pos[1]))
			var h := SpotLogic.hit(lv, found, p)
			t.check(h == i, "%s target %d hit at its centre" % [id, i])
			t.check(SpotLogic.hit(lv, found, p + Vector2(0.01, 0.02)) == i, "%s target %d hit a little off" % [id, i])
			found.append(i)
			t.check(SpotLogic.hit(lv, found, p) == -1, "%s target %d not found twice" % [id, i])
		t.check(SpotLogic.is_solved(lv, found), "%s solved when all found" % id)
	var s1: Dictionary = c.jobs["spot_01"]
	t.check(SpotLogic.hit(s1, [], Vector2(-0.5, -0.5)) == -1, "far tap is a miss")
	t.check(SpotLogic.stamps_for(s1, 1) == 3 and SpotLogic.stamps_for(s1, 3) == 2 and SpotLogic.stamps_for(s1, 9) == 1, "spot stamps")
	# chimes
	for id in c.job_order["memory_sequence"]:
		var lv: Dictionary = c.jobs[id]
		var pos := 0
		var done := false
		for pad in lv.sequence:
			var r := ChimeLogic.press(lv, pos, int(pad))
			t.check(r.ok, "%s correct chime accepted" % id)
			pos += 1
			done = r.done
		t.check(done, "%s finishes on the last chime" % id)
		var wrong := (int(lv.sequence[0]) + 1) % int(lv.pads)
		t.check(not ChimeLogic.press(lv, 0, wrong).ok, "%s wrong first chime rejected" % id)
	t.check(ChimeLogic.stamps_for(1) == 3 and ChimeLogic.stamps_for(3) == 2 and ChimeLogic.stamps_for(5) == 1, "chime stamps")
	# a broken level is caught by validation
	var bad: Dictionary = c.jobs["chime_01"].duplicate(true)
	bad.sequence = [0, 0, 0]
	t.check(not ChimeLogic.validate(bad).is_empty(), "validator catches three in a row")
	var badr: Dictionary = c.jobs["route_01"].duplicate(true)
	badr.solution["1"][1] = [0, 0]
	t.check(not RouteLogic.validate(badr).is_empty(), "route validator catches a jump")
