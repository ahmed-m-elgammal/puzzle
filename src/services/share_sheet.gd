extends Node
## ShareSheet: hands a picture of the garden to the phone's own share sheet, so it can go to a friend in
## WhatsApp or into Photos. The native side is the pinned GMP Share plugin (v5.0, the line that still
## supports Godot 4.3); its script is loaded at runtime, so a build without the addon simply has no sheet
## and the button is never drawn.
##
## What leaves the game is drawn by src/ui/share/share_card.gd: portrait, the garden, the game's name and
## the words App Store, because a picture sent to a friend is the only free way this game is found.

const ADDON_SCRIPT := "res://addons/SharePlugin/Share.gd"
const PLUGIN_SINGLETON := "SharePlugin"
const OUT_DIR := "user://share"

var plugin: Node = null

func _ready() -> void:
	# No native side (editor, desktop, web): there is no sheet to talk to, and the plugin's own node would
	# only log that its singleton is missing.
	if not Engine.has_singleton(PLUGIN_SINGLETON):
		return
	if not ResourceLoader.exists(ADDON_SCRIPT):
		return
	var script: Script = load(ADDON_SCRIPT)
	if script == null:
		return
	plugin = script.new()
	if plugin == null:
		return
	plugin.name = "ShareSheetPlugin"
	add_child(plugin)

## True when something real is behind the button: the plugin on a phone, or the browser's own download.
func available() -> bool:
	if OS.has_feature("web"):
		return true
	return plugin != null and Engine.has_singleton(PLUGIN_SINGLETON)

## Hands `img` to the sheet. "" means it went out; anything else is the i18n key of the one line shown.
func share_image(img: Image, subject: String = "") -> String:
	if img == null or img.is_empty():
		return "share.failed"
	if OS.has_feature("web"):
		_download(img)
		return ""
	if plugin == null or not Engine.has_singleton(PLUGIN_SINGLETON):
		return "share.failed"
	var path := _write_png(img)
	if path == "":
		return "share.failed"
	plugin.call("share_image", path, Loc.t("game.name_en"), subject, Loc.t("share.message"))
	return ""

## The plugin opens the file itself, so it gets an absolute path: a user:// path is only a name to it.
func _write_png(img: Image) -> String:
	if not DirAccess.dir_exists_absolute(OUT_DIR):
		DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var path := OUT_DIR.path_join("garden-%d.png" % int(Time.get_unix_time_from_system()))
	if img.save_png(path) != OK:
		return ""
	return ProjectSettings.globalize_path(path)

## The web build has no sheet: the same picture is handed to the browser as a download instead.
func _download(img: Image) -> void:
	var b64 := Marshalls.raw_to_base64(img.save_png_to_buffer())
	JavaScriptBridge.eval("(function(){var a=document.createElement('a');a.href='data:image/png;base64,%s';a.download='little-lines-garden.png';document.body.appendChild(a);a.click();a.remove();})()" % b64)
