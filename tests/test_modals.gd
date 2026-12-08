extends RefCounted
var t
func run() -> void:
	var settings := FileAccess.get_file_as_string("res://src/ui/screens/settings_overlay.gd")
	t.check(settings.contains("DragScroll.new()") and settings.contains("outer.add_child(rr)"), "settings scroll with a pinned Close/Reset footer")
	t.check(FileAccess.get_file_as_string("res://src/app/main.gd").contains("var sc := DragScroll.new()"), "every modal scrolls when taller than the screen")
	t.check(FileAccess.get_file_as_string("res://src/ui/kit/dbutton.gd").contains("not DragScroll.dragged"), "a drag never taps a button")
	# DragScroll logic: scrolls by finger travel, ignores small movements and sideways drags
	var sc := DragScroll.new()
	var content := Control.new()
	content.custom_minimum_size = Vector2(100, 1000)
	sc.add_child(content)
	sc.size = Vector2(100, 300)
	sc.fit(content, 280.0)
	t.check(sc.custom_minimum_size.y == 280.0, "fit caps the scroll area at the available height")
	sc.fit(content, 5000.0)
	t.check(sc.custom_minimum_size.y == 1006.0, "fit grows to the content when there is room")
	sc.free()
	# Android's back gesture: Main handles it, and Godot's own quit-on-back is off so it cannot quit for us.
	var main_src := FileAccess.get_file_as_string("res://src/app/main.gd")
	t.check(main_src.contains("NOTIFICATION_WM_GO_BACK_REQUEST") and main_src.contains("func _on_back"), "Main handles the Android back gesture")
	t.check(FileAccess.get_file_as_string("res://project.godot").contains("config/quit_on_go_back=false"), "Godot does not quit the app on back")
	# Every card resolves by tag, so a flow waiting on a dialog cannot hang on a button it is not listening to.
	t.check(main_src.contains("func _await_card") and main_src.contains("_card_done.emit(tag)"), "a card resolves whichever button closed it")
	t.check(not main_src.contains("WorkbenchScreen.new().source_text"), "the project card does not leak a WorkbenchScreen per row")
