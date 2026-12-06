extends Node
## Platform: the store side of achievements and the endless-sorting leaderboard.
##
## The in-game layer (data/achievements.json + Game.meta) is the source of truth. This only MIRRORS unlocks and the
## best endless-sorting score to Game Center, and only after the player turns Game Center on in Settings. It never
## authenticates at launch, never blocks play, and works exactly the same (silently) when the plugin is absent, the
## player is signed out, or the device is offline: unlocks and scores queue in the save and flush on the next sign-in.
##
## The native calls live in src/services/gc_bridge.gd, which is loaded at runtime only when the Godot Apple Plugins
## Game Center module is actually present. That keeps every other build (web, desktop, headless tests) free of any
## reference to a native class it does not have.

const LEADERBOARD_ID := "com.littleline.game.endless_sort"
const GC_ENTITLEMENT := "com.apple.developer.game-center"
## Classes the Game Center module registers. Checking them is how we tell "plugin not installed" from "signed out".
const GC_CLASSES := ["GKAchievement", "GKAchievementDescription", "GKLeaderboard", "GameCenterManager"]
const GC_EXTENSION_PATHS := [
	"res://addons/GodotApplePlugins/godot_apple_plugins.gdextension",
	"res://addons/godot_apple_plugins/godot_apple_plugins.gdextension",
]

signal changed
signal status_changed(status: String)

var state: Dictionary = {}
var status := "off"          # off | unavailable | signed_out | signed_in | error
var bridge: RefCounted = null
var _reported: Dictionary = {}    # achievement ids reported this session
var _in_flight_score := 0

func attach(s: Dictionary) -> void:
	state = s
	_setup_bridge()
	if bool(state.get("gc_enabled", false)):
		_authenticate()
	else:
		_set_status("unavailable" if bridge == null else "off")

func available() -> bool:
	return bridge != null

func is_enabled() -> bool:
	return bool(state.get("gc_enabled", false))

func is_signed_in() -> bool:
	return status == "signed_in"

func best_score() -> int:
	return int(state.get("best_score", 0))

## Translation key for the Settings row and the Collection panel.
func status_key() -> String:
	match status:
		"signed_in": return "gc.signed_in"
		"signed_out": return "gc.signed_out"
		"unavailable": return "gc.unavailable"
		"error": return "gc.error"
		_: return "gc.off"

func _setup_bridge() -> void:
	if bridge != null:
		return
	if not _plugin_present():
		return
	var script: Script = load("res://src/services/gc_bridge.gd")
	if script == null:
		return
	var b = script.new()
	if not bool(b.start()):
		return
	b.auth_changed.connect(_on_auth)
	b.score_sent.connect(_on_score_sent)
	bridge = b

func _plugin_present() -> bool:
	for c in GC_CLASSES:
		if ClassDB.class_exists(c):
			return true
	for p in GC_EXTENSION_PATHS:
		if ResourceLoader.exists(p):
			return true
	return false

func _set_status(s: String) -> void:
	if status == s:
		return
	status = s
	status_changed.emit(status)

func _authenticate() -> void:
	_setup_bridge()
	if bridge == null:
		_set_status("unavailable")
		return
	_set_status("signed_out")
	bridge.start_auth()

## Turning the toggle on is the only thing that ever asks Apple who the player is.
func set_enabled(on: bool) -> void:
	state["gc_enabled"] = on
	if on:
		_authenticate()
	else:
		state["gc_authenticated"] = false
		_set_status("unavailable" if bridge == null else "off")
	Game.save_now()
	changed.emit()

func _on_auth(ok: bool, err: String) -> void:
	state["gc_authenticated"] = ok
	if ok:
		_set_status("signed_in")
		flush()
	else:
		_set_status("signed_out" if err == "" else "error")
	Game.save_now()
	changed.emit()

## Mirrors one unlock. Signed out or unavailable: it waits in the save instead.
func mirror_unlock(gc_id: String) -> void:
	if gc_id == "" or _reported.has(gc_id):
		return
	if status == "signed_in" and bridge != null:
		_reported[gc_id] = true
		bridge.report(gc_id)
		return
	var pending: Array = state.get("pending_unlocks", [])
	if not pending.has(gc_id):
		pending.append(gc_id)
		state["pending_unlocks"] = pending
		Game.save_now()

## A clean endless sort finished. The local best is kept either way; submission waits if we are not signed in.
func submit_score(score: int, level_id: String) -> void:
	if score <= 0:
		return
	if int(state.get("best_score", 0)) < score:
		state["best_score"] = score
	var levels: Array = state.get("scored_levels", [])
	if not levels.has(level_id):
		if status != "signed_in" or bridge == null:
			state["pending_score"] = maxi(int(state.get("pending_score", 0)), score)
		elif score > int(state.get("submitted_score", 0)):
			levels.append(level_id)
			state["scored_levels"] = levels
			_in_flight_score = score
			bridge.submit(score)
	Game.save_now()
	changed.emit()

func _on_score_sent(ok: bool, err: String) -> void:
	if not ok:
		state["pending_score"] = maxi(int(state.get("pending_score", 0)), _in_flight_score)
		Game.save_now()
		return
	if _in_flight_score > int(state.get("submitted_score", 0)):
		state["submitted_score"] = _in_flight_score
	if int(state.get("pending_score", 0)) <= _in_flight_score:
		state["pending_score"] = 0
	Game.save_now()
	changed.emit()

## Flushes everything that queued while signed out. Best-score boards only accept improvements, so a late submit is safe.
func flush() -> void:
	if status != "signed_in" or bridge == null:
		return
	for id in state.get("pending_unlocks", []):
		_reported[str(id)] = true
		bridge.report(str(id))
	state["pending_unlocks"] = []
	var pending := int(state.get("pending_score", 0))
	if pending > 0 and pending > int(state.get("submitted_score", 0)):
		_in_flight_score = pending
		bridge.submit(pending)
	Game.save_now()
	changed.emit()

## The achievements/leaderboard panel. Signed out: this is the one place that asks, and only because the player asked.
func open_panels() -> void:
	if status == "signed_in" and bridge != null:
		bridge.show_dashboard()
	elif not is_enabled():
		set_enabled(true)
