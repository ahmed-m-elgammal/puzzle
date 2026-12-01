extends RefCounted
## Battery guards: idle slow-down, throttled redraws, buttons that do not animate unless glowing.
var t
func run() -> void:
	# UI cannot be called from this headless runner (it touches autoloads), so check its source.
	var ui := FileAccess.get_file_as_string("res://src/ui/kit/ui.gd")
	t.check(ui.contains("IDLE_CALM_MS := 20000") and ui.contains("IDLE_SLEEP_MS := 120000") and ui.contains("CALM_FPS := 6.0") and ui.contains("SLEEP_FPS := 2.0"), "idle slow-down tiers: 20 s calm, 2 min sleep")
	t.check(ui.contains("static func redraw_due") and ui.contains("1.0 / ambient_fps(normal)"), "redraw_due throttles to the ambient rate")
	var pg := FileAccess.get_file_as_string("res://src/ui/world/page_screen.gd")
	t.check(pg.contains("UI.ambient_fps(UI.scene_fps)"), "the garden scene slows down when nobody is touching")
	var ps := FileAccess.get_file_as_string("res://project.godot")
	t.check(ps.contains("low_processor_mode=true"), "low processor mode is on (idle screens are not re-rendered)")
	var db := FileAccess.get_file_as_string("res://src/ui/kit/dbutton.gd")
	t.check(db.contains("set_process(glow and not UI.reduced_motion())"), "idle buttons do not process every frame")
	var mn := FileAccess.get_file_as_string("res://src/app/main.gd")
	t.check(mn.contains("AudioServer.set_bus_mute(0, true)") and mn.contains("Game.save_now()") and mn.contains("Engine.max_fps = 5"), "backgrounding saves, mutes and slows down")
	# every job board throttles its redraw
	for f in DirAccess.get_files_at("res://src/ui/jobs"):
		if f.ends_with("_board.gd"):
			var src := FileAccess.get_file_as_string("res://src/ui/jobs/" + f)
			if src.contains("func _process"):
				t.check(not src.contains("\n\tqueue_redraw()\n") or src.contains("redraw_due"), "board throttles redraws: " + f)
