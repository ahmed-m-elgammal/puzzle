extends RefCounted
## The endless-sorting leaderboard score: bounded, integer, and zero for anything that does not count.
var t

func _level(objects: int, difficulty: int, min_moves: int) -> Dictionary:
	var objs := []
	for i in objects:
		objs.append({"instance_id": "o%02d" % i, "item_id": "seed_packet"})
	return {"id": "gen_1", "generated": true, "difficulty": difficulty, "min_moves": min_moves, "objects": objs}

func run() -> void:
	var lvl := _level(5, 2, 4)
	t.check(SortScore.base(5, 2) == 600, "base is objects * 100 + difficulty * 50")
	t.check(SortScore.compute(lvl, 4) == 600, "an optimal clean run scores the full base")
	t.check(SortScore.compute(lvl, 8) == 300, "twice the moves halves the score")
	t.check(SortScore.compute(lvl, 5) == 480, "one extra move costs a fifth")
	t.check(SortScore.compute(lvl, 4, {"hints": 1}) == 0, "a hint scores nothing")
	t.check(SortScore.compute(lvl, 4, {"undos": 1}) == 0, "an undo scores nothing")
	t.check(SortScore.compute(lvl, 4, {"restarts": 1}) == 0, "a restart scores nothing")
	t.check(SortScore.compute(lvl, 3) == 0, "fewer moves than the solver's optimum is rejected")
	t.check(SortScore.compute(lvl, 4, {"rejects": 9}) == 600, "rejected taps are not cheating")
	# only generated sorting puzzles count
	var handmade := _level(5, 2, 4)
	handmade["generated"] = false
	t.check(SortScore.compute(handmade, 4) == 0, "hand-made levels never score")
	var no_optimum := _level(5, 2, 0)
	t.check(SortScore.compute(no_optimum, 4) == 0, "a level with no solver optimum never scores")
	# bounds
	var hard := _level(8, 4, 8)
	t.check(SortScore.compute(hard, 8) == 1000, "eight objects at difficulty 4 is a thousand")
	t.check(SortScore.compute(hard, 8) <= SortScore.base(8, 4), "a score never exceeds the base")
	var odd := _level(4, 9, 3)
	t.check(SortScore.compute(odd, 3) <= SortScore.base(4, SortScore.MAX_DIFFICULTY), "difficulty is clamped to 4")
	var many := _level(SortScore.MAX_OBJECTS + 1, 2, 4)
	t.check(SortScore.compute(many, 4) == 0, "an impossible object count scores nothing")
	t.check(SortScore.compute(lvl, 400) >= 1, "a very slow clean run still scores at least 1")
