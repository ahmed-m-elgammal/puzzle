class_name ShareCard
extends Control
## The picture that leaves the game: a portrait card (1080 x 1920) holding the garden full width at the top,
## the game's name in both languages, the words App Store and the App Store listing's own name, drawn with
## the same Doodle primitives as every screen. Portrait because it is going to a story or a chat, and the
## store line because the friend who receives it is the only free install channel this game has.

const SIZE := Vector2i(1080, 1920)
## The big title is the game's own name and the small line under it is the App Store listing's name. They
## disagree today on purpose: the listing is still "Cozy Puzzle: Little Lines" and the rename to "Little Lines"
## lands with the next version. When it does, change `listing` (and the store line if it moves) so the two agree.

var garden: Texture2D
var title_en := ""
var title_ar := ""
var store_line := ""
var listing := ""
var font_main: Font
var font_ar: Font

func _draw() -> void:
	var vp := Vector2(SIZE)
	Doodle.draw_paper(self, Rect2(Vector2.ZERO, vp))
	var photo := Rect2(0, 0, vp.x, 608)
	if garden != null:
		draw_texture_rect(garden, photo, false)
	else:
		Doodle.shape(self, Doodle.rect_pts(photo), "paper_dark", 4.0, 4.0)
	# The picture is a photograph pinned to the page: one inked line under it, then paper.
	Doodle.line(self, Vector2(0, photo.end.y), Vector2(vp.x, photo.end.y), Doodle.col("ink", 0.8), 6.0, 7.0)
	_sprig(Vector2(120, 700), 1.0)
	_sprig(Vector2(vp.x - 120, 700), -1.0)
	_centered(title_en, 810, 132, "ink", font_main)
	_centered(title_ar, 940, 88, "pencil", font_ar)
	Doodle.stroke(self, PackedVector2Array([Vector2(vp.x / 2 - 240, 1000), Vector2(vp.x / 2 + 240, 1000)]),
		false, Doodle.col("pencil", 0.8), 5.0, 11.0)
	_centered(store_line, 1110, 62, "leaf_dark", font_main)
	ItemArt.draw(self, "flowerpot", "rose", Vector2(vp.x / 2, 1330), 300.0, 9.0)
	_centered(listing, 1700, 44, "pencil", font_main, 0.75)

func _centered(text: String, baseline: float, size: int, token: String, font: Font, alpha: float = 1.0) -> void:
	if text == "":
		return
	var f: Font = font if font != null else get_theme_default_font()
	draw_string(f, Vector2(0, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, size, Doodle.col(token, alpha))

## Two little pencil leaves under the photograph, so the paper below it is not blank.
func _sprig(c: Vector2, dir: float) -> void:
	Doodle.line(self, c, c + Vector2(70 * dir, 54), Doodle.col("leaf_dark", 0.7), 5.0, 13.0)
	Doodle.shape(self, Doodle.ellipse_pts(c + Vector2(38 * dir, 24), 30, 15, 14), "leaf", 15.0, 3.0)
	Doodle.line(self, c, c + Vector2(26 * dir, 64), Doodle.col("leaf_dark", 0.55), 4.0, 17.0)
