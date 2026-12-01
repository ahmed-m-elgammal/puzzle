class_name Story
extends RefCounted
## Story rules: letters and memories that unlock as the garden is restored, visitors with open-ended requests
## (no deadline, nothing is ever lost), and rotating resident chatter that grows with progress.

static func letter_unlocked(content: Content, world: WorldState, lt: Dictionary) -> bool:
	if lt.get("after_visitor", "") != "":
		return world.visitors_done.has(lt.after_visitor)
	var a: String = lt.get("after", "")
	return a == "" or world.completed.has(a)

static func unlocked_letters(content: Content, world: WorldState) -> Array:
	var out := []
	for lt in content.letters:
		if letter_unlocked(content, world, lt):
			out.append(lt)
	return out

static func unread_letters(content: Content, world: WorldState) -> Array:
	var out := []
	for lt in unlocked_letters(content, world):
		if not world.letters_read.has(lt.id):
			out.append(lt)
	return out

## The visitor currently waiting, or {}. One at a time, in order, never expiring.
static func active_visitor(content: Content, world: WorldState, place: String = "quiet_garden") -> Dictionary:
	for vid in content.visitor_order:
		var v: Dictionary = content.visitors[vid]
		if str(v.get("place", "quiet_garden")) != place:
			continue          # each place has its own visitor queue
		if world.visitors_done.has(vid):
			continue
		if v.after == "" or world.completed.has(v.after):
			return v
		return {}
	return {}

## Hands over the requested item. {ok, reason, rewards}. Reasons: not_waiting, missing_item.
static func give(content: Content, world: WorldState, vid: String, owned: Callable, consume: Callable) -> Dictionary:
	var v := active_visitor(content, world, str(content.visitors.get(vid, {}).get("place", "quiet_garden")))
	if v.is_empty() or v.id != vid:
		return {"ok": false, "reason": "not_waiting", "rewards": []}
	if owned.call(v.wants.item_id) < int(v.wants.amount):
		return {"ok": false, "reason": "missing_item", "rewards": []}
	if not consume.call(v.wants.item_id, int(v.wants.amount)):
		return {"ok": false, "reason": "missing_item", "rewards": []}
	world.visitors_done[vid] = true
	return {"ok": true, "reason": "", "rewards": v.rewards}

## Chatter for a resident: the line for their latest restored spot (or the intro), plus every talk line unlocked so far,
## rotating so the same line is not repeated until all have been heard.
static func talk_key(content: Content, world: WorldState, rid: String) -> String:
	var r: Dictionary = content.residents[rid]
	var base: String = r.lines[0]
	for pid in r.reacts_to:
		if world.completed.has(pid):
			base = content.projects[pid].reaction_key
	var pool := [base]
	for tl in content.talk:
		if tl.resident == rid and int(tl.needs) <= world.completed.size():
			pool.append(tl.key)
	var n: int = int(world.talk_count.get(rid, 0))
	world.talk_count[rid] = n + 1
	return pool[n % pool.size()]

static func validate(content: Content) -> Array:
	var errs := []
	var ids := {}
	for lt in content.letters:
		if ids.has(lt.id):
			errs.append("duplicate letter %s" % lt.id)
		ids[lt.id] = true
		var a: String = lt.get("after", "")
		if a != "" and not content.projects.has(a):
			errs.append("letter %s unlocks after missing project %s" % [lt.id, a])
		var av: String = lt.get("after_visitor", "")
		if av != "" and not content.visitors.has(av):
			errs.append("letter %s unlocks after missing visitor %s" % [lt.id, av])
	for vid in content.visitors:
		var v: Dictionary = content.visitors[vid]
		if v.after != "" and not content.projects.has(v.after):
			errs.append("visitor %s appears after missing project %s" % [vid, v.after])
		if not content.items.has(v.wants.item_id):
			errs.append("visitor %s wants missing item %s" % [vid, v.wants.item_id])
		for rw in v.rewards:
			if rw.type == "decoration" and not content.decorations.has(rw.id):
				errs.append("visitor %s rewards missing decoration %s" % [vid, rw.id])
			if rw.type == "item" and not content.items.has(rw.id):
				errs.append("visitor %s rewards missing item %s" % [vid, rw.id])
	for tl in content.talk:
		if not content.residents.has(tl.resident):
			errs.append("talk line %s is for missing resident %s" % [tl.key, tl.resident])
	return errs
