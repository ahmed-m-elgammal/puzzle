class_name OutfitOverlay
extends RefCounted
## Draws an owned outfit on its resident: the outfit's own doodle at a per-resident anchor. Cheap (one ItemArt call).
## offset is relative to the resident's (bobbing) centre; size in design px.
const ANCHORS := {
	"pip": [Vector2(4, -58), 56.0],
	"wren": [Vector2(0, 26), 46.0],
	"bramble": [Vector2(-34, 14), 40.0],
	"quill": [Vector2(-14, -58), 54.0],
	"marmalade": [Vector2(-52, 8), 44.0],
	"tansy": [Vector2(-8, 52), 44.0],
	"fig": [Vector2(14, -2), 44.0],
}

static func draw(ci: CanvasItem, resident_id: String, p: Vector2) -> void:
	if not ANCHORS.has(resident_id):
		return
	for oid in Game.content.outfits:
		var o: Dictionary = Game.content.outfits[oid]
		if o.get("resident_id", "") == resident_id and Game.world.owned_outfits.has(oid):
			var a: Array = ANCHORS[resident_id]
			ItemArt.draw(ci, o.shape, o.get("color", "sky"), p + a[0], a[1], 13.0)
			return
