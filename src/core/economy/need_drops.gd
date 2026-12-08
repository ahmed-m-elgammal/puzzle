class_name NeedDrops
extends RefCounted
## Need-aware reward drops. Picks a tier-1 base item, leaning toward what the player's open
## commissions still lack. Never invents currency, never removes anything, and keeps a floor
## weight on every base item so drops stay varied.

const FLOOR := 1.0
const PER_UNIT := 0.75
const CAP := 4.0

static func base_items(content: Content) -> Array:
	var out := []
	for cid in content.chains:
		var tiers: Array = content.chains[cid].tiers
		out.append(tiers[0].item_id)
	return out

## Tier-1 units needed to make `item_id` (2 per tier step).
static func base_units(content: Content, item_id: String) -> Dictionary:
	var it := content.item(item_id)
	if it.get("kind", "") != "merge":
		return {}
	var chain: Dictionary = content.chains.get(it.merge_chain_id, {})
	return {"base": chain.tiers[0].item_id, "units": 1 << (int(it.merge_tier) - 1)}

## weights: base item id -> weight. owned: Callable(item_id) -> int (satchel + board).
static func weights(content: Content, world: WorldState, owned: Callable) -> Dictionary:
	var w := {}
	for b in base_items(content):
		w[b] = FLOOR
	for pid in content.projects:
		if world.project_state(pid) == "completed" or world.completed.has(pid):
			continue
		if world.project_state(pid) == "locked":
			continue
		for r in content.projects[pid].requirements:
			var bu := base_units(content, r.item_id)
			if bu.is_empty():
				continue
			var need: int = int(r.amount) * int(bu.units)
			var have_units := 0
			# count what is already owned, in base units, for this chain
			var it := content.item(r.item_id)
			for t in content.chains[it.merge_chain_id].tiers:
				have_units += owned.call(t.item_id) * (1 << (int(t.tier) - 1))
			var deficit: int = max(0, need - have_units)
			if deficit > 0:
				w[bu.base] = minf(CAP, w[bu.base] + PER_UNIT * deficit)
	return w

## Swaps every flex reward row for a need-aware base item, and never hands out the same item twice. Two flex rows
## used to draw independently: both could land on the same base item, so the results card showed "x2 Seed packet"
## twice and the reward that had been listed instead was gone.
static func apply(w: Dictionary, rws: Array, rng: RandomNumberGenerator) -> Array:
	var out := []
	var taken := {}
	for r in rws:
		if not (r.get("flex", false) and str(r.get("type", "")) == "item"):
			taken[str(r.get("id", ""))] = true      # a fixed row keeps its item
	for r in rws:
		var c: Dictionary = r.duplicate()
		if c.get("flex", false) and str(c.get("type", "")) == "item":
			var pool := {}
			for k in w:
				if not taken.has(str(k)):
					pool[k] = w[k]
			if not pool.is_empty():
				c["id"] = pick(pool, rng)
			taken[str(c.get("id", ""))] = true
		out.append(c)
	return out

static func pick(w: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in w:
		total += w[k]
	var r := rng.randf() * total
	for k in w:
		r -= w[k]
		if r <= 0.0:
			return k
	return w.keys()[0]
