extends RefCounted
var t
func run() -> void:
	var c := Content.new()
	c.load_all()
	var w := WorldState.new().setup(c)
	var deco: String = c.decorations.keys()[0]
	t.check(not w.place_free(deco, Vector2(0.5, 0.7)).ok, "free place needs ownership")
	w.owned_decorations[deco] = true
	t.check(w.place_free(deco, Vector2(0.5, 0.7)).ok, "free place on ground")
	t.check(not w.place_free(deco, Vector2(0.5, 0.2)).ok, "no placing in the sky")
	t.check(w.free_placed.has(deco), "free entry kept")
	var slot: String = c.zones.values()[0].slots[0].id
	t.check(w.place_decoration(deco, slot).ok, "slot placement works")
	t.check(not w.free_placed.has(deco), "slot placement clears free entry")
	w.place_free(deco, Vector2(0.4, 0.8))
	t.check(w.deco_slot(deco) == "", "free placement clears slot")
	t.check(WorldState.clean_name("  Mossy   Hill \n") == "Mossy Hill", "name cleaned")
	t.check(WorldState.clean_name("x".repeat(50)).length() == 20, "name capped")
	w.set_garden_name("My Patch")
	w.set_resident_name("pip", "Biscuit")
	var w2 := WorldState.new().setup(c)
	w2.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	t.check(w2.garden_name == "My Patch" and w2.names.get("pip") == "Biscuit", "names persist")
	t.check(w2.free_placed.has(deco) and abs(w2.free_placed[deco].x - 0.4) < 0.001, "free placement persists")
	w.set_resident_name("pip", "")
	t.check(not w.names.has("pip"), "empty name restores default")
