extends RefCounted
var t
func run() -> void:
	var c := Content.new()
	c.load_all()
	t.check(Story.validate(c).is_empty(), "story validates")
	t.check(c.validate().is_empty(), "content validates with story")
	var en = Content.read_json("res://data/i18n/en.json")
	var ar = Content.read_json("res://data/i18n/ar.json")
	for lt in c.letters:
		t.check(en.has(lt.title_key) and en.has(lt.body_key) and ar.has(lt.title_key) and ar.has(lt.body_key), "letter text en+ar " + lt.id)
	for vid in c.visitors:
		var v: Dictionary = c.visitors[vid]
		t.check(en.has(v.name_key) and en.has(v.ask_key) and en.has(v.thanks_key) and ar.has(v.ask_key) and ar.has(v.thanks_key), "visitor text en+ar " + vid)
	for tl in c.talk:
		t.check(en.has(tl.key) and ar.has(tl.key), "talk line en+ar " + tl.key)
	var w := WorldState.new().setup(c)
	# letters unlock with restoration
	t.check(Story.unlocked_letters(c, w).size() == 1 and Story.unlocked_letters(c, w)[0].id == "l_welcome", "welcome letter from the start")
	w.completed["garden_path_project"] = true
	t.check(Story.unread_letters(c, w).size() == 2, "path letter unlocks")
	w.letters_read["l_welcome"] = true
	t.check(Story.unread_letters(c, w).size() == 1, "read letters leave the unread list")
	# visitors: wait for their spot, one at a time, never expire, item is consumed once
	var v0 := Story.active_visitor(c, w)
	t.check(v0.get("id", "") == "juniper", "first visitor arrives after the path")
	var inv := {"folded_note": 0}
	var owned := func(id): return inv.get(id, 0)
	var consume := func(id, n):
		if inv.get(id, 0) < n: return false
		inv[id] -= n
		return true
	var r1 := Story.give(c, w, "juniper", owned, consume)
	t.check(not r1.ok and r1.reason == "missing_item", "cannot give what you lack, and nothing changes")
	t.check(not w.visitors_done.has("juniper") and Story.active_visitor(c, w).id == "juniper", "visitor keeps waiting")
	inv["folded_note"] = 1
	t.check(not Story.give(c, w, "marlo", owned, consume).ok, "cannot help a visitor who is not waiting")
	var r2 := Story.give(c, w, "juniper", owned, consume)
	t.check(r2.ok and inv["folded_note"] == 0 and w.visitors_done.has("juniper"), "giving consumes the item once")
	t.check(not Story.give(c, w, "juniper", owned, consume).ok, "no double reward")
	t.check(Story.active_visitor(c, w).is_empty(), "next visitor waits for their own spot")
	w.completed["flower_bed_project"] = true
	t.check(Story.active_visitor(c, w).id == "marlo", "second visitor arrives after the bed")
	t.check(Story.unread_letters(c, w).any(func(l): return l.id == "l_juniper"), "visitor memory letter unlocks after helping")
	# chatter rotates without repeating until all heard
	var seen := {}
	var pool_size := 0
	for i in 12:
		seen[Story.talk_key(c, w, "pip")] = true
	pool_size = seen.size()
	t.check(pool_size >= 3, "pip has several different lines (%d)" % pool_size)
	var w2 := WorldState.new().setup(c)
	var first := Story.talk_key(c, w2, "wren")
	t.check(first == "dialog.wren.intro", "first chat is the intro")
	t.check(Story.talk_key(c, w2, "wren") != first, "second chat differs")
	# persistence
	w.visitors_done["marlo"] = true
	var w3 := WorldState.new().setup(c)
	w3.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	t.check(w3.visitors_done.has("juniper") and w3.visitors_done.has("marlo") and w3.letters_read.has("l_welcome") and w3.talk_count.get("pip", 0) == 12, "story state persists")
