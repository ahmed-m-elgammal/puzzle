class_name SettingsOverlay
extends Control
## Settings: independent sound/haptics toggles, reduced motion, language, reset with confirmation, privacy note.

signal closed
signal language_changed

var _sc: DragScroll
var _rows: Control
var _footer: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.17, 0.16, 0.2, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	resized.connect(_refit)
	_build()

func _fit_scroll(sc: DragScroll, rows: Control, footer: Control) -> void:
	if not is_instance_valid(sc) or not is_instance_valid(rows) or not is_instance_valid(footer):
		return
	# card padding (30 x 2) + gap + shadow, then the footer stays pinned below the scroll area
	var vis: float = size.y if size.y > 0.0 else get_viewport_rect().size.y
	var room := vis - footer.get_combined_minimum_size().y - 60.0 - 12.0 - 16.0
	sc.fit(rows, room)

func _refit() -> void:
	if is_instance_valid(_sc) and is_instance_valid(_rows) and is_instance_valid(_footer):
		_fit_scroll(_sc, _rows, _footer)

## The footer has not been measured on the first idle frame, so the first fit can hand the scroll more room than the
## screen has and the last rows (Game Center, the nudges) end up below the bottom edge. Fit again once settled.
func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_refit()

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
	var sc := DragScroll.new()
	var outer := p.body()
	outer.add_child(sc)
	cc.add_child(p)
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 10)
	b.custom_minimum_size = Vector2(840, 0)
	sc.add_child(b)
	b.add_child(UI.label(Loc.t("settings.title"), "title"))
	for key in ["music", "sfx", "haptics", "reduced_motion"]:
		var row := HBoxContainer.new()
		var l := UI.label(Loc.t("settings." + key), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var tb := DButton.make(Loc.t("settings.on") if Game.settings[key] else Loc.t("settings.off"), "primary" if Game.settings[key] else "secondary", Vector2(180, 68))
		tb.pressed.connect(func(): Game.set_setting(key, not Game.settings[key]); _build())
		row.add_child(tb)
		b.add_child(row)
	for vkey in ["music_vol", "sfx_vol"]:
		var vr := HBoxContainer.new()
		var vl := UI.label(Loc.t("settings." + vkey), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
		vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vr.add_child(vl)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.1
		sl.value = float(Game.settings.get(vkey, 0.5 if vkey == "music_vol" else 0.9))
		sl.custom_minimum_size = Vector2(380, 64)
		_style_slider(sl)
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sl.value_changed.connect(func(v: float):
			Game.settings[vkey] = v
			Game.apply_settings()
			if vkey == "sfx_vol": Sfx.play("select"))
		sl.drag_ended.connect(func(_c: bool): Game.save_now())
		vr.add_child(sl)
		b.add_child(vr)
	var tr := HBoxContainer.new()
	var tl := UI.label(Loc.t("settings.time_of_day"), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.add_child(tl)
	var cur := Lighting.mode_setting()
	var tb2 := DButton.make(Loc.t("tod." + cur), "primary" if cur != "auto" else "secondary", Vector2(260, 68))
	tb2.pressed.connect(func():
		var nxt: String = Lighting.MODES[(Lighting.MODES.find(cur) + 1) % Lighting.MODES.size()]
		Game.set_setting("time_of_day", nxt)
		_build())
	tr.add_child(tb2)
	b.add_child(tr)
	# Game Center: off until the player says so, and the only thing that ever asks Apple who they are.
	var gr := HBoxContainer.new()
	var gl := UI.label(Loc.t("settings.game_center"), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gr.add_child(gl)
	var gb := DButton.make(Loc.t(Platform.status_key()) if Platform.is_enabled() else Loc.t("settings.off"),
		"primary" if Platform.is_signed_in() else "secondary", Vector2(240, 68))
	gb.disabled = not Platform.available()
	gb.pressed.connect(func(): Platform.set_enabled(not Platform.is_enabled()); _build())
	gr.add_child(gb)
	b.add_child(gr)
	# Come-back nudges: two at most, quiet hours, and nothing to do with the garden's own timers.
	var nr := HBoxContainer.new()
	var nl := UI.label(Loc.t("settings.nudges"), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nr.add_child(nl)
	var nb := DButton.make(Loc.t(Notify.status_key()), "primary" if Notify.permission() == "granted" else "secondary", Vector2(240, 68))
	nb.disabled = not Notify.can_ask()      # the same gate as the card: nowhere to deliver a nudge, nothing to offer
	nb.pressed.connect(func():
		match Notify.permission():
			"granted": Notify.disable()
			"denied": Notify.open_system_settings()
			_: Notify.enable()
		_build())
	nr.add_child(nb)
	b.add_child(nr)
	var lr := HBoxContainer.new()
	var ll := UI.label(Loc.t("settings.language"), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lr.add_child(ll)
	# one row that shows the current language and opens the list. The name comes from the manifest and so does the
	# list, so a new language is still one file and one line, however many languages there are.
	var lang_btn := DButton.make(Locales.display_name(Game.settings.locale), "secondary", Vector2(260, 68))
	lang_btn.pressed.connect(_choose_language)
	lr.add_child(lang_btn)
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
	outer.add_child(rr)
	_sc = sc
	_rows = b
	_footer = rr
	_fit_scroll.call_deferred(sc, b, rr)
	_settle.call_deferred()

## The language list, built from the manifest. Tapping one switches the game and closes settings.
func _choose_language() -> void:
	for c in get_children():
		if c is CenterContainer:
			c.queue_free()
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var p := DPanel.new("card", 30)
	cc.add_child(p)
	var b := p.body()
	b.custom_minimum_size = Vector2(520, 0)
	b.add_theme_constant_override("separation", 10)
	b.add_child(UI.label(Loc.t("settings.language"), "title"))
	for e in Locales.entries():
		var code: String = e.code
		var lb := DButton.make(Locales.display_name(code), "primary" if Game.settings.locale == code else "secondary", Vector2(460, 78))
		lb.pressed.connect(func():
			Game.set_setting("locale", code)
			language_changed.emit())
		b.add_child(lb)
	var back := DButton.make(Loc.t("ui.cancel"), "secondary", Vector2(460, 78))
	back.pressed.connect(_build)
	b.add_child(back)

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


func _style_slider(sl: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#cdbf9f")
	track.set_corner_radius_all(8)
	track.content_margin_top = 8
	track.content_margin_bottom = 8
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#6f9a5a")
	fill.set_corner_radius_all(8)
	fill.content_margin_top = 8
	fill.content_margin_bottom = 8
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var d := Vector2(x - 23.5, y - 23.5).length()
			if d <= 22.0:
				img.set_pixel(x, y, Color("#3b3a33") if d > 18.5 else Color("#fbf6e6"))
	var tex := ImageTexture.create_from_image(img)
	sl.add_theme_icon_override("grabber", tex)
	sl.add_theme_icon_override("grabber_highlight", tex)
	sl.add_theme_icon_override("grabber_disabled", tex)
