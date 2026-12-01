extends SceneTree
## Scripted playthrough that saves screenshots to /tmp/shots: xvfb-run godot --rendering-driver opengl3 --script tests/shoot.gd
var main
func shot(n: String, frames: int = 8) -> void:
	print("shot ", n)
	for i in frames:
		await process_frame
	root.get_texture().get_image().save_png(("/tmp/shots%s/%s.png" % [OS.get_environment("SHOT_DIR"), n]))
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots" + OS.get_environment("SHOT_DIR"))
	root.size = Vector2i(int(OS.get_environment("SHOT_W") if OS.get_environment("SHOT_W") != "" else "960"), int(OS.get_environment("SHOT_H") if OS.get_environment("SHOT_H") != "" else "540"))
	root.content_scale_size = Vector2i(1440, 810)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var scene: PackedScene = load("res://src/app/main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await shot("01_welcome", 12)
	var Game = root.get_node("Game")
	# begin
	main.start_level("garden_001")
	for ov in main.overlay.get_children():
		if ov is Control and ov != main.toast_label: ov.queue_free()
	Game.set_flag("tut_welcome")
	await shot("02_puzzle1", 12)
	var scr = main.current
	var board = scr.board
	# select an object to show highlight
	var o = board.rt.exposed_objects()[0]
	board.selected = o
	await shot("03_selected", 6)
	board.selected = ""
	# solve via solver
	var solver := PuzzleSolver.new()
	var path := solver.solve(board.rt)
	for i in path.size():
		var mv = path[i]
		if mv.to == "@tray": board._attempt_tray(mv.obj)
		else: board._attempt_container(mv.obj, mv.to)
		if i == 2: await shot("04_midpuzzle", 4)
		await process_frame
	await shot("05_results", 40)
	main.go("workbench")
	await shot("06_workbench", 10)
	# bring + merge
	for id in Game.inventory.items.keys():
		for k in Game.inventory.count(id):
			Game.merge.bring_from_satchel(id)
	var mr = Game.merge
	for id in ["seed_packet", "twig_bundle"]:
		var cells := []
		for i in mr.board.size():
			if mr.board[i] == id: cells.append(i)
		if cells.size() >= 2: mr.merge(cells[0], cells[1])
	main.current.refresh()
	await shot("07_merged", 8)
	main.go("page")
	await shot("08_page_start", 10)
	main.open_project("garden_path_project")
	await shot("09_commission", 8)
	for ov in main.overlay.get_children():
		if ov is Control and ov != main.toast_label: ov.queue_free()
	main.deliver("garden_path_project")
	await shot("10_restoring", 25)
	await shot("11_restored", 90)
	main.go("levels")
	await shot("12_levels", 8)
	main.go("collection")
	await shot("13_collection", 8)
	main.open_settings()
	await shot("14_settings", 8)
	for ov in main.overlay.get_children():
		if ov is Control and ov != main.toast_label: ov.queue_free()
	var gid = Game.start_generated(4242, 4)
	main.start_level(gid)
	await shot("15_endless", 12)
	main.go("puzzle", {"level_id": "garden_007"})
	await shot("15b_stack7", 12)
	main.start_level(gid)
	await shot("15c_endless_again", 12)
	var sc = main.current
	for i in 8: sc.frustration.on_undo()
	await shot("16_hint_glow", 20)
	sc._hint()
	await shot("17_hint_given", 10)
	quit()
