class_name RewardService
extends RefCounted
## Grants rewards exactly as described by data. Never decides puzzle outcomes.

var inventory: Inventory
var world: WorldState

func setup(inv: Inventory, w: WorldState) -> RewardService:
	inventory = inv
	world = w
	return self

## Each reward: {type: item|ink|stickers|decoration|keepsake, id?, amount?}. Returns the list actually granted.
func grant(rewards: Array) -> Array:
	var granted := []
	for r in rewards:
		match r.type:
			"item":
				inventory.add(r.id, int(r.get("amount", 1)))
				granted.append(r)
			"ink":
				inventory.ink += int(r.amount)
				granted.append(r)
			"stickers":
				inventory.stickers += int(r.amount)
				granted.append(r)
			"decoration":
				if not world.owned_decorations.has(r.id):
					world.owned_decorations[r.id] = true
					granted.append(r)
			"keepsake":
				if not world.keepsakes.has(r.id):
					world.keepsakes[r.id] = true
					granted.append(r)
	return granted
