class_name UI
extends RefCounted
## Small helpers for building screens in code from theme tokens.

static func font_size(token: String) -> int:
	return int(Game.content.theme.font_sizes[token])

static func label(text: String, size_token: String = "body", color_token: String = "ink", align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size(size_token))
	l.add_theme_color_override("font_color", Doodle.col(color_token))
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func spacer(min_size: Vector2 = Vector2.ZERO, expand: bool = true) -> Control:
	var c := Control.new()
	c.custom_minimum_size = min_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

static func item_name(item_id: String) -> String:
	return Loc.t(Game.content.item(item_id).get("name_key", item_id))

static var world_paused := false   # a modal or the map is open: the scene behind stops animating
static var scene_fps := 30.0
static var pause_enabled := true
static var last_input_ms := 0
const IDLE_CALM_MS := 20000    # after 20 s with no touch, ambient animation slows to a gentle rate to save battery
const IDLE_SLEEP_MS := 120000  # after 2 minutes it drops to a near-still trickle
const CALM_FPS := 6.0
const SLEEP_FPS := 2.0

## Frames per second for ambient animation right now: the normal rate, or a slow one once the player has been still a while.
static func ambient_fps(normal: float) -> float:
	var idle := Time.get_ticks_msec() - last_input_ms
	if idle > IDLE_SLEEP_MS:
		return SLEEP_FPS
	return CALM_FPS if idle > IDLE_CALM_MS else normal

## True when a node that redraws every frame should redraw now. Throttles to 30 fps, and to a slow rate when nobody is touching the screen.
static func redraw_due(n: Node, dt: float, normal: float = 30.0) -> bool:
	var a: float = float(n.get_meta("_rd", 0.0)) + dt
	if a < 1.0 / ambient_fps(normal):
		n.set_meta("_rd", a)
		return false
	n.set_meta("_rd", 0.0)
	return true

static func reduced_motion() -> bool:
	return Game.settings.reduced_motion

## Tween duration that collapses to ~0 when reduced motion is on.
## Smallest comfortable button height in design px, so a button is about 48 dp on a small landscape phone.
## Design is 1440x810 with an expand stretch; big screens keep the designed sizes. Capped so layouts hold.
static func min_touch() -> float:
	var ml := Engine.get_main_loop()
	if not (ml is SceneTree):
		return 0.0
	var real := Vector2((ml as SceneTree).root.size)
	if real.y <= 0.0:
		return 0.0
	var dpr := maxf(1.0, DisplayServer.screen_get_scale())
	var base := minf(real.x / 1440.0, real.y / 810.0)
	return clampf(48.0 * dpr / base, 0.0, 112.0) if base > 0.0 else 0.0

static func dur(token: String, fallback: float = 0.2) -> float:
	if reduced_motion():
		return 0.01
	return float(Game.content.theme.anim.get(token, fallback))
