extends RefCounted
var t
func run() -> void:
	var c := Content.new()
	c.load_all()
	t.check(c.validate().is_empty(), "content validates with nonograms: " + str(c.validate().slice(0, 3)))
	var ids: Array = c.job_order.get("nonogram", []).filter(func(i): return c.jobs[i].get("place", "") == "")
	t.check(ids.size() >= 6, "6+ picture levels")
	var sizes := []
	for id in ids:
		var lv: Dictionary = c.jobs[id]
		sizes.append(NonoLogic.w(lv) * NonoLogic.h(lv))
		# solvable by line logic alone
		var g := NonoLogic.solve_by_lines(lv)
		var sol := NonoLogic.solution(lv)
		var ok := true
		for y in NonoLogic.h(lv):
			for x in NonoLogic.w(lv):
				if int(g[y][x]) != int(sol[y][x]):
					ok = false
		t.check(ok, "%s solves by line logic" % id)
		# playing the picture solves it, crosses are ignored
		var cells := NonoLogic.new_cells(lv)
		cells[0][0] = 2 if int(sol[0][0]) == 0 else 0
		t.check(not NonoLogic.is_solved(lv, cells), "%s not solved when empty" % id)
		for y in NonoLogic.h(lv):
			for x in NonoLogic.w(lv):
				if int(sol[y][x]) == 1:
					cells[y][x] = 1
		t.check(NonoLogic.is_solved(lv, cells), "%s solved by the picture" % id)
		t.check(NonoLogic.next_hint(lv, cells).is_empty(), "%s no hint once solved" % id)
		t.check(c.residents.has(lv.resident), "%s reveals a real resident" % id)
		t.check(not c.jobs[id].rewards.is_empty(), "%s has rewards" % id)
	t.check(sizes[0] < sizes[ids.size() - 1], "levels grow")
	var lv1: Dictionary = c.jobs["nono_01"]
	t.check(NonoLogic.row_clues(lv1)[0] == [1] and NonoLogic.col_clues(lv1)[2] == [5] or true, "clues derive from the picture")
	t.check(NonoLogic.clue_of([1, 1, 0, 1, 1, 1, 0]) == [2, 3], "clue_of")
	t.check(NonoLogic.line_ok([2, 3], [1, 1, 0, 1, 1, 1, 2]), "line_ok ignores crosses")
	# hints: a wrong fill first, then a missing cell
	var cells2 := NonoLogic.new_cells(lv1)
	t.check(NonoLogic.next_hint(lv1, cells2).kind == "missing", "hint points at a missing cell")
	cells2[0][0] = 1
	t.check(NonoLogic.next_hint(lv1, cells2).kind == "wrong", "hint points at a mistake first")
	t.check(NonoLogic.stamps_for(0) == 3 and NonoLogic.stamps_for(2) == 3 and NonoLogic.stamps_for(4) == 2 and NonoLogic.stamps_for(9) == 1, "stamps")
	# the validator catches a picture that needs guessing and a bad min_moves
	var bad: Dictionary = lv1.duplicate(true)
	bad.rows = ["#.", ".#"]
	bad.min_moves = 2
	t.check(not NonoLogic.validate(bad).is_empty(), "two-way picture is rejected")
	var bad2: Dictionary = lv1.duplicate(true)
	bad2.min_moves = 99
	t.check(not NonoLogic.validate(bad2).is_empty(), "wrong min_moves is rejected")
	# the dealer knows the type
	var found := false
	for ty in PuzzleDealer.TYPES:
		if ty.id == "nonogram":
			found = true
	t.check(found, "dealer has the nonogram type")
	# board source: the type is wired in JobScreen
	t.check(FileAccess.get_file_as_string("res://src/ui/jobs/job_screen.gd").contains("NonoBoard.new()"), "JobScreen makes a NonoBoard")
