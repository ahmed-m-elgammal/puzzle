extends RefCounted
var t
func run() -> void:
	var c := Content.new()
	c.load_all()
	var lookup := func(id): return c.tags_of(id)
	var solver := PuzzleSolver.new()
	for lid in c.level_order["quiet_garden"]:
		var rt := PuzzleRuntime.new().setup(c.levels[lid], lookup)
		var sol := solver.solve(rt)
		t.check(solver.last_solved and not sol.is_empty(), "%s solvable" % lid)
		var st: Dictionary = c.levels[lid].stamps
		t.check(sol.size() <= int(st.three), "%s optimal %d fits 3-stamp target %d" % [lid, sol.size(), st.three])
		# replay solution on a fresh runtime
		var r2 := PuzzleRuntime.new().setup(c.levels[lid], lookup)
		var done_count := 0
		for mv in sol:
			var res: Dictionary = r2.to_tray(mv.obj) if mv.to == "@tray" else r2.place(mv.obj, mv.to)
			t.check(res.ok, "%s solution move valid" % lid)
			if res.get("completed_now", false):
				done_count += 1
		t.check(r2.completed and done_count == 1, "%s completes exactly once" % lid)
	# rules
	var rt := PuzzleRuntime.new().setup(c.levels["garden_001"], lookup)
	var tulip := ""
	for oid in rt.objects:
		if rt.objects[oid] == "tulip":
			tulip = oid
	t.check(not rt.place(tulip, "tools").ok, "wrong container rejected")
	t.check(rt.moves == 0, "invalid move costs nothing")
	t.check(rt.place(tulip, "plants").ok, "right container accepted")
	t.check(rt.moves == 1, "move counted")
	t.check(rt.undo() and rt.moves == 0 and rt.remaining_count() == 6, "undo restores exact state")
	rt.place(tulip, "plants")
	rt.restart()
	t.check(rt.moves == 0 and rt.remaining_count() == 6, "restart resets")
	# stack: covered object cannot move
	var s6 := PuzzleRuntime.new().setup(c.levels["garden_006"], lookup)
	var covered := ""
	for p in s6.piles:
		if p.size() > 1:
			covered = p[0]
	t.check(not s6.check_place(covered, "plants").ok and s6.check_place(covered, "plants").reason == "not_exposed", "covered object not movable")
	# lock + tray
	var l9 := PuzzleRuntime.new().setup(c.levels["garden_009"], lookup)
	t.check(l9.is_locked("keepsakes"), "container starts locked")
	# capacity
	var l1 := PuzzleRuntime.new().setup(c.levels["garden_001"], lookup)
	var plants := []
	for oid in l1.objects:
		if "category:plant" in c.tags_of(l1.objects[oid]):
			plants.append(oid)
	l1.place(plants[0], "plants"); l1.place(plants[1], "plants")
	t.check(l1.check_place(plants[0], "plants").reason != "", "full/ placed object cannot place twice")
	# snapshot roundtrip
	var snap := l1.snapshot()
	var l1b := PuzzleRuntime.new().setup(c.levels["garden_001"], lookup)
	l1b.load_snapshot(snap)
	t.check(l1b.state_key() == l1.state_key(), "snapshot roundtrip")
	t.check(l1b.load_snapshot(l1.snapshot()), "a snapshot that fits is accepted")
	# A save written before a content change: a container or a pile the level no longer has must not come back
	# half-restored, because the runtime indexes placed[cid] directly.
	var stale := l1.snapshot()
	stale["placed"]["no_such_container"] = []
	var l1c := PuzzleRuntime.new().setup(c.levels["garden_001"], lookup)
	t.check(not l1c.load_snapshot(stale), "snapshot naming an unknown container is refused")
	t.check(l1c.moves == 0 and l1c.placed.size() == l1c.container_order.size(), "a refused snapshot leaves the board fresh")
	var dropped := l1.snapshot()
	dropped["piles"].pop_back()
	t.check(not l1c.load_snapshot(dropped), "snapshot with the wrong number of piles is refused")
	# Undo survives a resume: the saved state carries the last few steps, so the button is not disabled on a board
	# that clearly still has a move to take back.
	var saved := l1.save_state()
	t.check((saved.get("history", []) as Array).size() == 2, "the saved state carries the undo steps")
	var l1e := PuzzleRuntime.new().setup(c.levels["garden_001"], lookup)
	t.check(l1e.load_snapshot(saved), "a saved state with history restores")
	t.check(l1e.can_undo(), "undo is available after a resume")
	var before_moves := l1e.moves
	t.check(l1e.undo() and l1e.moves == before_moves - 1, "undo after a resume takes the move back")
	var duped := l1.snapshot()
	duped["tray"].append(duped["tray"][0] if not duped["tray"].is_empty() else "garden_spade")
	t.check(not l1c.load_snapshot(duped), "snapshot with an object in two places at once is refused")
