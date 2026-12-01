class_name SaveService
extends RefCounted
## Versioned, atomic local save with backup recovery and explicit migrations.

const CURRENT_VERSION := 2
var path := "user://little_lines_save.json"
var last_error := ""      # "", "corrupt_recovered", "corrupt_reset", "write_failed"

func _tmp() -> String:
	return path + ".tmp"

func _bak() -> String:
	return path + ".bak"

func write(profile: Dictionary) -> bool:
	profile["schema_version"] = CURRENT_VERSION
	var f := FileAccess.open(_tmp(), FileAccess.WRITE)
	if f == null:
		last_error = "write_failed"
		return false
	f.store_string(JSON.stringify(profile))
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, _bak())
	var err := DirAccess.rename_absolute(_tmp(), path)
	if err != OK:
		# Some platforms (web) disallow rename-over; fall back to a direct write of the final file.
		var f2 := FileAccess.open(path, FileAccess.WRITE)
		if f2 == null:
			last_error = "write_failed"
			return false
		f2.store_string(JSON.stringify(profile))
		f2.close()
	return true

func _read(p: String) -> Variant:
	if not FileAccess.file_exists(p):
		return null
	var txt := FileAccess.get_file_as_string(p)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	return parsed

## Returns a profile dictionary (migrated) or {} when there is no usable save.
func read() -> Dictionary:
	last_error = ""
	var main = _read(path)
	if main == null:
		return {}
	if typeof(main) == TYPE_BOOL:
		var bak = _read(_bak())
		if typeof(bak) == TYPE_DICTIONARY:
			last_error = "corrupt_recovered"
			return migrate(bak)
		last_error = "corrupt_reset"
		return {}
	return migrate(main)

func has_save() -> bool:
	return FileAccess.file_exists(path)

func delete_all() -> void:
	for p in [path, _bak(), _tmp()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

func migrate(p: Dictionary) -> Dictionary:
	var v := int(p.get("schema_version", 0))
	while v < CURRENT_VERSION:
		match v:
			0:
				p = _v0_to_v1(p)
			1:
				p = _v1_to_v2(p)
		v += 1
		p["schema_version"] = v
	return p

func _v0_to_v1(p: Dictionary) -> Dictionary:
	# v0 stored inventory as a flat dictionary under "inventory"; v1 nests it under "items".
	if p.has("inventory") and not p.inventory.has("items"):
		p["inventory"] = {"items": p.inventory, "ink": int(p.get("ink", 0)), "stickers": 0}
	return p

func _v1_to_v2(p: Dictionary) -> Dictionary:
	# v2 adds the optional "puzzle_in_progress" and tutorial flags container.
	if not p.has("tutorial"):
		p["tutorial"] = {}
	if not p.has("puzzle_in_progress"):
		p["puzzle_in_progress"] = {}
	return p
