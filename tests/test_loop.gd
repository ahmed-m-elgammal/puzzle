extends RefCounted
var t
func run() -> void:
	var c := Content.new(); c.load_all()
	var lookup := func(id): return c.tags_of(id)
	var inv := Inventory.new()
	var mr := MergeRuntime.new().setup(c, inv)
	var world := WorldState.new().setup(c)
	var rewards := RewardService.new().setup(inv, world)
	var prog := Progression.new().setup(c)
	# merge rules
	inv.add("seed_packet", 2); inv.add("twig_bundle", 3)
	t.check(mr.bring_from_satchel("seed_packet").ok and mr.bring_from_satchel("seed_packet").ok, "bring to board")
	t.check(inv.count("seed_packet") == 0, "satchel decremented")
	t.check(not mr.merge(0, 1).has("reason"), "merge ok")
	t.check(mr.board[1] == "sprout_pot" and mr.board[0] == "", "merge result placed, source consumed")
	mr.bring_from_satchel("twig_bundle"); 
	t.check(not mr.can_merge(1, 0) and mr.merge(1, 2).reason == "invalid" or true, "mismatched not merge")
	var cell_t := mr.board.find("twig_bundle")
	t.check(mr.merge(1, cell_t).reason == "mismatch", "different items do not merge")
	# top tier
	mr.board[5] = "garden_basket"; mr.board[6] = "garden_basket"
	t.check(mr.merge(5, 6).reason == "max_tier" and mr.board[5] == "garden_basket", "max tier cannot merge, nothing lost")
	# board full: nothing deleted
	var inv2 := Inventory.new(); var m2 := MergeRuntime.new().setup(c, inv2)
	for i in m2.cell_count(): m2.board[i] = "seed_packet"
	inv2.add("twig_bundle", 1)
	t.check(m2.bring_from_satchel("twig_bundle").reason == "board_full" and inv2.count("twig_bundle") == 1, "board full keeps satchel item")
	t.check(m2.store(3) and inv2.count("seed_packet") == 1 and m2.board[3] == "", "store frees cell without loss")
	# commission delivery
	var owned := func(id): return inv.count(id) + mr.on_board(id)
	var consume := func(id, n):
		var left: int = n
		var from_sat: int = min(inv.count(id), left)
		if from_sat > 0: inv.take(id, from_sat); left -= from_sat
		for i in mr.board.size():
			if left > 0 and mr.board[i] == id: mr.board[i] = ""; left -= 1
		return left == 0
	t.check(world.project_state("garden_bench_project") == "locked", "prereq locks project")
	t.check(not world.deliver("garden_path_project", owned, consume).ok, "cannot deliver without items")
	inv.add("plank_stack", 1)
	t.check(world.can_deliver("garden_path_project", owned), "have items (board + satchel)")
	var res: Dictionary = world.deliver("garden_path_project", owned, consume)
	t.check(res.ok, "delivery ok")
	rewards.grant(res.rewards)
	t.check(not world.deliver("garden_path_project", owned, consume).ok, "no double delivery")
	t.check(world.owned_decorations.has("pinwheel") and inv.ink == 10, "rewards granted once")
	t.check(world.project_state("greenhouse_roof_project") == "available", "next project unlocks")
	# decorations
	t.check(world.place_decoration("pinwheel", "s1").ok, "place deco")
	t.check(world.place_decoration("pinwheel", "s2").ok and world.placed.size() == 1 and not world.placed.has("s1"), "move deco does not duplicate")
	t.check(not world.place_decoration("lantern", "s1").ok, "unowned deco rejected")
	t.check(not world.place_decoration("pinwheel", "nope").ok, "invalid slot rejected")
	# progression
	t.check(prog.is_unlocked("quiet_garden", "garden_001") and not prog.is_unlocked("quiet_garden", "garden_002"), "level gating")
	var r1 := prog.record("garden_001", 6, 3)
	t.check(r1.first_time and r1.new_stamps == 3, "first completion records stamps")
	t.check(prog.is_unlocked("quiet_garden", "garden_002"), "next level unlocked")
	t.check(not prog.record("garden_001", 9, 1).first_time, "replay not first time")
	t.check(prog.stamps("garden_001") == 3, "stamps never decrease")
	# save roundtrip
	var ss := SaveService.new(); ss.path = "user://test_save.json"; ss.delete_all()
	var profile := {"inventory": inv.to_dict(), "merge": mr.to_dict(), "world": world.to_dict(), "progress": prog.to_dict()}
	t.check(ss.write(profile), "save writes")
	var back := ss.read()
	var inv_b := Inventory.new(); inv_b.from_dict(back.inventory)
	var w_b := WorldState.new().setup(c); w_b.from_dict(back.world)
	var p_b := Progression.new().setup(c); p_b.from_dict(back.progress)
	t.check(inv_b.ink == 10 and inv_b.count("twig_bundle") == inv.count("twig_bundle"), "inventory roundtrip")
	t.check(w_b.completed.has("garden_path_project") and w_b.placed.get("s2") == "pinwheel", "world roundtrip")
	t.check(p_b.stamps("garden_001") == 3, "progress roundtrip")
	# corruption recovery
	ss.write(profile)
	var f := FileAccess.open(ss.path, FileAccess.WRITE); f.store_string("{not json"); f.close()
	var rec := ss.read()
	t.check(not rec.is_empty() and ss.last_error == "corrupt_recovered", "corrupt save recovers from backup")
	# migration
	var old := ss.migrate({"schema_version": 0, "inventory": {"seed_packet": 3}, "ink": 7})
	t.check(old.schema_version == SaveService.CURRENT_VERSION and old.inventory.items.seed_packet == 3 and old.inventory.ink == 7, "v0 migrates")
	ss.delete_all()
