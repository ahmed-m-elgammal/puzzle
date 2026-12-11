extends RefCounted
## The other half of test_i18n: a player-visible string must come from data/i18n/*.json, never from a literal in the
## UI code. test_i18n catches a Loc.t("key") that does not exist; this catches a string that never got a key at all.
##
## WHAT IS CHECKED: every string literal that reaches a text-bearing property or a text constructor in src/ui and
## src/app, that is
##     .text = / .placeholder_text = / .tooltip_text =
##     UI.label(...)  first argument
##     DButton.make(...)  first argument
##     draw_string(...) / draw_multiline_string(...)  third argument (the text)
##
## WHAT IS ALLOWED: a literal inside a Loc.t(...) call (its key is test_i18n's job), an empty literal, a key handed to
## .get()/.has() or compared with ==, a one-character symbol drawn as an icon ("?", "!"), and glue that carries no
## words once format specifiers are removed, such as "%d / %d", "x%d  %s" or " *". Anything else must be in ALLOWED
## below with a reason.
##
## IF THIS TEST FAILS: add the string to data/i18n/en.json (and every other language in data/i18n/locales.json), then
## use Loc.t("your.key") where the literal was. If the string is not really shown to a player, add it to ALLOWED with
## a one-line reason instead.
var t

## Literal -> why it is not translated. Keep this short; every entry is a string a player can see that is
## deliberately not translated.
const ALLOWED := {
	# The two pans of the fair-scales board are drawn where they are, and the letter names the pan rather than
	# reading as a word. Left as schematic markers in every language; revisit if Arabic should show its own letters.
	"L": "schematic marker on the left pan of the scales board",
	"R": "schematic marker on the right pan of the scales board",
}

const TARGETS := [
	{"re": "\\.text\\s*=", "arg": 0},
	{"re": "\\.placeholder_text\\s*=", "arg": 0},
	{"re": "\\.tooltip_text\\s*=", "arg": 0},
	{"re": "UI\\.label\\(", "arg": 1},
	{"re": "DButton\\.make\\(", "arg": 1},
	{"re": "draw_string\\(", "arg": 3},
	{"re": "draw_multiline_string\\(", "arg": 3},
]

var _spec := RegEx.new()      # format specifiers: %d, %s, %02.1f, %%
var _glue := RegEx.new()      # what is left of glue: spaces, punctuation, the multiplication sign
var _lit := RegEx.new()       # a plain double-quoted literal

func run() -> void:
	_spec.compile("%[-+ 0-9.]*[sdxXf%]")
	_glue.compile("^[\\s()/:×x.,\\-+*]*$")
	_lit.compile("\"([^\"]*)\"")
	var bad := []
	var scanned := 0
	for dir in ["res://src/ui", "res://src/app"]:
		_scan(dir, bad)
		scanned += 1
	for b in bad:
		print("  ", b)
	t.check(scanned == 2, "the UI sources were scanned")
	t.check(bad.is_empty(), "every player-visible string comes from the locale files (see the list above)")

func _scan(dir: String, bad: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gd"):
			continue
		var path := dir + "/" + f
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for i in lines.size():
			_check_line(path, i + 1, lines[i], bad)
	for d in DirAccess.get_directories_at(dir):
		_scan(dir + "/" + d, bad)

func _check_line(path: String, line_no: int, line: String, bad: Array) -> void:
	if line.strip_edges().begins_with("#"):
		return
	for target in TARGETS:
		var re := RegEx.new()
		re.compile(target.re)
		for m in re.search_all(line):
			var expr := ""
			if int(target.arg) == 0:
				expr = line.substr(m.get_end())
			else:
				expr = _arg(line, m.get_end() - 1, int(target.arg))
			var ex := _strip_loc(expr)
			for lm in _lit.search_all(ex):
				var s := lm.get_string(1)
				if _ok(s) or _is_key_or_symbol(ex, lm):
					continue
				bad.append("%s:%d  \"%s\"  is shown to a player but is not in the locale files. Add it to data/i18n/en.json (and ar.json, es.json) and use Loc.t(\"your.key\") here, or add it to ALLOWED in tests/test_ui_strings.gd with a reason." % [path, line_no, s])

## A literal that is not text at all: a dictionary key (.get("x"), .has("x"), "x":) or half of a comparison
## (kind == "garden"), or a single character drawn as a symbol rather than read as a word.
func _is_key_or_symbol(ex: String, lm: RegExMatch) -> bool:
	var before := ex.substr(0, lm.get_start()).strip_edges()
	var after := ex.substr(lm.get_end()).strip_edges()
	if before.ends_with(".get(") or before.ends_with(".has("):
		return true
	if before.ends_with("==") or before.ends_with("!="):
		return true
	if after.begins_with(":"):
		return true
	var s := lm.get_string(1)
	return s.length() == 1 and not s.is_valid_identifier()

func _ok(s: String) -> bool:
	if s.strip_edges() == "":
		return true
	if ALLOWED.has(s):
		return true
	return _glue.search(_spec.sub(s, "", true)) != null

## Removes every Loc.t(...) call, so the keys inside it are not mistaken for display literals.
func _strip_loc(s: String) -> String:
	var out := ""
	var i := 0
	while i < s.length():
		var at := s.find("Loc.t(", i)
		if at < 0:
			out += s.substr(i)
			break
		out += s.substr(i, at - i)
		var depth := 0
		var j := at + 5
		while j < s.length():
			var c := s[j]
			if c == "(":
				depth += 1
			elif c == ")":
				depth -= 1
				if depth == 0:
					j += 1
					break
			j += 1
		i = j
	return out

## The n-th argument of the call whose opening bracket is at `open_at`.
func _arg(s: String, open_at: int, n: int) -> String:
	var depth := 0
	var cur := 1
	var start := open_at + 1
	var end := s.length()
	for i in range(open_at, s.length()):
		var c := s[i]
		if c == "(":
			depth += 1
		elif c == ")":
			depth -= 1
			if depth == 0:
				end = i
				break
		elif c == "," and depth == 1:
			if cur == n:
				end = i
				break
			cur += 1
			start = i + 1
	return s.substr(start, end - start) if cur == n else ""
