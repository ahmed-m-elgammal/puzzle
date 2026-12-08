extends Node
## LocalizationService: string lookup by key, locale switching, RTL flag and fonts.
## Gameplay code never contains final UI strings; everything goes through Loc.t("key").

var locale := "en"
var tables: Dictionary = {}
var font_main: FontFile
var font_ar: FontFile
var ui_theme: Theme
signal locale_changed

func _ready() -> void:
	for l in ["en", "ar"]:
		var d = Content.read_json("res://data/i18n/%s.json" % l)
		tables[l] = d if d != null else {}
	font_main = load("res://assets/fonts/PatrickHand-Regular.ttf")
	font_ar = load("res://assets/fonts/NotoNaskhArabic.ttf")
	font_main.fallbacks = [font_ar]
	_build_theme()

func _build_theme() -> void:
	ui_theme = Theme.new()
	var f: Font = font_ar if locale == "ar" else font_main
	if locale == "ar":
		# separate copies so the two fonts never fall back to each other (cyclic fallback)
		var latin: FontFile = load("res://assets/fonts/PatrickHand-Regular.ttf").duplicate()
		latin.fallbacks = []
		var ar_ui: FontFile = font_ar.duplicate()
		ar_ui.fallbacks = [latin]
		f = ar_ui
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
	return locale == "ar"

func set_locale(l: String) -> void:
	if not tables.has(l):
		return
	if l == locale:
		return      # unchanged: a volume slider tick must not rebuild the theme or re-plan the pending nudges
	locale = l
	_build_theme()
	locale_changed.emit()

## Translate a key; `{name}` placeholders are replaced from args. Missing keys return the key itself
## (so gaps are visible) and are caught by tests/test_i18n.gd.
func t(key: String, args: Dictionary = {}) -> String:
	var s: String = tables.get(locale, {}).get(key, tables["en"].get(key, key))
	for k in args:
		s = s.replace("{%s}" % k, str(args[k]))
	return s

func has_key(key: String) -> bool:
	return tables["en"].has(key)
