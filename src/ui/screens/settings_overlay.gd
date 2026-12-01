class_name SettingsOverlay
extends Control
## Settings: independent sound/haptics toggles, reduced motion, language, reset with confirmation, privacy note.

signal closed
signal language_changed

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.17, 0.16, 0.2, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_build()

func _fit_scroll(sc: ScrollContainer, p: Control) -> void:
	if not is_instance_valid(sc) or not is_instance_valid(p):
		return
	sc.custom_minimum_size.y = minf(p.get_combined_minimum_size().y + 8.0, size.y - 24.0)

func _build() -> void:
	for c in get_children():
		if c is DPanel or c is CenterContainer:
			c.queue_free()
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var p := DPanel.new("card", 30)
	p.custom_minimum_size = Vector2(900, 0)
	# scrolls when the screen is short (small landscape phones), so every row stays reachable
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(p)
	sc.custom_minimum_size = Vector2(940, 0)
	cc.add_child(sc)
	_fit_scroll.call_deferred(sc, p)
	var b := p.body()
	b.add_child(UI.label(Loc.t("settings.title"), "title"))
	for key in ["music", "sfx", "haptics", "reduced_motion"]:
		var row := HBoxContainer.new()
		var l := UI.label(Loc.t("settings." + key), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var tb := DButton.make(Loc.t("settings.on") if Game.settings[key] else Loc.t("settings.off"), "primary" if Game.settings[key] else "secondary", Vector2(180, 76))
		tb.pressed.connect(func(): Game.set_setting(key, not Game.settings[key]); _build())
		row.add_child(tb)
		b.add_child(row)
	var tr := HBoxContainer.new()
	var tl := UI.label(Loc.t("settings.time_of_day"), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.add_child(tl)
	var cur := Lighting.mode_setting()
	var tb2 := DButton.make(Loc.t("tod." + cur), "primary" if cur != "auto" else "secondary", Vector2(260, 76))
	tb2.pressed.connect(func():
		var nxt: String = Lighting.MODES[(Lighting.MODES.find(cur) + 1) % Lighting.MODES.size()]
		Game.set_setting("time_of_day", nxt)
		_build())
	tr.add_child(tb2)
	b.add_child(tr)
	var lr := HBoxContainer.new()
	var ll := UI.label(Loc.t("settings.language"), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lr.add_child(ll)
	for loc in ["en", "ar"]:
		var lb := DButton.make("English" if loc == "en" else "العربية", "primary" if Game.settings.locale == loc else "secondary", Vector2(180, 76))
		lb.pressed.connect(func(): Game.set_setting("locale", loc); language_changed.emit())
		lr.add_child(lb)
	b.add_child(lr)
	var priv := UI.label(Loc.t("settings.privacy"), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
	priv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(priv)
	var rr := HBoxContainer.new()
	var reset := DButton.make(Loc.t("settings.reset"), "danger", Vector2(300, 76))
	reset.pressed.connect(_confirm_reset)
	rr.add_child(reset)
	rr.add_child(UI.spacer())
	var close := DButton.make(Loc.t("ui.close"), "primary", Vector2(240, 76))
	close.pressed.connect(func(): closed.emit())
	rr.add_child(close)
	b.add_child(rr)

func _confirm_reset() -> void:
	for c in get_children():
		if c is CenterContainer:
			c.queue_free()
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var p := DPanel.new("card", 30)
	cc.add_child(p)
	var b := p.body()
	var l := UI.label(Loc.t("settings.reset_confirm"), "body")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(700, 0)
	b.add_child(l)
	var row := HBoxContainer.new()
	var no := DButton.make(Loc.t("ui.cancel"), "secondary", Vector2(240, 80))
	no.pressed.connect(_build)
	row.add_child(no)
	row.add_child(UI.spacer())
	var yes := DButton.make(Loc.t("settings.reset_yes"), "danger", Vector2(300, 80))
	yes.pressed.connect(func(): Game.reset_progress(); closed.emit(); language_changed.emit())
	row.add_child(yes)
	b.add_child(row)
