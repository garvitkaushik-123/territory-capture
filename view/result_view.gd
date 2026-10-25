# Post-match screen drawn like the original's: radial blue background, XP bar, the country piece with the cleared part in pink,
# a percent bubble at the edge of the cleared part, the country flag on a pole, the skin on its shadow and the green "+10%" / "No, thanks" buttons.
# Layout measured from tests/golden/Q_death_result/after_b.png (1080x2424).
class_name ResultView
extends RefCounted

const BOX := Rect2(131, 905, 880, 505)
const BONUS_BTN := Rect2(266, 2040, 545, 185)
const NO_THANKS := Rect2(300, 2250, 480, 100)
const BONUS_POINTS := 10.0
const NAVY := Color("0d2a8c")

static func _t(n: String) -> Texture2D:
	return UI.tex(n)

static func _txt(ci: CanvasItem, t: String, c: Vector2, size: int, col := Color.WHITE, outline := 10, line := NAVY) -> void:
	var f := UI.font()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := c - Vector2(w * 0.5, -size * 0.35)
	ci.draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, line)
	ci.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

# green rewarded-style button; icon_name optional sprite right of the text, video badge in the corner
static func green_button(ci: CanvasItem, r: Rect2, text: String, icon_name := "", badge := true) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color("1f7a2a")
	st.set_corner_radius_all(48)
	st.border_color = NAVY
	st.set_border_width_all(6)
	ci.draw_style_box(st, r)
	var top := StyleBoxFlat.new()
	top.bg_color = Color("86ee3c")
	top.set_corner_radius_all(40)
	ci.draw_style_box(top, Rect2(r.position + Vector2(8, 8), r.size - Vector2(16, 30)))
	var hi := StyleBoxFlat.new()
	hi.bg_color = Color("b4f77a")
	hi.set_corner_radius_all(30)
	ci.draw_style_box(hi, Rect2(r.position + Vector2(24, 14), Vector2(r.size.x - 48, r.size.y * 0.28)))
	var cx := r.get_center().x - (40.0 if icon_name != "" else 0.0)
	_txt(ci, text, Vector2(cx, r.position.y + r.size.y * 0.46), 74)
	if icon_name != "":
		ci.draw_texture_rect(_t(icon_name), Rect2(Vector2(r.end.x - 170, r.position.y + 28), Vector2(100, 100)), false)
	if badge:
		var b := Rect2(r.end.x - 60, r.position.y - 38, 90, 90)
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color.WHITE
		bs.set_corner_radius_all(18)
		bs.border_color = NAVY
		bs.set_border_width_all(5)
		ci.draw_set_transform(b.get_center(), 0.17, Vector2.ONE)
		ci.draw_style_box(bs, Rect2(-b.size * 0.5, b.size))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-14, -22), Vector2(-14, 22), Vector2(26, 0)]), Color("1f8bff"))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func draw(ci: CanvasItem, data: Dictionary, skin: String, size: Vector2, match_pct: float) -> void:
	var cid := World.current(data)
	var pr := Save.progress(data, cid)
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color("0a5ae6"))
	ci.draw_texture_rect(_t("main_menu_radial"), Rect2(Vector2.ZERO, size), false, Color(0.62, 0.78, 1.0))
	var tile := _t("character_selection_bg")
	for yy in range(1100, int(size.y), 512):
		for xx in range(0, int(size.x), 512):
			ci.draw_texture_rect(tile, Rect2(xx, yy, 512, 512), false, Color(1, 1, 1, 0.16))
	# XP bar
	var r := Rect2(97, 236, 871, 60)
	ci.draw_style_box(UI.bar_style("fill_bar_fill", Color("1522c4")), r)
	var xp := Hud.xp_fraction(match_pct)
	if xp > 0.0:
		ci.draw_style_box(UI.bar_style("fill_bar_fill", Color("5b57e6")), UI.fraction_rect(r, xp))
	ci.draw_style_box(UI.bar_style("fill_bar_outline", Color("0d1670")), r)
	_txt(ci, "%d%%" % int(match_pct), Vector2(r.position.x + 60, r.position.y + 28), 40, Color.WHITE, 8)
	# country piece
	var g := HomeView._country(ci, cid, pr, BOX)
	if not g.is_empty():
		var bb: Rect2 = g.bb
		# flag on a pole near the east end of the country
		var pole := Vector2(bb.end.x - 150, bb.position.y + bb.size.y * 0.72)
		ci.draw_line(pole, pole + Vector2(0, -150), Color("ffd814"), 12.0)
		HomeView.draw_flag(ci, cid, Rect2(pole + Vector2(8, -150), Vector2(124, 72)))
		var cen := Vector2(bb.position.x + bb.size.x * 0.46, bb.position.y + bb.size.y * 0.30)
		ci.draw_set_transform(cen + Vector2(0, 140), 0.0, Vector2(1.0, 0.2))
		ci.draw_circle(Vector2.ZERO, 150, Color(0.62, 0.62, 0.78, 0.85))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		ci.draw_texture_rect(Skins.preview(skin), Rect2(cen - Vector2(160, 190), Vector2(320, 320)), false)
		# percent bubble under the map piece at the edge of the cleared part (drawn last so the skin shadow never hides it)
		var bub := Rect2(Vector2(clampf(g.cut_x - 68, 40, 900), bb.end.y + 30), Vector2(136, 70))
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color("f4fbff")
		bs.set_corner_radius_all(34)
		bs.border_color = NAVY
		bs.set_border_width_all(5)
		ci.draw_style_box(bs, bub)
		ci.draw_colored_polygon(PackedVector2Array([bub.position + Vector2(52, 2), bub.position + Vector2(68, -20), bub.position + Vector2(84, 2)]), Color("f4fbff"))
		_txt(ci, "%d%%" % int(pr), bub.get_center(), 44, NAVY, 0, NAVY)
	green_button(ci, BONUS_BTN, "+10%", "icon_paint")
	_txt(ci, "No, thanks", NO_THANKS.get_center(), 62)
