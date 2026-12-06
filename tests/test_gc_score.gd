extends RefCounted
## The endless-sorting leaderboard score.
## Spec: docs/game-center-notifications-plan.md §5.1 (formula, zero for hints/undos/restarts, bounds).
##
## score = round( (objects * 100 + difficulty * 50) * (min_moves / moves) ), and 0 for any run that
## used a hint, an undo or a restart, for a level that was not generated, or for an impossible move
## count. Range 450..1400.
var t
const U := preload("res://tests/gc_util.gd")

const OBJ_IDS := ["seed_packet", "twig_bundle", "paper_scraps", "plank_stack"]

func run() -> void:
	print("SUITE test_gc_score")
	var c := Content.new()
	c.load_all()
	var fn := _find_score_fn()
	if fn.is_empty():
		t.check(false, "a clean-run score function exists (plan §5.1): searched src/core for a script computing min_moves/moves; methods found in src/core/meta: see report")
		return
	print("  score fn: ", fn.path, "::", fn.name, " (", fn.variant, ")")

	# ---------- the formula ----------
	t.check(_score(fn, _level(4, 1, 10), 10, {}) == 450, "a clean 4-object difficulty-1 run scores 450: got %d" % _score(fn, _level(4, 1, 10), 10, {}))
	t.check(_score(fn, _level(12, 4, 10), 10, {}) == 1400, "a clean 12-object difficulty-4 run scores 1400: got %d" % _score(fn, _level(12, 4, 10), 10, {}))
	t.check(_score(fn, _level(4, 1, 10), 20, {}) == 225, "the same run at twice the optimum scores half: got %d" % _score(fn, _level(4, 1, 10), 20, {}))
	t.check(_score(fn, _level(9, 2, 8), 10, {}) == int(round(float(9 * 100 + 2 * 50) * 8.0 / 10.0)), "the score is the plan's arithmetic, rounded: got %d" % _score(fn, _level(9, 2, 8), 10, {}))

	# ---------- anything but a clean run scores zero ----------
	t.check(_score(fn, _level(4, 1, 10), 10, {"hints": 1}) == 0, "a run with one hint scores 0")
	t.check(_score(fn, _level(4, 1, 10), 10, {"undos": 1}) == 0, "a run with one undo scores 0 (the undo exploit, plan §5.1)")
	t.check(_score(fn, _level(4, 1, 10), 10, {"restarts": 1}) == 0, "a run with one restart scores 0")
	t.check(_score(fn, _level(4, 1, 10), 10, {"hints": 0, "undos": 0, "restarts": 0}) == 450, "a run with zero of each still scores")
	t.check(_score(fn, _level(4, 1, 10), 10, {"rejects": 9}) == 450, "rejected drops do not zero a clean run")

	# ---------- sanity checks from §5.2 ----------
	var not_gen := _level(4, 1, 10)
	not_gen["generated"] = false
	t.check(_score(fn, not_gen, 10, {}) == 0, "a hand-made level is never submitted (plan §5.1: only generated sorts count)")
	var no_min := _level(4, 1, 10)
	no_min["min_moves"] = 0
	t.check(_score(fn, no_min, 10, {}) == 0, "a level without a solver optimum scores 0 (min_moves > 0 sanity check)")
	t.check(_score(fn, _level(4, 1, 10), 5, {}) == 0, "a move count below the solver optimum scores 0 (moves >= min_moves sanity check)")

	# ---------- bounds and shape ----------
	var worst := 999999
	var best := -999999
	for objs in [4, 6, 8, 9, 12]:
		for diff in [1, 2, 3, 4]:
			for moves in [10, 11, 15, 40]:
				var s: int = _score(fn, _level(objs, diff, 10), moves, {})
				worst = min(worst, s)
				best = max(best, s)
				if s < 0 or s > 1400:
					t.check(false, "score %d for objects=%d difficulty=%d moves=%d is inside 0..1400" % [s, objs, diff, moves])
	t.check(worst >= 0 and best <= 1400, "every score stays inside 0..1400 (plan §5.1): saw %d..%d" % [worst, best])
	t.check(_score(fn, _level(12, 4, 10), 11, {}) <= _score(fn, _level(12, 4, 10), 10, {}), "more moves never raises the score")
	t.check(_score(fn, _level(4, 1, 10), 10, {}) == _score(fn, _level(4, 1, 10), 10, {}), "the score is deterministic")

	# ---------- the generator really produces levels inside the claimed bounds ----------
	var obj_counts := {}
	var bad_gen := 0
	for seed_v in range(1, 13):
		for diff in [1, 2, 3, 4]:
			var lvl: Dictionary = LevelGenerator.generate(c, seed_v, diff)
			if lvl.is_empty():
				bad_gen += 1
				continue
			var n: int = lvl.objects.size()
			obj_counts[n] = true
			if n < 4 or n > 12:
				t.check(false, "generated level objects=%d is inside 4..12 (plan §5.1 bounds)" % n)
			if int(lvl.get("min_moves", 0)) <= 0:
				t.check(false, "generated level has a solver optimum (min_moves > 0)")
			var perfect: int = _score(fn, lvl, int(lvl.get("min_moves", 1)), {})
			var base: int = n * 100 + int(lvl.get("difficulty", 1)) * 50
			if perfect != base:
				t.check(false, "a perfect generated run scores its base %d, got %d" % [base, perfect])
	t.check(bad_gen == 0, "the generator returns a level for every seed 1..12 at every difficulty (%d failed)" % bad_gen)
	t.check(obj_counts.keys().size() >= 3, "generated levels really do vary in size: saw %s" % str(obj_counts.keys()))

# --------------------------------------------------------------------------------------------------

func _level(objects: int, difficulty: int, min_moves: int) -> Dictionary:
	var objs: Array = []
	for i in objects:
		objs.append({"instance_id": "o%02d" % (i + 1), "item_id": OBJ_IDS[i % OBJ_IDS.size()]})
	return {"id": "gen_test", "type": "basic_sort", "generated": true, "difficulty": difficulty,
		"min_moves": min_moves, "objects": objs, "containers": [{"id": "c0", "capacity": objects}],
		"trays": 0, "tray": 0, "piles": [objs.map(func(o): return o.instance_id)], "rewards": []}

## {path, name, variant} for the first method that reproduces the plan's formula on a known input.
func _find_score_fn() -> Dictionary:
	var files := U.find_files([
		"res://src/core/meta/leaderboard.gd", "res://src/core/meta/score.gd", "res://src/core/meta/scores.gd",
		"res://src/core/meta/leaderboard_score.gd", "res://src/core/meta/achievements.gd",
	], ["min_moves", "difficulty"], "res://src/core")
	var variants := [
		["level", "moves", "stats"],
		["level", "moves", "hints", "undos", "restarts"],
		["objects", "difficulty", "min_moves", "moves", "stats"],
		["objects", "difficulty", "min_moves", "moves", "hints", "undos", "restarts"],
		["level", "moves"],
	]
	for path in files:
		var s := U.script_at(path)
		if s == null:
			continue
		var o = U.make(s)
		if o == null:
			continue
		for m in U.methods(s):
			var mn := str(m.name).to_lower()
			if not (mn.contains("score") or (mn == "compute" and path.to_lower().contains("score"))):
				continue
			for v in variants:
				if int(m.args) != v.size():
					continue
				var cand := {"path": path, "name": m.name, "variant": v, "obj": o}
				if _score(cand, _level(4, 1, 10), 10, {}) == 450 and _score(cand, _level(12, 4, 10), 10, {}) == 1400:
					if v.has("hints") and _score(cand, _level(4, 1, 10), 10, {"hints": 1}) != 0:
						continue
					return cand
	return {}

func _score(fn: Dictionary, level: Dictionary, moves: int, stats: Dictionary) -> int:
	var hints := int(stats.get("hints", 0))
	var undos := int(stats.get("undos", 0))
	var restarts := int(stats.get("restarts", 0))
	var clean: bool = hints + undos + restarts == 0
	var objs: int = level.objects.size()
	var args: Array = []
	for kind in fn.variant:
		match str(kind):
			"level": args.append(level)
			"moves": args.append(moves)
			"stats": args.append({"hints": hints, "undos": undos, "restarts": restarts, "rejects": int(stats.get("rejects", 0))})
			"hints": args.append(hints)
			"undos": args.append(undos)
			"restarts": args.append(restarts)
			"objects": args.append(objs)
			"difficulty": args.append(int(level.get("difficulty", 1)))
			"min_moves": args.append(int(level.get("min_moves", 0)))
			"clean": args.append(clean)
			_: args.append(null)
	var out = fn.obj.callv(fn.name, args)
	return int(out) if typeof(out) in [TYPE_INT, TYPE_FLOAT] else -1
