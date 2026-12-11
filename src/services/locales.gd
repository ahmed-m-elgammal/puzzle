class_name Locales
extends RefCounted
## The locale manifest. data/i18n/locales.json is the only place a language is declared: adding a language is a
## new data/i18n/<code>.json plus one entry in that file, and no source file changes.
##
## Entry fields:
##   code           the locale code, and the name of its string file (data/i18n/<code>.json)
##   name           the language's own name, shown on the settings button, so no display name lives in code
##   direction      "ltr" or "rtl"; drives the layout flip
##   font           a font path to typeset this language in, or "" for the default hand-written face
##   order          where the settings picker shows it, low to high
##   letter_joining true when the word garden's letter tiles are joined letters (Arabic) rather than separate ones
## Top level:
##   primary        the language the game falls back to when a key or a whole file is missing
##
## A manifest that is missing or malformed falls back to the primary language and says so in the log. There is no
## second copy of the language list anywhere in code, by design.

const PATH := "res://data/i18n/locales.json"
const FALLBACK := "en"          # only for an unreadable manifest; this is a single language, never a list

static var _entries: Array = []
static var _primary := FALLBACK
static var _loaded := false

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var d = _read_json(PATH)
	if not (d is Dictionary) or not (d.get("locales") is Array) or (d.locales as Array).is_empty():
		push_warning("locale manifest %s is missing or malformed: falling back to %s" % [PATH, FALLBACK])
		_entries = [_entry(FALLBACK, FALLBACK, "ltr", "", 0, false)]
		_primary = FALLBACK
		return
	var list := []
	for e in d.locales:
		if not (e is Dictionary) or str(e.get("code", "")) == "":
			push_warning("locale manifest entry without a code: skipped")
			continue
		list.append(_entry(str(e.code), str(e.get("name", e.code)), str(e.get("direction", "ltr")),
			str(e.get("font", "")), int(e.get("order", 100)), bool(e.get("letter_joining", false))))
	if list.is_empty():
		push_warning("locale manifest %s lists no usable language: falling back to %s" % [PATH, FALLBACK])
		_entries = [_entry(FALLBACK, FALLBACK, "ltr", "", 0, false)]
		_primary = FALLBACK
		return
	list.sort_custom(func(a, b): return int(a.order) < int(b.order))
	_entries = list
	_primary = str(d.get("primary", FALLBACK))
	if not codes().has(_primary):
		push_warning("locale manifest primary %s is not listed: using %s" % [_primary, codes()[0]])
		_primary = codes()[0]

static func _entry(code: String, name: String, direction: String, font: String, order: int, joining: bool) -> Dictionary:
	return {"code": code, "name": name, "direction": "rtl" if direction == "rtl" else "ltr",
		"font": font, "order": order, "letter_joining": joining}

static func _read_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var txt := f.get_as_text()
	f.close()
	var p := JSON.new()
	if p.parse(txt) != OK:
		push_warning("locale manifest %s is not valid JSON: %s" % [path, p.get_error_message()])
		return null
	return p.data

## Every language, in picker order.
static func entries() -> Array:
	_load()
	return _entries

## Every locale code, in picker order. This is what the loader and the content pipeline iterate.
static func codes() -> Array:
	_load()
	return _entries.map(func(e): return str(e.code))

static func has(code: String) -> bool:
	return codes().has(code)

static func primary() -> String:
	_load()
	return _primary

static func entry(code: String) -> Dictionary:
	_load()
	for e in _entries:
		if str(e.code) == code:
			return e
	return {}

## The language's own name for its settings button.
static func display_name(code: String) -> String:
	var e := entry(code)
	return str(e.get("name", code))

static func is_rtl(code: String) -> bool:
	return str(entry(code).get("direction", "ltr")) == "rtl"

static func font_path(code: String) -> String:
	return str(entry(code).get("font", ""))

static func letter_joining(code: String) -> bool:
	return bool(entry(code).get("letter_joining", false))

## Tests and tools that edit the manifest on disk call this so the next read sees the change.
static func reload() -> void:
	_loaded = false
	_entries = []
	_primary = FALLBACK
