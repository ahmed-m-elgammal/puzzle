extends SceneTree
## godot --headless --path . --script tests/validate_packs.gd
## Validates every packs/source/*.json against the built-in content with the real validator.
func _init() -> void:
	var packs: Array = []
	var dir := DirAccess.open("res://packs/source")
	var bad := 0
	if dir != null:
		for f in dir.get_files():
			if f.ends_with(".json"):
				packs.append(Content.read_json("res://packs/source/" + f))
	var built := ContentPack.build_content(packs)
	for r in built.rejected:
		bad += 1
		print("REJECTED ", r.id, ": ", r.errors)
	print("PACKS applied=%d rejected=%d" % [built.applied.size(), bad])
	quit(1 if bad > 0 else 0)
