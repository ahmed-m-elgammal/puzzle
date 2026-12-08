extends RefCounted
## Save migration to v3 and recovery from damaged saves.
## Spec: docs/game-center-notifications-plan.md §4.2 (save shape) and §7 (failure modes).
##
## The rule this suite enforces: a player who updates the game never loses their place, and a save
## that is damaged or half-written never silently wipes progress while a usable copy exists.
var t
const U := preload("res://tests/gc_util.gd")

const P := "user://gc_test_migrate.json"

func run() -> void:
	print("SUITE test_gc_save_migration")
	var saver := SaveService.new()
	saver.path = P
	t.check(SaveService.CURRENT_VERSION == 3, "SaveService.CURRENT_VERSION is 3 (plan §4.1): got %d" % SaveService.CURRENT_VERSION)

	var v2 := U.build_v2_profile()
	U.remove_save(P)
	U.write_raw(P, v2)

	# ---------- v2 -> v3 keeps every player fact ----------
	var p: Dictionary = saver.read()
	t.check(not p.is_empty(), "a v2 save is readable")
	t.check(int(p.get("schema_version", 0)) == 3, "v2 save migrates to schema 3: got %s" % str(p.get("schema_version")))
	t.check(saver.last_error == "", "migration reports no error: %s" % saver.last_error)

	var w: Dictionary = p.get("world", {})
	var completed: Array = w.get("completed", [])
	t.check(completed.has("garden_path_project") and completed.has("flower_bed_project"), "restored projects survive v2 -> v3")
	t.check(str(w.get("garden_name", "")) == "Mossy Hill", "player-chosen garden name survives")
	t.check(str(w.get("names", {}).get("pip", "")) == "Biscuit", "player-chosen resident name survives")
	t.check(w.get("letters_read", []).has("letter_01"), "read letters survive")
	t.check(w.get("keepsakes", []).has("garden_keepsake"), "keepsakes survive")
	t.check(w.get("owned_outfits", []).has("outfit_pip_raincoat"), "owned outfits survive")
	t.check(w.get("visitors_done", []).has("juniper"), "helped visitors survive")
	t.check(int(w.get("talk_count", {}).get("pip", 0)) == 4, "resident talk counts survive")
	t.check(w.get("placed", {}).size() == 1, "placed decorations survive")

	var inv: Dictionary = p.get("inventory", {})
	t.check(int(inv.get("items", {}).get("seed_packet", 0)) == 3, "satchel items survive")
	t.check(int(inv.get("ink", 0)) == 42, "ink survives")
	t.check(int(inv.get("stickers", 0)) == 7, "stickers survive")
	t.check(int(p.get("merge", {}).get("board", []).size()) >= 1 and p.get("merge", {}).get("board", [""])[0] == "twig_bundle", "workbench board survives")
	t.check(p.get("merge", {}).get("discovered", []).has("sprout_pot"), "merge discoveries survive")

	var prog: Dictionary = p.get("progress", {}).get("levels", {})
	t.check(prog.has("garden_001") and int(prog.get("garden_001", {}).get("stamps", 0)) == 3, "level records and stamps survive")
	t.check(int(prog.get("garden_002", {}).get("best_moves", 0)) == 9, "best move counts survive")

	t.check(bool(p.get("tutorial", {}).get("tut_welcome", false)), "tutorial flags survive")
	t.check(str(p.get("settings", {}).get("locale", "")) == "ar", "settings survive")
	t.check(p.get("events", []).size() == 1, "local event log survives")
	t.check(str(p.get("puzzle_in_progress", {}).get("level_id", "")) == "garden_003", "a puzzle in progress survives the update")

	# ---------- the new sections exist with the plan's defaults ----------
	var meta = p.get("meta")
	t.check(typeof(meta) == TYPE_DICTIONARY, "v3 save has a meta section (plan §4.2)")
	if typeof(meta) == TYPE_DICTIONARY:
		t.check(typeof(meta.get("counters", null)) == TYPE_DICTIONARY, "meta.counters is a dictionary")
		t.check(typeof(meta.get("unlocked", null)) == TYPE_DICTIONARY, "meta.unlocked is a dictionary")
	var notify = p.get("notify")
	t.check(typeof(notify) == TYPE_DICTIONARY, "v3 save has a notify section (plan §4.2)")
	if typeof(notify) == TYPE_DICTIONARY:
		t.check(str(notify.get("permission", "")) == "unknown", "nudges start at permission 'unknown': %s" % str(notify.get("permission", "")))
		t.check(int(notify.get("nudge_count", -1)) == 0, "nudge_count starts at 0")
		t.check(typeof(notify.get("pending_action", null)) == TYPE_DICTIONARY, "notify.pending_action is a dictionary")
		t.check(notify.has("last_active_date"), "notify.last_active_date is present")
	var platform = p.get("platform")
	t.check(typeof(platform) == TYPE_DICTIONARY, "v3 save has a platform section (plan §4.2)")
	if typeof(platform) == TYPE_DICTIONARY:
		t.check(bool(platform.get("gc_enabled", true)) == false, "Game Center starts off (opt-in, plan §3.3)")
		t.check(int(platform.get("best_score", -1)) == 0, "best_score starts at 0")
		t.check(platform.get("pending_unlocks", null) is Array, "pending_unlocks is an array")
		t.check(int(platform.get("pending_score", -1)) == 0, "pending_score starts at 0")

	# ---------- migration is idempotent and chainable ----------
	var twice: Dictionary = saver.migrate(p.duplicate(true))
	t.check(int(twice.get("schema_version", 0)) == 3, "migrating an already-v3 save leaves it at 3")
	t.check(JSON.stringify(twice.get("world", {})) == JSON.stringify(p.get("world", {})), "migrating twice changes nothing")

	var v0 := {"schema_version": 0, "inventory": {"seed_packet": 2}, "ink": 10}
	var from0: Dictionary = saver.migrate(v0.duplicate(true))
	t.check(int(from0.get("schema_version", 0)) == 3, "v0 save migrates all the way to 3")
	t.check(int(from0.get("inventory", {}).get("items", {}).get("seed_packet", 0)) == 2, "v0 flat inventory becomes v1 items")
	t.check(int(from0.get("inventory", {}).get("ink", 0)) == 10, "v0 ink survives")

	# a partial save (only some sections written) still migrates and keeps what it has
	var partial := {"schema_version": 2, "world": {"completed": ["garden_path_project"], "letters_read": ["letter_02"]}}
	var pp: Dictionary = saver.migrate(partial.duplicate(true))
	t.check(int(pp.get("schema_version", 0)) == 3, "a partial v2 save migrates to 3")
	t.check(pp.get("world", {}).get("completed", []).has("garden_path_project"), "a partial save keeps its restored project")
	t.check(typeof(pp.get("meta", null)) == TYPE_DICTIONARY, "a partial save gains the v3 sections")

	# ---------- damaged saves ----------
	# 1. corrupt main file, good backup: recover the backup, keep the place
	U.remove_save(P)
	U.write_raw(P, v2)
	DirAccess.copy_absolute(P, P + ".bak")
	var bad := FileAccess.open(P, FileAccess.WRITE)
	bad.store_string("{\"schema_version\": 2, \"world\": {")   # truncated mid-write
	bad.close()
	var rec: Dictionary = saver.read()
	t.check(saver.last_error == "corrupt_recovered", "a truncated save is recovered from the backup: got '%s'" % saver.last_error)
	t.check(int(rec.get("schema_version", 0)) == 3, "the recovered save is migrated to 3")
	t.check(rec.get("world", {}).get("completed", []).has("garden_path_project"), "the recovered save keeps the restored projects")
	t.check(int(rec.get("inventory", {}).get("ink", 0)) == 42, "the recovered save keeps the player's ink")

	# 2. corrupt main, no backup: no crash, empty profile, and it says so
	U.remove_save(P)
	U.write_raw(P, v2)
	DirAccess.remove_absolute(P + ".bak")
	var bad2 := FileAccess.open(P, FileAccess.WRITE)
	bad2.store_string("not json at all")
	bad2.close()
	var lost: Dictionary = saver.read()
	t.check(lost.is_empty(), "a corrupt save with no backup returns an empty profile instead of garbage")
	t.check(saver.last_error == "corrupt_reset", "a corrupt save with no backup reports 'corrupt_reset': got '%s'" % saver.last_error)

	# 3. no save at all
	U.remove_save(P)
	var none: Dictionary = saver.read()
	t.check(none.is_empty() and saver.last_error == "", "no save file reads as empty with no error")

	# ---------- a v3 save written by the new code reads back unchanged ----------
	U.remove_save(P)
	var fresh := U.build_v2_profile()
	fresh.erase("schema_version")
	var migrated: Dictionary = saver.migrate(fresh.duplicate(true))
	if not (migrated.get("meta") is Dictionary):
		t.check(false, "the migrated profile has meta/notify/platform sections to write back (plan §4.2)")
	else:
		migrated["meta"]["counters"] = {"letters_read": 3}
		migrated["meta"]["unlocked"] = {"ach_first_lines": 1765020000}
		migrated["notify"]["permission"] = "granted"
		migrated["notify"]["nudge_count"] = 1
		migrated["platform"]["best_score"] = 1180
		t.check(saver.write(migrated), "a v3 profile writes")
		var back: Dictionary = saver.read()
		t.check(int(back.get("meta", {}).get("counters", {}).get("letters_read", 0)) == 3, "achievement counters round trip through disk")
		t.check(back.get("meta", {}).get("unlocked", {}).has("ach_first_lines"), "unlocked achievements round trip through disk")
		t.check(str(back.get("notify", {}).get("permission", "")) == "granted", "notification permission round trips")
		t.check(int(back.get("platform", {}).get("best_score", 0)) == 1180, "best score round trips")
		t.check(int(back.get("schema_version", 0)) == 3, "a written save stays at schema 3")

	# ---------- a corrupt save is set aside, not copied over the backup that rescued it ----------
	U.remove_save(P)
	if FileAccess.file_exists(P + ".corrupt"):
		DirAccess.remove_absolute(P + ".corrupt")
	var keeper := U.build_v2_profile()
	U.write_raw(P, keeper)                       # this is what the next write copies to .bak
	t.check(saver.write(keeper), "a good save writes")
	t.check(FileAccess.file_exists(P + ".bak"), "the write leaves a backup")
	var broken := FileAccess.open(P, FileAccess.WRITE)
	broken.store_string("{ this is not a save")
	broken.close()
	var recovered: Dictionary = saver.read()
	t.check(saver.last_error == "corrupt_recovered", "a corrupt main save recovers from the backup: got %s" % saver.last_error)
	t.check(not recovered.is_empty(), "the recovered save is usable")
	t.check(FileAccess.file_exists(P + ".corrupt"), "the corrupt file is kept aside")
	t.check(saver.write(recovered), "the recovered save writes back")
	t.check(FileAccess.file_exists(P + ".bak"), "the backup survives the next write")
	t.check(JSON.parse_string(FileAccess.get_file_as_string(P + ".bak")) is Dictionary, "the backup is still a real save, not the corrupt copy")
	if FileAccess.file_exists(P + ".corrupt"):
		DirAccess.remove_absolute(P + ".corrupt")

	U.remove_save(P)
