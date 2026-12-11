extends Node
## LocalizationService: string lookup by key, locale switching, RTL flag and fonts.
## Gameplay code never contains final UI strings; everything goes through Loc.t("key").
## The languages themselves live in data/i18n/locales.json (see Locales): this service reads that manifest, so a
## new language never needs a code change.

var locale := ""
var tables: Dictionary = {}
var font_main: FontFile
var ui_theme: Theme
signal locale_changed

func _ready() -> void:
	for l in Locales.codes():
		var d = Content.read_json("res://data/i18n/%s.json" % l)
		tables[l] = d if d != null else {}
		if d == null:
			push_warning("locale %s is in the manifest but data/i18n/%s.json did not load" % [l, l])
	font_main = load("res://assets/fonts/PatrickHand-Regular.ttf")
	var fallbacks := []
	for l in Locales.codes():
		var path := Locales.font_path(l)
		if path == "":
			continue
		var f = load(path)
		if f is FontFile:
			f.fallbacks = []
			fallbacks.append(f)
	font_main.fallbacks = fallbacks      # any language's letters render inside the default face
	if locale == "":
		locale = Locales.primary()
	_build_theme()

func _build_theme() -> void:
	ui_theme = Theme.new()
	var f: Font = font_main
	var path := Locales.font_path(locale)
	if path != "":
		# separate copies so the two fonts never fall back to each other (cyclic fallback)
		var own: FontFile = load(path).duplicate()
		var latin: FontFile = load("res://assets/fonts/PatrickHand-Regular.ttf").duplicate()
		latin.fallbacks = []
		own.fallbacks = [latin]
		f = own
	ui_theme.default_font = f
	ui_theme.default_font_size = 32

## Adds OTA strings. Never overrides a built-in key.
func add_strings(l: String, extra: Dictionary) -> void:
	if not tables.has(l):
		return
	for k in extra:
		if not tables[l].has(k):
			tables[l][k] = extra[k]

func is_rtl() -> bool:
	return Locales.is_rtl(locale)

func set_locale(l: String) -> void:
	if not Locales.has(l):
		push_warning("locale %s is not in data/i18n/locales.json: keeping %s" % [l, Locales.primary()])
		l = Locales.primary()
	if l == locale:
		return      # unchanged: a volume slider tick must not rebuild the theme or re-plan the pending nudges
	locale = l
	if font_main != null:
		_build_theme()
	locale_changed.emit()

## Translate a key; `{name}` placeholders are replaced from args. Missing keys fall back to the primary language,
## and a key missing there too returns the key itself (so gaps are visible; tests/test_i18n.gd catches them).
func t(key: String, args: Dictionary = {}) -> String:
	var table: Dictionary = tables.get(locale, tables.get(Locales.primary(), {}))
	var s: String = table.get(key, tables.get(Locales.primary(), {}).get(key, key))
	for k in args:
		s = s.replace("{%s}" % k, str(args[k]))
	return s

func has_key(key: String) -> bool:
	return tables.get(Locales.primary(), {}).has(key)
