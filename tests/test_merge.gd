extends RefCounted
var t
func run() -> void:
	var c := Content.new()
	c.load_all()
	t.check(c.validate().is_empty(), "content validates with merge basket: " + str(c.validate().slice(0, 3)))
	var ids: Array = c.job_order.get("merge_board", []).filter(func(i): return c.jobs[i].get("place", "") == "")
	t.check(ids.size() >= 6, "6+ merge levels")
	var prev_q := 0
	for id in ids:
		var lv: Dictionary = c.jobs[id]
		t.check(MergeLogic.new_board(lv).size() == MergeLogic.cell_count(lv), "%s board fits the grid" % id)
		t.check(MergeLogic.simulate(lv), "%s solves by greedy play" % id)
		# play it: deal and merge greedily until solved
		var board := MergeLogic.new_board(lv)
		var dealt := 0
		var steps := 0
		while not MergeLogic.is_solved(lv, board) and steps < 400:
			steps += 1
			var pair := MergeLogic.find_pair(lv, board)
			if not pair.is_empty():
				t.check(MergeLogic.merge(lv, board, pair[0], pair[1]) != "", "%s merge works" % id)
			else:
				t.check(MergeLogic.deal(lv, board, dealt) >= 0, "%s deal works" % id)
				dealt += 1
		t.check(MergeLogic.is_solved(lv, board), "%s reaches its goals" % id)
		t.check(MergeLogic.next_hint(lv, board, dealt).kind == "done", "%s no hint once solved" % id)
		prev_q = max(prev_q, lv.queue.size())
	t.check(c.jobs[ids[0]].queue.size() < c.jobs[ids[ids.size() - 1]].queue.size(), "levels grow")
	var lv1: Dictionary = c.jobs["merge_01"]
	# rules: mismatch, max tier, move only to empty
	var b := MergeLogic.new_board(lv1)
	MergeLogic.deal(lv1, b, 0)
	MergeLogic.deal(lv1, b, 1)
	t.check(MergeLogic.can_merge(lv1, b, 0, 1), "two seeds can merge")
	var made := MergeLogic.merge(lv1, b, 0, 1)
	t.check(made == "sprout_pot", "two seeds make a sprout")
	t.check(b.count("") == MergeLogic.cell_count(lv1) - 1, "merge frees a cell")
	b[0] = "garden_basket"
	b[2] = "garden_basket"
	t.check(not MergeLogic.can_merge(lv1, b, 0, 2), "max tier pieces cannot merge")
	b[2] = "seed_packet"
	t.check(not MergeLogic.can_merge(lv1, b, 0, 2), "different pieces cannot merge")
	t.check(not MergeLogic.move(b, 0, 2), "cannot move onto a piece")
	t.check(MergeLogic.move(b, 0, 3) and b[3] == "garden_basket", "move to an empty cell")
	# nothing is ever lost: a full board refuses the deal and keeps the piece
	var full := MergeLogic.new_board(lv1)
	for i in full.size():
		full[i] = "garden_basket"
	t.check(MergeLogic.deal(lv1, full, 0) == -1, "full board refuses the basket")
	t.check(MergeLogic.peek(lv1, 0) == "seed_packet", "the piece waits in the basket")
	# hints: deal when empty, pair when a merge exists
	var b2 := MergeLogic.new_board(lv1)
	t.check(MergeLogic.next_hint(lv1, b2, 0).kind == "deal", "first hint is the basket")
	MergeLogic.deal(lv1, b2, 0)
	MergeLogic.deal(lv1, b2, 1)
	t.check(MergeLogic.next_hint(lv1, b2, 2).kind == "pair", "then a pair glows")
	t.check(MergeLogic.stamps_for(0) == 3 and MergeLogic.stamps_for(3) == 3 and MergeLogic.stamps_for(8) == 2 and MergeLogic.stamps_for(20) == 1, "stamps")
	# the validator catches unreachable goals and junk pieces
	var bad: Dictionary = lv1.duplicate(true)
	bad.queue = ["seed_packet", "seed_packet"]
	t.check(not MergeLogic.validate(bad).is_empty(), "not enough pieces is rejected")
	var bad2: Dictionary = lv1.duplicate(true)
	bad2.queue = ["seed_packet", "seed_packet", "seed_packet", "seed_packet", "tulip"]
	t.check(not MergeLogic.validate(bad2).is_empty(), "a piece in no chain is rejected")
	var bad3: Dictionary = lv1.duplicate(true)
	bad3.goals = {"garden_bench": 1}
	t.check(not MergeLogic.validate(bad3).is_empty(), "a goal the basket cannot grow is rejected")
	var found := false
	for ty in PuzzleDealer.TYPES:
		if ty.id == "merge_board":
			found = true
	t.check(found, "dealer has the merge basket type")
	t.check(FileAccess.get_file_as_string("res://src/ui/jobs/job_screen.gd").contains("MergeBoard.new()"), "JobScreen makes a MergeBoard")
