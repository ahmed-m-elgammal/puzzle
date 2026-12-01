extends SceneTree
## Renders every item into a PNG for visual review: xvfb-run godot --rendering-driver opengl3 --script tests/art_gallery.gd
class Gallery extends Control:
	var content: Content
	func _draw() -> void:
		Doodle.draw_paper(self, Rect2(Vector2.ZERO, size))
		var i := 0
		for id in content.items:
			var it: Dictionary = content.items[id]
			var col := i % 8
			var row := i / 8
			var c := Vector2(130 + col * 230, 130 + row * 230)
			ItemArt.draw(self, it.shape, it.color, c, 150, float(i))
			i += 1
		for id in content.decorations:
			var d: Dictionary = content.decorations[id]
			var col := i % 8
			var row := i / 8
			ItemArt.draw(self, d.shape, d.color, Vector2(130 + col * 230, 130 + row * 230), 150, float(i))
			i += 1
func _initialize() -> void:
	var c := Content.new(); c.load_all()
	Doodle.setup(c.theme)
	root.size = Vector2i(1920, 1080)
	var g := Gallery.new(); g.content = c; g.size = Vector2(1920, 1080)
	root.add_child(g)
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png("/tmp/gallery.png")
	quit()
