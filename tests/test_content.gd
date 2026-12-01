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
	t.check(c.chains.size() >= 3, "3 merge chains")
	t.check(c.projects.size() == 15, "15 projects (6 garden + 4 bookshop + 5 market)")
	t.check(c.next_tier_item("seed_packet") == "sprout_pot", "next tier seeds")
	t.check(c.next_tier_item("garden_basket") == "", "top tier has no next")
