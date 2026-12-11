@tool
extends EditorPlugin
## Keeps the iOS language declaration derived from data/i18n/locales.json.
##
## Godot 4.3 has no virtual for this: an export plugin adds plist content by calling add_ios_plist_content() from
## _export_begin, and the iOS exporter appends whatever was added to the generated Info.plist. The App Store reads
## its Languages line out of that plist, so writing it here rather than into the preset keeps the manifest the only
## place a language is declared: add a locale there, export, and the store follows.
##
## Editor-only. The game itself never loads this, and no other platform is touched.

const MANIFEST := "res://data/i18n/locales.json"

var _export_plugin: Localizations

func _enter_tree() -> void:
	_export_plugin = Localizations.new()
	add_export_plugin(_export_plugin)

func _exit_tree() -> void:
	remove_export_plugin(_export_plugin)
	_export_plugin = null

class Localizations extends EditorExportPlugin:
	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformIOS

	func _get_name() -> String:
		return "LocaleManifest"

	func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
		var content := _plist_content()
		if content == "":
			push_warning("LocaleManifest: %s is unreadable, so the iOS build declares no languages" % MANIFEST)
			return
		add_ios_plist_content(content)

	func _plist_content() -> String:
		var codes := _codes()
		if codes.is_empty():
			return ""
		var out := "<key>CFBundleLocalizations</key>\n<array>\n"
		for c in codes:
			out += "<string>%s</string>\n" % c
		out += "</array>\n"
		# The primary language, exactly as the language picker treats it.
		out += "<key>CFBundleDevelopmentRegion</key>\n<string>%s</string>\n" % codes[0]
		return out

	## The manifest's own order, primary first. Same reading as src/services/locales.gd, kept separate because an
	## editor plugin cannot rely on an autoload being there at export time.
	func _codes() -> Array:
		var txt := FileAccess.get_file_as_string(MANIFEST)
		if txt == "":
			return []
		var d = JSON.parse_string(txt)
		if not (d is Dictionary):
			return []
		var out := []
		var primary := str(d.get("primary", ""))
		if primary != "":
			out.append(primary)
		for entry in d.get("locales", []):
			var code := str((entry as Dictionary).get("code", ""))
			if code != "" and not out.has(code):
				out.append(code)
		return out
