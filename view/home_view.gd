# Home screen drawn at the original's layout (1080x2424). Positions measured from the golden main-menu screenshot
# (tests/golden/005_main_menu_donut.png); sprites are the original's (assets/*.png, assets/ui_crops/*.png).
class_name HomeView
extends RefCounted

const PLAY_C := Vector2(540, 2226)
const PLAY_R := 163.0
const SKINS_C := Vector2(290, 2298)
const SHOP_C := Vector2(102, 2295)
const GEAR_RECT := Rect2(900, 175, 125, 125)
const COUNTRY_TAP := Rect2(120, 730, 840, 650)
const COUNTRY_BOX := Rect2(131, 944, 816, 417)
const NAVY := Color("0d2a8c")
const PILL := Color("2342a0")

static func country_short(label: String) -> String:
	if label.length() <= 14:
		return label
	var words := label.split(" ")
	if words.size() < 3:
		return label
	var out := ""
	for w in words:
		if w.to_lower() in ["of", "the", "and"]:
			continue
		out += w.substr(0, 1).to_upper()
	return out

static func _t(name: String) -> Texture2D:
	return UI.tex(name)

static func _text_c(ci: CanvasItem, txt: String, center: Vector2, size: int, col := Color.WHITE, outline := 10, line := NAVY) -> void:
	var f := UI.font()
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := center - Vector2(w * 0.5, -size * 0.35)
	ci.draw_string_outline(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, line)
	ci.draw_string(f, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

static func _pill(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(int(r.size.y * 0.5))
	ci.draw_style_box(s, r)

# map polygon (y up) fitted into box, y flipped
static func fit_outline(poly: PackedVector2Array, box: Rect2) -> PackedVector2Array:
	var bb := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		bb = bb.expand(p)
	var s := minf(box.size.x / bb.size.x, box.size.y / bb.size.y)
	var off := box.position + (box.size - bb.size * s) * 0.5
	var out := PackedVector2Array()
	for p in poly:
		out.append(off + Vector2((p.x - bb.position.x) * s, (bb.end.y - p.y) * s))
	return out

static func _clean(poly: PackedVector2Array) -> Array:
	if Geometry2D.triangulate_polygon(poly).size() >= 3:
		return [poly]
	var out: Array = []
	for q in Geometry2D.offset_polygon(poly, 0.0):
		if not Geometry2D.is_polygon_clockwise(q) and Geometry2D.triangulate_polygon(q).size() >= 3:
			out.append(q)
	return out

static func _fill_polys(ci: CanvasItem, polys: Array, col: Color, shift := Vector2.ZERO) -> void:
	for p in polys:
		var q: PackedVector2Array = p
		if shift != Vector2.ZERO:
			q = PackedVector2Array()
			for v in p:
				q.append(v + shift)
		ci.draw_colored_polygon(q, col)

static func _country(ci: CanvasItem, cid: String, progress: float, box := COUNTRY_BOX) -> Dictionary:
	var raw := PackedVector2Array()
	for p in World.country(cid).map_outline:
		raw.append(Vector2(p[0], p[1]))
	if raw.size() < 3:
		return {}
	var poly := fit_outline(raw, box)
	var whole := _clean(poly)
	# extrusion below the map piece, then the top face, then the cleared (pink) part from the left
	_fill_polys(ci, whole, Color("87b6e8"), Vector2(0, 16))
	_fill_polys(ci, whole, Color("f4fbff"))
	var bb := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		bb = bb.expand(p)
	var cut_x := bb.position.x + bb.size.x * clampf(progress / 100.0, 0.0, 1.0)
	if progress > 0.0:
		var left := PackedVector2Array([Vector2(bb.position.x - 50, bb.position.y - 50), Vector2(cut_x, bb.position.y - 50), Vector2(cut_x, bb.end.y + 50), Vector2(bb.position.x - 50, bb.end.y + 50)])
		var part: Array = []
		for w in whole:
			part.append_array(Geometry2D.intersect_polygons(w, left))
		var pink_polys: Array = part.filter(func(x): return not Geometry2D.is_polygon_clockwise(x))
		_fill_polys(ci, pink_polys, Color("e08aa8"), Vector2(0, 16))
		_fill_polys(ci, pink_polys, Color("ffadc8"))
	return {"bb": bb, "cut_x": cut_x}

static func draw(ci: CanvasItem, data: Dictionary, size: Vector2) -> void:
	# background: radial cyan centre fading to deep blue
	ci.draw_texture_rect(_t("main_menu_radial"), Rect2(Vector2.ZERO, size), false)
	# --- top bar
	ci.draw_texture(_t("ui_crops/avatar"), Vector2(50, 175))
	currency_bar(ci)
	ci.draw_texture(_t("ui_crops/gear"), Vector2(912, 182))
	if data.get("mute", false):
		ci.draw_line(Vector2(925, 195), Vector2(1000, 275), Color("e8213a"), 10.0)
	ci.draw_texture(_t("ui_crops/noads_badge"), Vector2(878, 330))
	# --- country piece with progress capsule
	var cid := World.current(data)
	var pr := Save.progress(data, cid)
	_country(ci, cid, pr)
	var label := country_short(World.country(cid).label)
	_text_c(ci, label, Vector2(538, 745), 58 if label.length() < 12 else 40)
	var cap := Rect2(335, 762, 405, 112)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("eaf8ff")
	box.set_corner_radius_all(56)
	box.border_color = Color("1a3a9a")
	box.set_border_width_all(5)
	ci.draw_style_box(box, cap)
	var inner := Rect2(cap.position + Vector2(16, 18), cap.size - Vector2(72, 36))
	_pill(ci, inner, Color("0d2a8c"))
	if pr > 0.0:
		var fr := Rect2(inner.position, Vector2(maxf(inner.size.y, inner.size.x * pr / 100.0), inner.size.y))
		_pill(ci, fr, Color("ffadc8"))
	_text_c(ci, "%d%%" % int(pr), inner.get_center() + Vector2(20, 0), 54, Color.WHITE, 8)
	var fl := Rect2(668, 790, 96, 56)
	ci.draw_rect(fl.grow(4), Color("17338f"))
	draw_flag(ci, cid, fl)
	# --- skin with shadow
	ci.draw_set_transform(Vector2(541, 1176), 0.0, Vector2(1.0, 0.2))
	ci.draw_circle(Vector2.ZERO, 145, Color(0.62, 0.62, 0.78, 0.85))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_texture_rect(Skins.preview(data.skin), Rect2(538 - 265, 1030 - 265, 530, 530), false)
	nav_bar(ci, size, "home")

static func currency_bar(ci: CanvasItem, coins := 0, gems := 0) -> void:
	_pill(ci, Rect2(270, 208, 262, 68), PILL)
	_pill(ci, Rect2(582, 208, 264, 68), PILL)
	ci.draw_texture_rect(_t("icon_coin_header"), Rect2(237, 188, 100, 100), false)
	ci.draw_texture_rect(_t("icon_gem_header"), Rect2(548, 183, 108, 108), false)
	ci.draw_texture(_t("ui_crops/plus"), Vector2(300, 243))
	ci.draw_texture(_t("ui_crops/plus"), Vector2(612, 243))
	_text_c(ci, str(coins), Vector2(430, 241), 48)
	_text_c(ci, str(gems), Vector2(745, 241), 48)

const TAB_SKINS := Rect2(181, 2214, 219, 210)
const TAB_WORLD := Rect2(866, 2214, 214, 210)
const HOME_SMALL_C := Vector2(540, 2273)
const WORLD_C := Vector2(975, 2299)
const TAB_BLUE := Color("2c6ee8")

# bottom navigation (shop, skins, home/play, missions (locked), world). sel: home | skins | world
static func nav_bar(ci: CanvasItem, size: Vector2, sel: String) -> void:
	ci.draw_rect(Rect2(0, 2217, size.x, size.y - 2217), Color("dbeafb"))
	ci.draw_rect(Rect2(0, 2217, size.x, 90), Color("e8f3ff"))
	if sel == "skins":
		ci.draw_rect(TAB_SKINS, TAB_BLUE)
	elif sel == "world":
		ci.draw_rect(TAB_WORLD, TAB_BLUE)
	ci.draw_rect(Rect2(0, 2215, size.x, 5), NAVY)
	ci.draw_texture(_t("ui_crops/nav_shop"), Vector2(40, 2195))
	if sel == "skins":
		ci.draw_texture_rect(_t("icon_characters"), Rect2(SKINS_C + Vector2(-80, -112), Vector2(160, 160)), false)
		_text_c(ci, "Heroes", Vector2(290, 2345), 44, Color.WHITE, 8, Color("1a3a9a"))
	else:
		ci.draw_texture_rect(_t("icon_characters"), Rect2(SKINS_C - Vector2(62, 62), Vector2(124, 124)), false)
	ci.draw_texture(_t("ui_crops/lock"), Vector2(745, 2238))
	if sel == "world":
		ci.draw_texture(_t("ui_crops/globe"), Vector2(880, 2158))
		_text_c(ci, "World", Vector2(975, 2345), 44, Color.WHITE, 8, Color("1a3a9a"))
	else:
		ci.draw_texture(_t("ui_crops/globe_small"), Vector2(905, 2236))
	if sel == "home":
		ci.draw_circle(PLAY_C, PLAY_R + 7, NAVY)
		ci.draw_circle(PLAY_C, PLAY_R, Color("ffc21f"))
		ci.draw_circle(PLAY_C + Vector2(0, -8), PLAY_R - 12, Color("ffe812"))
		ci.draw_circle(PLAY_C + Vector2(-70, -60), 52, Color("fff27a", 0.55))
		ci.draw_circle(PLAY_C + Vector2(80, 70), 46, Color("fff27a", 0.45))
		ci.draw_texture_rect(_t("icon_play"), Rect2(PLAY_C + Vector2(-70, -100), Vector2(190, 190)), false)
	else:
		ci.draw_circle(HOME_SMALL_C, 124, NAVY)
		ci.draw_circle(HOME_SMALL_C, 117, Color("ffc21f"))
		ci.draw_circle(HOME_SMALL_C + Vector2(0, -6), 105, Color("ffe812"))
		ci.draw_circle(HOME_SMALL_C + Vector2(-48, -42), 34, Color("fff27a", 0.55))
		var g := _t("ui_crops/home_glyph")
		ci.draw_texture(g, HOME_SMALL_C - g.get_size() * 0.5)

# flag as a rectangle: the USA has its own rectangular sprite, other countries use the middle of the extracted round flag
static func draw_flag(ci: CanvasItem, cid: String, r: Rect2) -> void:
	if cid == "UnitedStatesofAmerica":
		ci.draw_texture_rect(_t("us"), r, false)
	elif ResourceLoader.exists("res://assets/flags/%s.png" % cid):
		ci.draw_texture_rect_region(_t("flags/" + cid), r, Rect2(8, 26, 112, 76))
	else:
		ci.draw_rect(r, Color("f4fbff"))
