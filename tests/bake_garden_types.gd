extends SceneTree
## Authoring helper: bakes the hand-picked starter boards for the garden's new puzzle types (Vine Trail, Seed Rows)
## into data/levels/garden_types.json. Boards come from JobGenerator with fixed seeds (verified by their solvers).
## Run: godot --headless --path . --script tests/bake_garden_types.gd
const PLAN := {
	"vine_trail": [[601, 1, "seed_packet"], [602, 2, "twig_bundle"], [603, 3, "paper_scraps"]],
	"seed_rows": [[611, 1, "paper_scraps"], [612, 2, "seed_packet"], [613, 3, "twig_bundle"]],
}
func _initialize() -> void:
	var out := {}
	for type in PLAN:
		out[type] = []
		var n := 0
		for row in PLAN[type]:
			var lv := JobGenerator.generate(type, row[0], row[1], 0)
			if lv.is_empty():
				push_error("could not bake %s seed %d" % [type, row[0]])
				quit(1)
				return
			n += 1
			lv["id"] = "%s_%02d" % [("vt" if type == "vine_trail" else "sr"), n]
			lv.erase("generated")
			lv["rewards"] = [{"type": "item", "id": row[2], "amount": 1}, {"type": "ink", "amount": 6 + 3 * n}]
			if n == 1:
				lv["hint_key"] = "hint.vine_first" if type == "vine_trail" else "hint.seed_first"
			out[type].append(lv)
	var f := FileAccess.open("res://data/levels/garden_types.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	print("baked garden starters")
	quit()
