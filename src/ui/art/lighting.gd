class_name Lighting
extends RefCounted
## Time-of-day lighting for the garden. Follows the player's local clock unless the setting overrides it.
## Pure maths in `at_hour` (testable); drawing helpers below. Reduced motion: no twinkle, no drift, fewer fireflies.

const OVERRIDE_HOURS := {"dawn": 6.2, "day": 12.0, "dusk": 17.9, "night": 23.5}
const MODES := ["auto", "dawn", "day", "dusk", "night"]
const SKY_DAY := Color("#a9d4e8")
const SKY_WARM_DAWN := Color("#f6c3a0")
const SKY_WARM_DUSK := Color("#ee9b6a")
const SKY_NIGHT := Color("#1f2b58")

static func hour_now() -> float:
	var d := Time.get_time_dict_from_system()   # local time
	return float(d.hour) + float(d.minute) / 60.0

static func hour_for(mode: String) -> float:
	return OVERRIDE_HOURS.get(mode, hour_now())

static func _ss(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## {name, dark 0..1, warm 0..1, dawn bool, sun_h, sun_t 0..1 across the day, moon_t 0..1 across the night, shadow Vector2, shadow_a}
static func at_hour(h: float) -> Dictionary:
	h = fposmod(h, 24.0)
	var sun_h := sin((h - 6.0) / 12.0 * PI) if h >= 6.0 and h <= 18.0 else -sin(fposmod(h - 18.0, 24.0) / 12.0 * PI)
	var dark := 1.0 - _ss(-0.5, 0.25, sun_h)
	var warm := clampf(1.0 - absf(sun_h - 0.02) / 0.34, 0.0, 1.0)
	var morning := h < 12.0
	var sun_t := clampf((h - 6.0) / 12.0, 0.0, 1.0)
	var moon_t := clampf(fposmod(h - 18.0, 24.0) / 12.0, 0.0, 1.0)
	var low := 1.0 - clampf(maxf(sun_h, 0.0) * 1.4, 0.0, 1.0)    # long shadows when the sun is low
	var shadow := Vector2((60.0 + 120.0 * low) * (1.0 if morning else -1.0), 0.0)
	return {"name": _name(h, dark), "dark": dark, "warm": warm, "dawn": morning, "sun_h": sun_h, "sun_t": sun_t, "moon_t": moon_t,
		"shadow": shadow, "shadow_a": 0.18 * (1.0 - dark) + 0.04}

static func _name(h: float, dark: float) -> String:
	if dark > 0.85:
		return "night"
	if h >= 4.5 and h < 8.0:
		return "dawn"
	if h >= 17.0 and h < 20.5:
		return "dusk"
	return "day"

static func current(mode: String = "auto") -> Dictionary:
	return at_hour(hour_for(mode))

static func mode_setting() -> String:
	var g = Engine.get_main_loop().root.get_node_or_null("Game")   # autoload; absent in unit tests
	var m: String = str(g.settings.get("time_of_day", "auto")) if g != null else "auto"
	return m if MODES.has(m) else "auto"

static func sky_color(L: Dictionary) -> Color:
	var warm_col := SKY_WARM_DAWN if L.dawn else SKY_WARM_DUSK
	var c := SKY_DAY.lerp(warm_col, L.warm * 0.85)
	c = c.lerp(SKY_NIGHT, L.dark)
	c.a = lerpf(0.38, 0.9, L.dark)
	return c

## Sun or moon position along an arc (base coordinates).
static func arc(t01: float) -> Vector2:
	return Vector2(lerpf(260.0, 1560.0, t01), 440.0 - 330.0 * sin(t01 * PI))

## Night wash plus warm glow, drawn over the world (not over buttons or name cards).
static func draw_overlay(ci: CanvasItem, L: Dictionary, t: float, reduced: bool) -> void:
	var big := Rect2(-300, -300, Vector2(1720, 1080).x + 600, Vector2(1720, 1080).y + 600)
	if L.dark > 0.01:
		Doodle.fill(ci, Doodle.rect_pts(big), Color(0.09, 0.12, 0.3, 0.52 * L.dark), 1.0)
	if L.warm > 0.01:
		var wc := Color(1.0, 0.62, 0.35, 0.2 * L.warm) if not L.dawn else Color(1.0, 0.72, 0.55, 0.16 * L.warm)
		Doodle.fill(ci, Doodle.rect_pts(big), wc, 1.0)
	if L.dark > 0.45:
		_fireflies(ci, L.dark, t, reduced)

static func _fireflies(ci: CanvasItem, dark: float, t: float, reduced: bool) -> void:
	var n := 7 if reduced else 16
	for i in n:
		var bx := 120.0 + _rnd(i * 2.9 + 1.0) * 1480.0
		var by := 560.0 + _rnd(i * 4.7 + 3.0) * 420.0
		var p := Vector2(bx, by)
		var glow := 0.8
		if not reduced:
			p += Vector2(sin(t * 0.6 + i * 1.7) * 40.0, cos(t * 0.8 + i * 2.3) * 26.0)
			glow = 0.45 + 0.55 * (0.5 + 0.5 * sin(t * 2.2 + i * 1.3))
		var a := glow * clampf((dark - 0.45) * 2.0, 0.0, 1.0)
		ci.draw_circle(p, 22.0, Color(1.0, 0.92, 0.45, 0.14 * a))
		ci.draw_circle(p, 12.0, Color(1.0, 0.95, 0.55, 0.3 * a))
		ci.draw_circle(p, 5.0, Color(1.0, 0.98, 0.75, 0.95 * a))

static func _rnd(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)
