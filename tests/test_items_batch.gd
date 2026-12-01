extends RefCounted
## Items batch: keepsakes, outfits, golden rares, decorations — data, rewards and discovery wiring.
var t
func run() -> void:
	var c := Content.new()
	c.load_all()
	t.check(c.validate().is_empty(), "content validates with items batch: " + str(c.validate().slice(0, 3)))
	# data presence
	t.check(c.keepsakes.size() == 8, "8 keepsakes loaded, got %d" % c.keepsakes.size())
	t.check(c.outfits.size() == 7, "7 outfits loaded, got %d" % c.outfits.size())
	var golden := []
	for iid in c.items:
		if c.items[iid].get("tags", []).has("category:golden"):
			golden.append(iid)
	t.check(golden.size() == 3, "3 golden rares, got %d" % golden.size())
	for g in golden:
		var it: Dictionary = c.items[g]
		t.check(c.chains.has(it.merge_chain_id), "%s chain exists" % g)
	# every keepsake maps to a real place
	for kid in c.keepsakes:
		t.check(c.pages.has(c.keepsakes[kid].get("place_id", "")), "keepsake %s place exists" % kid)
	# every outfit maps to a real resident
	for oid in c.outfits:
		t.check(c.residents.has(c.outfits[oid].get("resident_id", "")), "outfit %s resident exists" % oid)
	# decorations all have a category now
	for did in c.decorations:
		t.check(c.decorations[did].get("category", "") != "", "decoration %s categorized" % did)
	t.check(c.zones.size() == 1, "only the garden zone has slots (other rooms use free placement), got %d" % c.zones.size())
	# reward service: outfit grant
	var inv := Inventory.new()
	var w := WorldState.new().setup(c)
	var m := MergeRuntime.new().setup(c, inv)
	var rs := RewardService.new().setup(inv, w, m, c)
	var g1: Array = rs.grant([{"type": "outfit", "id": "outfit_pip_raincoat"}])
	t.check(g1.size() == 1, "outfit granted")
	t.check(w.owned_outfits.has("outfit_pip_raincoat"), "outfit owned in world state")
	var g2: Array = rs.grant([{"type": "outfit", "id": "outfit_pip_raincoat"}])
	t.check(g2.is_empty(), "outfit not granted twice (nothing earned is lost or doubled)")
	# reward service: golden item grant marks merge discovery
	var g3: Array = rs.grant([{"type": "item", "id": "golden_seed", "amount": 1}])
	t.check(g3.size() == 1, "golden item granted")
	t.check(inv.count("golden_seed") == 1, "golden item in satchel")
	t.check(m.discovered.has("golden_seed"), "golden item discovered for Collection")
	# plain sortable item grant does NOT touch merge discovery
	rs.grant([{"type": "item", "id": "tulip", "amount": 1}])
	t.check(not m.discovered.has("tulip"), "sortable item not marked as merge discovery")
	# keepsake grant
	rs.grant([{"type": "keepsake", "id": "market_keepsake"}])
	t.check(w.keepsakes.has("market_keepsake"), "market keepsake granted")
	# world state round trip keeps outfits
	var d := w.to_dict()
	var w2 := WorldState.new().setup(c)
	w2.from_dict(d)
	t.check(w2.owned_outfits.has("outfit_pip_raincoat"), "owned_outfits survives save/load")
	t.check(w2.keepsakes.has("market_keepsake"), "keepsake survives save/load")
	# i18n: every new name key exists in both locales
	var en: Dictionary = _read("res://data/i18n/en.json")
	var ar: Dictionary = _read("res://data/i18n/ar.json")
	var keys := []
	for kid2 in c.keepsakes: keys.append(c.keepsakes[kid2].name_key)
	for oid2 in c.outfits: keys.append(c.outfits[oid2].name_key)
	for did2 in c.decorations: keys.append(c.decorations[did2].name_key)
	for g2i in golden: keys.append(c.items[g2i].name_key)
	for k in keys:
		t.check(en.has(k) and ar.has(k), "i18n both locales: %s" % k)

func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())
