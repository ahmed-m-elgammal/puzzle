extends SceneTree
## movie_preview.gd - deterministic 30 fps capture of real Little Lines gameplay for the
## App Store app preview. Real pointer events, real rules, real engine audio.
## xvfb-run -a -s "-screen 0 1920x886x24" godot --path . --rendering-driver opengl3 \
##   --resolution 1920x886 --fixed-fps 30 --write-movie /tmp/preview.avi --script tests/movie_preview.gd
var main
var f := 0
var marks := {}

func _initialize() -> void:
	root.size = Vector2i(1920, 886)
	root.content_scale_size = Vector2i(1440, 810)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var G = root.get_node("Game")
	G.set_setting("locale", "en")
	G.set_setting("time_of_day", "day")
	var scene: PackedScene = load("res://src/app/main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await wait(70)
	_clear_overlays()
	G.set_flag("tut_welcome")
	G.set_flag("tut_merge")
	main.go("page")
	await wait(30)
	f = 0

	# ---- beat 1: the place, then a page of unsorted mess ----
	mark("garden")
	await frames(36)
	main.start_level("garden_001")
	await frames(26)
	mark("mess")
	var board = main.current.board
	var path: Array = PuzzleSolver.new().solve(board.rt)
	print("PREVIEW steps=", path.size())
	await frames(14)

	# ---- beat 2: the player sorts it ----
	mark("sort")
	for step in path:
		var o: String = step.obj
		var cid: String = step.to
		var from: Vector2 = _to_screen(board, board.pos.get(o, board.target[o]))
		var to: Vector2 = _to_screen(board, board.container_rects[cid].get_center())
		await drag(from, to, 15)
		await frames(5)
	await frames(16)
	mark("done")
	print("PREVIEW completed=", board.rt.completed)
	await frames(24)

	# ---- beat 3: merging at the workbench ----
	mark("modal")
	var ok: bool = await tap_text(main.overlay, "Workbench")
	print("PREVIEW tapped Workbench=", ok)
	await frames(22)
	mark("workbench")
	for i in 2:
		var brought: bool = await tap_text(main.current, "To board")
		print("PREVIEW tapped To board=", brought, " board=", G.merge.board)
		await frames(12)
	var mv = _find_merge_view(main.current)
	var pair := [-1, -1]
	for i in G.merge.board.size():
		if G.merge.board[i] == "":
			continue
		for j in G.merge.board.size():
			if i != j and G.merge.board[j] == G.merge.board[i] and G.merge.can_merge(i, j):
				pair = [i, j]
				break
		if pair[0] >= 0:
			break
	print("PREVIEW pair=", pair)
	if mv != null and pair[0] >= 0:
		await drag(_to_screen(mv, mv._cell_rect(pair[0]).get_center()), _to_screen(mv, mv._cell_rect(pair[1]).get_center()), 16)
		await frames(38)
	mark("merged")

	# ---- beat 4: the place, restored ----
	_clear_overlays()
	await frames(4)
	G.world.current_place = "quiet_garden"
	G.world.completed["garden_path_project"] = true
	G.world.completed["garden_bench_project"] = true
	main.go("page", {"celebrate": "garden_bench_project"})
	await frames(10)
	mark("restored")
	await frames(80)
	print("PREVIEW frames=", f, " marks=", marks)
	quit()

func mark(n: String) -> void:
	marks[n] = f
	print("PREVIEW mark ", n, " at ", f)

func wait(n: int) -> void:
	for i in n:
		await process_frame

func frames(n: int) -> void:
	for i in n:
		await process_frame
		f += 1

func _clear_overlays() -> void:
	for ov in main.overlay.get_children():
		if ov is Control and ov != main.toast_label:
			ov.queue_free()

func _to_screen(c: Control, p: Vector2) -> Vector2:
	return root.get_final_transform() * (c.get_global_transform() * p)

func _btn(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	Input.parse_input_event(e)

func _mot(pos: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.relative = rel
	Input.parse_input_event(e)

func drag(from: Vector2, to: Vector2, n: int = 16) -> void:
	_btn(from, true)
	await frames(3)
	var prev := from
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		t = t * t * (3.0 - 2.0 * t)
		var p := from.lerp(to, t)
		_mot(p, p - prev)
		prev = p
		await frames(1)
	_btn(to, false)
	await frames(2)

func tap(p: Vector2) -> void:
	_btn(p, true)
	await frames(2)
	_btn(p, false)
	await frames(2)

func tap_text(n: Node, want: String) -> bool:
	if n is DButton and n.is_visible_in_tree() and not (n as DButton).disabled and (n as DButton).text.strip_edges() == want:
		var c: Control = n
		await tap(_to_screen(c, c.size * 0.5))
		return true
	for c in n.get_children():
		if await tap_text(c, want):
			return true
	return false

func _find_merge_view(n: Node):
	if n is MergeBoardView:
		return n
	for c in n.get_children():
		var r = _find_merge_view(c)
		if r != null:
			return r
	return null
