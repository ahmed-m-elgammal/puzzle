extends RefCounted
var t
func run() -> void:
	var c := Content.new()
	c.load_all()
	var errs := c.validate()
	for e in errs:
		print("  content error: ", e)
	t.check(errs.is_empty(), "content validates")
	t.check(c.levels.size() == 10, "10 levels")
	# Two flex reward rows must never be swapped to the same item: the results card showed "x2 Seed packet" twice
	# and the reward that had been listed in its place was gone.
	var rng := RandomNumberGenerator.new()
	var rws := [{"type": "item", "id": "seed_packet", "amount": 2, "flex": true},
		{"type": "item", "id": "seed_packet", "amount": 1, "flex": true},
		{"type": "item", "id": "seed_packet", "amount": 1, "flex": true}]
	var w := {}
	for b in NeedDrops.base_items(c):
		w[b] = 1.0
	for seed in 40:
		rng.seed = seed
		var out := NeedDrops.apply(w, rws, rng)
		var ids := {}
		var dup := false
		for r in out:
			if ids.has(str(r.id)):
				dup = true
			ids[str(r.id)] = true
		t.check(not dup, "flex reward rows are all different (seed %d)" % seed)
		t.check(out.size() == rws.size(), "every reward row survives the flex substitution")
	t.check(c.chains.size() >= 3, "3 merge chains")
	t.check(c.projects.size() == 15, "15 projects (6 garden + 4 bookshop + 5 market)")
	t.check(c.next_tier_item("seed_packet") == "sprout_pot", "next tier seeds")
	t.check(c.next_tier_item("garden_basket") == "", "top tier has no next")
