extends SceneTree
## Draws the app icon in the game's doodle style and saves the store/PWA sizes.
## Run: godot --headless --path . --script tools/shoot_icon.gd

var host: Node2D

func _initialize() -> void:
	var theme: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/theme.json"))
	Doodle.setup(theme)
	root.size = Vector2i(1024, 1024)
	root.transparent_bg = true
	host = Node2D.new()
	root.add_child.call_deferred(host)
	# pass 1: full icon with the paper base
	host.draw.connect(_draw_full)
	await _settle()
	var img := root.get_texture().get_image()
	img.save_png("res://assets/icon/icon_1024.png")
	for s in [512, 192, 180, 32]:
		var r := img.duplicate() as Image
		r.resize(s, s, Image.INTERPOLATE_LANCZOS)
		r.save_png("res://assets/icon/icon_%d.png" % s)
	# Android adaptive background: flat paper colour
	var bg := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	bg.fill(Doodle.col("paper"))
	bg.save_png("res://assets/icon/adaptive_bg.png")
	# pass 2: adaptive foreground, motif only on transparency inside the safe zone (66%)
	host.queue_free()
	await process_frame
	host = Node2D.new()
	var vp: Vector2 = root.get_visible_rect().size
	var u := minf(vp.x, vp.y)
	host.scale = Vector2(0.66, 0.66)
	host.position = (vp - vp * 0.66) / 2.0
	root.add_child(host)
	host.draw.connect(_draw_motif)
	await _settle()
	root.get_texture().get_image().save_png("res://assets/icon/adaptive_fg.png")
	print("ICON done")
	quit()

func _settle() -> void:
	await process_frame
	await process_frame
	await process_frame

func _draw_full() -> void:
	var vp: Vector2 = host.get_viewport_rect().size
	var c := vp / 2.0
	var u := minf(vp.x, vp.y) / 1024.0
	# paper base with a soft grass-green wash at the bottom
	Doodle.shape(host, Doodle.rect_pts(Rect2(Vector2.ZERO, vp)), "paper", 1.0, 8.0, "paper", 1.0)
	Doodle.shape(host, Doodle.ellipse_pts(c + Vector2(0, vp.y * 0.56), vp.x * 0.75, vp.y * 0.3, 24), "leaf", 3.0, 8.0, "leaf_dark", 0.35)
	# wobbly ink ring
	Doodle.stroke(host, Doodle.ellipse_pts(c, 350 * u, 350 * u, 26), true, Doodle.col("ink"), 22.0 * u, 7.0)
	# the little potted flower, big enough to read at 32 px
	ItemArt.draw(host, "flowerpot", "rose", c + Vector2(0, 20 * u), 430.0 * u, 11.0)
	# two small sun dots for charm
	Doodle.circle(host, c + Vector2(255, -235) * u, 30.0 * u, "sun", 5.0, 6.0)
	Doodle.circle(host, c + Vector2(-265, -195) * u, 20.0 * u, "sun", 9.0, 6.0)

func _draw_motif() -> void:
	var vp: Vector2 = host.get_viewport_rect().size
	var c := vp / 2.0
	var u := minf(vp.x, vp.y) / 1024.0
	Doodle.stroke(host, Doodle.ellipse_pts(c, 350 * u, 350 * u, 26), true, Doodle.col("ink"), 22.0 * u, 7.0)
	ItemArt.draw(host, "flowerpot", "rose", c + Vector2(0, 20 * u), 430.0 * u, 11.0)
	Doodle.circle(host, c + Vector2(255, -235) * u, 30.0 * u, "sun", 5.0, 6.0)
	Doodle.circle(host, c + Vector2(-265, -195) * u, 20.0 * u, "sun", 9.0, 6.0)
