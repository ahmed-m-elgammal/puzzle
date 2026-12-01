class_name AudioPlan
extends RefCounted
## Pure logic for which loops play. Testable without audio hardware.
## Music is chosen by place and time of day (dawn uses the day loop); the ambience layer follows the time of day.

const PLACES := ["quiet_garden", "lantern_books"]
const TODS := ["day", "dusk", "night"]
const SFX_EVENTS := ["button", "select", "place", "invalid", "reveal", "merge", "discover", "restore", "complete"]

static func tod_key(mode_name: String) -> String:
	return "day" if mode_name == "dawn" else (mode_name if TODS.has(mode_name) else "day")

static func place_key(place: String) -> String:
	return "bookshop" if place == "lantern_books" else "garden"

static func music_path(place: String, mode_name: String) -> String:
	return "res://assets/audio/music_%s_%s.ogg" % [place_key(place), tod_key(mode_name)]

static func ambience_path(place: String, mode_name: String) -> String:
	return "res://assets/audio/amb_%s_%s.ogg" % [place_key(place), tod_key(mode_name)]

static func sfx_path(event: String) -> String:
	return "res://assets/audio/sfx_%s.ogg" % event

## 0..1 slider value to decibels. 0 is silent.
static func vol_db(v: float) -> float:
	return -80.0 if v <= 0.001 else linear_to_db(clampf(v, 0.0, 1.0))
