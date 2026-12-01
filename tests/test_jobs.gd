extends RefCounted
var t
func run() -> void:
	var c := Content.new(); c.load_all()
	t.check(c.validate().is_empty(), "content validates with jobs: %s" % str(c.validate()))
	t.check(c.job_order.get("water_path", []).size() >= 6, "at least 6 watering levels")
	for id in c.job_order.water_path:
		var lv: Dictionary = c.jobs[id]
		var sol := WaterLogic.solve(lv)
		t.check(not sol.is_empty(), "%s is solvable" % id)
		t.check(WaterLogic.steps(sol) == int(lv.min_steps), "%s min_steps matches solver (%d vs %d)" % [id, WaterLogic.steps(sol), int(lv.min_steps)])
		# replay the stored solution through the rules
		var p := [WaterLogic.spring(lv)]
		var ok := true
		for i in range(1, sol.size()):
			if WaterLogic.step_reason(lv, p, sol[i]) != "":
				ok = false
			p.append(sol[i])
		t.check(ok and WaterLogic.is_complete(lv, p), "%s solution obeys the rules and waters all plants" % id)
		t.check(WaterLogic.stamps_for(lv, int(lv.min_steps)) == 3, "%s shortest path earns 3 stamps" % id)
	# rules on a tiny custom level
	var lv := {"id": "x", "cols": 3, "rows": 2, "spring": [0, 0], "plants": [[2, 0]], "rocks": [[1, 0]], "min_steps": 4}
	var path := [Vector2i(0, 0)]
	t.check(WaterLogic.step_reason(lv, path, Vector2i(1, 0)) == "rock", "rock blocks")
	t.check(WaterLogic.step_reason(lv, path, Vector2i(2, 0)) == "far", "no jumping")
	path.append(Vector2i(0, 1))
	t.check(WaterLogic.step_reason(lv, path, Vector2i(0, 0)) == "loop", "no crossing itself")
	t.check(WaterLogic.hint(lv, path).kind == "next", "hint points forward on a solvable path")
	var dead := {"id": "d", "cols": 3, "rows": 2, "spring": [0, 0], "plants": [[2, 0]], "rocks": [[1, 0]], "min_steps": 4}
	var dp := [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]
	t.check(WaterLogic.hint(dead, dp).kind == "next", "path still finishes from (2,1)")
	var lv2 := {"id": "d2", "cols": 3, "rows": 3, "spring": [0, 0], "plants": [[2, 2]], "rocks": [[1, 0], [0, 1], [1, 1], [1, 2]], "min_steps": 0}
	t.check(WaterLogic.solve(lv2).is_empty(), "walled-in level has no solution")
	var h := WaterLogic.hint({"id": "d3", "cols": 4, "rows": 3, "spring": [0, 0], "plants": [[3, 0], [0, 2]], "rocks": [], "min_steps": 8}, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(3, 1), Vector2i(2, 1), Vector2i(1, 1), Vector2i(1, 2)])
	t.check(h.kind == "next", "a long detour can still be finished")
	# economy: a job pays once, then only new stamps
	var inv := Inventory.new()
	var world := WorldState.new().setup(c)
	var rewards := RewardService.new().setup(inv, world)
	var prog := Progression.new().setup(c)
	var before: int = inv.count("seed_packet")
	var rec := prog.record("water_01", 6, 3)
	if rec.first_time:
		rewards.grant(c.jobs["water_01"].rewards)
	t.check(inv.count("seed_packet") == before + 1, "first water completion grants seeds")
	rec = prog.record("water_01", 6, 3)
	t.check(not rec.first_time and rec.new_stamps == 0, "replay is not a first time and adds no stamps")
	t.check(prog.job_unlocked("water_02") and not prog.job_unlocked("water_03"), "jobs unlock in order")
	t.check(prog.next_job("water_path") == "water_02", "next_job finds the first unfinished level")
	# --- tool repair ---
	t.check(c.job_order.get("tool_repair", []).size() >= 6, "at least 6 tool repair levels")
	for id in c.job_order.tool_repair:
		var tl: Dictionary = c.jobs[id]
		var sol := ToolLogic.solve(tl, tl.state)
		t.check(sol.size() == int(tl.min_moves), "%s optimal solution length matches (%d vs %d)" % [id, sol.size(), int(tl.min_moves)])
		var st: Array = []
		for v in tl.state:
			st.append(int(v))
		var legal := true
		for idx in sol:
			var nx := ToolLogic.apply(tl, st, idx)
			if nx.is_empty():
				legal = false
				break
			st = nx
		t.check(legal and ToolLogic.is_solved(tl, st), "%s solution slides legally to the finished tool" % id)
	var tiny := {"id": "t", "cols": 2, "rows": 2, "state": [1, 2, 0, 3], "min_moves": 1}
	t.check(ToolLogic.apply(tiny, tiny.state, 1).is_empty(), "a piece not next to the gap cannot slide")
	t.check(ToolLogic.solve(tiny, tiny.state) == [3], "one slide finishes the tiny tool")
	t.check(ToolLogic.stamps_for(tiny, 1) == 3 and ToolLogic.stamps_for(tiny, 12) == 1, "tool stamps scale with slides")
	# --- pattern planting ---
	t.check(c.job_order.get("pattern_plant", []).size() >= 6, "at least 6 pattern levels")
	for id in c.job_order.pattern_plant:
		var pl: Dictionary = c.jobs[id]
		var tg := PlantLogic.target(pl)
		t.check(not PlantLogic.is_solved(pl, PlantLogic.blank_bed(pl)), "%s is not solved when empty" % id)
		if pl.rule != "copy":
			t.check(tg != PlantLogic.sketch(pl), "%s transformed target differs from the sketch" % id)
		# plant the target cell by cell using hints only: every hint must move toward the target
		var bed := PlantLogic.blank_bed(pl)
		var n := 0
		while not PlantLogic.is_solved(pl, bed) and n < 40:
			var hh := PlantLogic.hint(pl, bed)
			bed = PlantLogic.plant(bed, hh.cell, hh.kind) if not hh.clear else PlantLogic.plant(bed, hh.cell, bed[hh.cell])
			n += 1
		t.check(PlantLogic.is_solved(pl, bed) and n == int(pl.min_moves), "%s hints alone finish in exactly min_moves (%d vs %d)" % [id, n, int(pl.min_moves)])
	var sq := {"id": "s", "cols": 2, "rows": 2, "types": 2, "rule": "rotate", "sketch": [1, 2, 0, 0], "min_moves": 2}
	t.check(PlantLogic.target(sq) == [0, 1, 0, 2], "rotate turns the sketch a quarter turn clockwise")
	var mr := {"id": "m", "cols": 3, "rows": 1, "types": 2, "rule": "mirror", "sketch": [1, 0, 2], "min_moves": 2}
	t.check(PlantLogic.target(mr) == [2, 0, 1], "mirror flips left to right")
	t.check(PlantLogic.plant([1, 0], 0, 1) == [0, 0], "planting the same flower again clears the square")
	t.check(PlantLogic.hint(mr, [2, 1, 1]).clear == true or PlantLogic.hint(mr, [2, 1, 1]).cell == 1, "hint finds the stray flower")
	# --- tools gate the new garden spots ---
	var tool_given := {}
	for id in c.job_order.tool_repair:
		for rw in c.jobs[id].rewards:
			if rw.type == "item":
				tool_given[rw.id] = true
	for pid in ["flower_bed_project", "herb_patch_project", "hedge_project"]:
		for rq in c.projects[pid].requirements:
			var base_ok: bool = tool_given.has(rq.item_id) or c.item(rq.item_id).get("category", "") == "crafted" or rq.item_id in ["twig_bundle", "sprout_pot"]
			t.check(base_ok, "%s requirement %s can be earned" % [pid, rq.item_id])
