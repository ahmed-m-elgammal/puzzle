extends RefCounted
## Game Center bridge over the Godot Apple Plugins Game Center module (GDExtension, iOS 17+).
##
## Loaded at runtime by Platform, and only when the module is present. Nothing else in the project references it.
##
## The static calls (GKAchievement.report_achievement, GKLeaderboard.load_leaderboards, show_type) go through
## Expression instead of being written as GDScript identifiers, on purpose: a plain `GKAchievement.foo()` line is a
## parse error in every build that does not have the plugin (web, desktop, headless tests), which would make the whole
## file unloadable and the import log noisy. This way the file parses everywhere and simply never runs where the
## plugin is absent. Instances come from ClassDB.instantiate, so no native class name is ever parsed either.
##
## API (GodotApplePlugins Game Center guide):
##   GameCenterManager: authenticate(), signals authentication_result(bool) / authentication_error(String), local_player
##   GKAchievement: identifier, percent_complete; static report_achievement([achievements], callback)
##   GKLeaderboard: static load_leaderboards(PackedStringArray, callback) -> [GKLeaderboard].submit_score(score, ctx, player, cb)
##   GKGameCenterViewController: static show_type(state)
##
## None of this can be exercised outside a signed device or TestFlight: see docs/GAME_CENTER.md.

signal auth_changed(ok: bool, error: String)
signal score_sent(ok: bool, error: String)
signal achievement_sent(id: String, ok: bool, error: String)

var manager = null
var local = null
var authenticated := false

func start() -> bool:
	if not ClassDB.class_exists("GameCenterManager"):
		return false
	manager = ClassDB.instantiate("GameCenterManager")
	if manager == null:
		return false
	manager.authentication_result.connect(_on_auth_result)
	manager.authentication_error.connect(_on_auth_error)
	local = manager.local_player
	return true

## The only call that asks Apple who the player is. Platform decides when, and never at launch.
func start_auth() -> void:
	if manager == null:
		return
	manager.authenticate()

func _on_auth_result(ok: bool) -> void:
	authenticated = ok
	auth_changed.emit(ok, "")

func _on_auth_error(error: Variant) -> void:
	authenticated = false
	auth_changed.emit(false, str(error))

func report(achievement_id: String) -> void:
	var a = ClassDB.instantiate("GKAchievement")
	if a == null:
		return
	a.identifier = achievement_id
	a.percent_complete = 100.0
	var done := func(error: Variant) -> void:
		achievement_sent.emit(achievement_id, error == null, str(error) if error != null else "")
	_static("GKAchievement.report_achievement(items, done)", ["items", "done"], [[a], done])

func submit(score: int) -> void:
	var ids := PackedStringArray([Platform.LEADERBOARD_ID])
	var on_boards := func(boards: Array, error: Variant) -> void:
		if error != null or boards.is_empty():
			score_sent.emit(false, str(error) if error != null else "no_leaderboard")
			return
		boards[0].submit_score(score, 0, local, func(e: Variant) -> void:
			score_sent.emit(e == null, str(e) if e != null else ""))
	_static("GKLeaderboard.load_leaderboards(ids, done)", ["ids", "done"], [ids, on_boards])

func show_dashboard() -> void:
	var state := ClassDB.class_get_integer_constant("GKGameCenterViewController", "DASHBOARD")
	_static("GKGameCenterViewController.show_type(state)", ["state"], [state])

## Runs one native static call. Returns null (and warns) instead of crashing when the call is not available.
func _static(expr: String, names: Array, values: Array) -> Variant:
	var e := Expression.new()
	if e.parse(expr, PackedStringArray(names)) != OK:
		push_warning("gc_bridge: %s (%s)" % [expr, e.get_error_text()])
		return null
	return e.execute(values, null, false)
