class_name Inventory
extends RefCounted
## Satchel: materials and crafted objects, plus the two soft currencies (ink, stickers).

var items: Dictionary = {}   # item_id -> count
var ink := 0
var stickers := 0

func count(item_id: String) -> int:
	return int(items.get(item_id, 0))

func add(item_id: String, amount: int = 1) -> void:
	items[item_id] = count(item_id) + amount

func take(item_id: String, amount: int = 1) -> bool:
	if count(item_id) < amount:
		return false
	items[item_id] = count(item_id) - amount
	if items[item_id] == 0:
		items.erase(item_id)
	return true

func to_dict() -> Dictionary:
	return {"items": items.duplicate(), "ink": ink, "stickers": stickers}

func from_dict(d: Dictionary) -> void:
	items = {}
	for k in d.get("items", {}):
		items[k] = int(d.items[k])
	ink = int(d.get("ink", 0))
	stickers = int(d.get("stickers", 0))
