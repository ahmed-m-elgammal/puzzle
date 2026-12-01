class_name SpotLogic
extends RefCounted
## Rules for "Spot and find". A cluttered garden scene in 0..1 coordinates holds level.targets. Tap each one.
## A tap counts as a hit when it lands within HIT_RADIUS (in scene heights) of an unfound target. Misses cost nothing but stamps.

const HIT_RADIUS := 0.105   # fraction of scene height; generous for fingers
const SIZE := 0.17          # drawn target size, fraction of scene height

## Index of the unfound target hit by a tap at p (0..1 scene space; x is scaled by aspect), or -1.
static func hit(level: Dictionary, found: Array, p: Vector2) -> int:
	var asp := float(level.aspect)
	var best := -1
	var bd := 1e9
	for i in level.targets.size():
		if found.has(i):
			continue
		var t: Array = level.targets[i].pos
		var d := Vector2((p.x - float(t[0])) * asp, p.y - float(t[1])).length()
		if d <= HIT_RADIUS and d < bd:
			best = i
			bd = d
	return best

static func is_solved(level: Dictionary, found: Array) -> bool:
	return found.size() == level.targets.size()

## Next unfound target for a hint, in list order. -1 when solved.
static func next_target(level: Dictionary, found: Array) -> int:
	for i in level.targets.size():
		if not found.has(i):
			return i
	return -1

## 3 stamps with at most one miss, 2 with up to four, otherwise 1.
static func stamps_for(level: Dictionary, misses: int) -> int:
	if misses <= 1:
		return 3
	if misses <= 4:
		return 2
	return 1

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	var asp := float(level.aspect)
	var shapes := {}
	for c in level.clutter:
		shapes[c.shape] = true
	var seen := {}
	for i in level.targets.size():
		var t: Dictionary = level.targets[i]
		if shapes.has(t.shape):
			errs.append("%s target %s looks like clutter" % [id, t.shape])
		if seen.has(t.shape):
			errs.append("%s duplicate target %s" % [id, t.shape])
		seen[t.shape] = true
		if float(t.pos[0]) < 0.0 or float(t.pos[0]) > 1.0 or float(t.pos[1]) < 0.0 or float(t.pos[1]) > 1.0:
			errs.append("%s target %s is off the scene" % [id, t.shape])
		for j in range(i + 1, level.targets.size()):
			var u: Array = level.targets[j].pos
			if Vector2((float(t.pos[0]) - float(u[0])) * asp, float(t.pos[1]) - float(u[1])).length() < HIT_RADIUS * 2.2:
				errs.append("%s targets %d and %d are too close to tell apart by touch" % [id, i, j])
		for c in level.clutter:
			if Vector2((float(t.pos[0]) - float(c.pos[0])) * asp, float(t.pos[1]) - float(c.pos[1])).length() < 0.05:
				errs.append("%s clutter sits on target %s" % [id, t.shape])
	if int(level.min_moves) != level.targets.size():
		errs.append("%s min_moves must equal the number of targets" % id)
	return errs
