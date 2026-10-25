# "Choose a country to fill!": the original world map (outlines and layout extracted from the original scene). Drag to pan,
# mouse wheel / +- buttons to zoom. Cleared countries green, unlocked white with a play pin, locked greyed out.
class_name WorldMap
extends Control
const ZOOM_IN := Rect2(950, 520, 100, 100)
const ZOOM_OUT := Rect2(950, 640, 100, 100)
const MIN_SCALE := 0.8
const MAX_SCALE := 40.0
var data := {}
var scale_px := 3.0              # screen px per map unit
var center := Vector2.ZERO       # map point shown at the screen centre
var _down := false
var _moved := 0.0
var _outline_cache := {}

func _ready() -> void:
	data = Save.read()
	Sfx.muted = data.get("mute", false)
	Sfx.music_off = data.get("music_off", false)
	Sfx.music("PaperIO_Music_Track1_Brighter_Full_Loop")
	_focus(World.current(data))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map-shot="):
			_shot(a.substr(11))

func _shot(path: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()

# centre the view on a country and zoom so it spans about one and a half screen widths (the original opens zoomed in on the current country)
func _focus(id: String) -> void:
	var c: Dictionary = World.country(id)
	center = Vector2(c.map_pin[0], c.map_pin[1])
	var lo := 1e9
	var hi := -1e9
	for p in c.map_outline:
		lo = minf(lo, p[0])
		hi = maxf(hi, p[0])
	var vw := get_viewport_rect().size.x
	scale_px = clampf(vw * 1.5 / maxf(hi - lo, 1.0), MIN_SCALE, MAX_SCALE)

func _view_origin() -> Vector2:
	return size * 0.5 + Vector2(0, 80)

# map coordinates (y up) -> screen
func to_screen(p: Vector2) -> Vector2:
	return _view_origin() + Vector2((p.x - center.x) * scale_px, (center.y - p.y) * scale_px)

func _polygon(id: String) -> PackedVector2Array:
	if not _outline_cache.has(id):
		var out := PackedVector2Array()
		for p in World.country(id).map_outline:
			out.append(Vector2(p[0], p[1]))
		_outline_cache[id] = out
	var src: PackedVector2Array = _outline_cache[id]
	var out2 := PackedVector2Array()
	for p in src:
		out2.append(to_screen(p))
	return out2

func _pin_pos(id: String) -> Vector2:
	var c: Array = World.country(id).map_pin
	return to_screen(Vector2(c[0], c[1]))

func country_at(pos: Vector2) -> String:
	var best := ""
	var bd := 60.0
	for id in World.ids():
		var d := _pin_pos(id).distance_to(pos)
		if d < bd and World.is_unlocked(data, id):
			bd = d
			best = id
	if best != "":
		return best
	for id in World.ids():
		if Geometry2D.is_point_in_polygon(pos, _polygon(id)):
			return id
	return ""

func _zoom(f: float) -> void:
	scale_px = clampf(scale_px * f, MIN_SCALE, MAX_SCALE)
	queue_redraw()

func _label(txt: String, pos: Vector2, size: int, col := Color.WHITE) -> void:
	var f := UI.font()
	draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(0.1, 0.15, 0.5))
	draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

# some real outlines self-touch and fail triangulation; clean them first
var _clean := {}      # poly hash -> drawable polygons

func _fill(poly: PackedVector2Array, col: Color) -> void:
	var k: int = hash(poly)
	if _clean.size() > 400:
		_clean.clear()        # polygons move while panning: keep the cache small
	if not _clean.has(k):
		var ok: Array = []
		if Geometry2D.triangulate_polygon(poly).size() >= 3:
			ok = [poly]
		else:
			for q in Geometry2D.offset_polygon(poly, 0.0):
				if not Geometry2D.is_polygon_clockwise(q) and Geometry2D.triangulate_polygon(q).size() >= 3:
					ok.append(q)
		_clean[k] = ok
	for q in _clean[k]:
		draw_colored_polygon(q, col)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("00b0ff"))
	var wt := UI.tex("BackgroundWater")
	for yy in range(0, int(size.y), 256):
		for xx in range(0, int(size.x), 256):
			draw_texture_rect(wt, Rect2(xx, yy, 256, 256), false, Color(1, 1, 1, 0.10))
	var view := Rect2(Vector2.ZERO, size).grow(300)
	var depth := clampf(scale_px * 3.0, 5.0, 34.0)
	var items: Array = []
	for id in World.ids():
		var poly := _polygon(id)
		var bb := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			bb = bb.expand(p)
		if bb.intersects(view):
			items.append([id, poly])
	# extrusion first (all countries), then the top faces
	for it in items:
		var col := _country_color(it[0])
		_fill_shift(it[1], col.darkened(0.28), Vector2(0, depth))
	for it in items:
		_fill(it[1], _country_color(it[0]))
	for id in World.ids():
		if not World.is_unlocked(data, id):
			continue
		var c := _pin_pos(id)
		if not view.has_point(c):
			continue
		var pr := Save.progress(data, id)
		if World.is_cleared(data, id):
			_label("100%", c + Vector2(-40, 12), 36)
		elif id == World.current(data):
			draw_set_transform(c + Vector2(0, 40), 0.0, Vector2(1.0, 0.2))
			draw_circle(Vector2.ZERO, 90, Color(0.55, 0.55, 0.7, 0.55))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_texture_rect(Skins.preview(data.skin), Rect2(c - Vector2(150, 190), Vector2(300, 300)), false)
			_label("%s %d%%" % [World.country(id).label, int(pr)], c + Vector2(-120, 130), 34)
		else:
			draw_circle(c, 40, Color("0d2a8c"))
			draw_circle(c, 35, Color("ffd23f"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -17), c + Vector2(-10, 17), c + Vector2(19, 0)]), Color.WHITE)
			_label("%s %d%%" % [World.country(id).label, int(pr)], c + Vector2(-80, 78), 32)
	_indicator_draw()
	HomeView.currency_bar(self)
	_unlock_panel()
	for z in [[ZOOM_IN, "+"], [ZOOM_OUT, "-"]]:
		var st := StyleBoxFlat.new()
		st.bg_color = Color(1, 1, 1, 0.9)
		st.set_corner_radius_all(30)
		draw_style_box(st, z[0])
		_label(z[1], z[0].position + Vector2(z[0].size.x * 0.5 - 22, 78), 80, Color("0d2a8c"))
	HomeView.nav_bar(self, size, "world")

const SAFE := Rect2(130, 560, 820, 1450)

# where the off-screen current-country bubble sits (screen px) or Vector2.INF when the pin is visible
func _indicator_pos() -> Vector2:
	var pin := _pin_pos(World.current(data))
	if SAFE.has_point(pin):
		return Vector2.INF
	var c0 := SAFE.get_center()
	var d := pin - c0
	var t := minf(SAFE.size.x * 0.5 / maxf(absf(d.x), 0.001), SAFE.size.y * 0.5 / maxf(absf(d.y), 0.001))
	return c0 + d * t

func _indicator_draw() -> void:
	var pos := _indicator_pos()
	if pos == Vector2.INF:
		return
	var dir := (_pin_pos(World.current(data)) - pos).normalized()
	var perp := Vector2(-dir.y, dir.x)
	draw_circle(pos, 104, Color("1a1a2a"))
	draw_circle(pos, 98, Color("f4fbff"))
	draw_colored_polygon(PackedVector2Array([pos + dir * 128, pos + dir * 92 + perp * 26, pos + dir * 92 - perp * 26]), Color("1a1a2a"))
	draw_colored_polygon(PackedVector2Array([pos + dir * 118, pos + dir * 94 + perp * 20, pos + dir * 94 - perp * 20]), Color("f4fbff"))
	draw_texture_rect(Skins.preview(data.skin), Rect2(pos - Vector2(70, 70), Vector2(140, 140)), false)

# "Unlock SOUTH AMERICA  n/8" panel (original: top left under the currency bar)
func _unlock_panel() -> void:
	var nx := World.next_continent(data)
	if nx.is_empty():
		return
	var r := Rect2(-60, 351, 348, 158)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("cfeaff")
	st.set_corner_radius_all(46)
	st.border_color = Color("2b6fd0")
	st.set_border_width_all(6)
	draw_style_box(st, r)
	var f := UI.font()
	var t1 := "Unlock"
	var t2 := String(nx.name).to_upper()
	draw_string(f, Vector2(70 - f.get_string_size(t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x * 0.5 + 40, 392), t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("0d2a5c"))
	draw_string(f, Vector2(8, 432), t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("0d2a5c"))
	var bar := Rect2(17, 446, 262, 48)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color("0d3a7a")
	bs.set_corner_radius_all(24)
	bs.border_color = Color("1a6fc0")
	bs.set_border_width_all(4)
	draw_style_box(bs, bar)
	if nx.cleared > 0:
		var fs := StyleBoxFlat.new()
		fs.bg_color = Color("3bd62e")
		fs.set_corner_radius_all(22)
		draw_style_box(fs, Rect2(bar.position + Vector2(3, 3), Vector2(maxf(40.0, (bar.size.x - 6) * nx.cleared / float(nx.need)), bar.size.y - 6)))
	var cnt := "%d/%d" % [nx.cleared, nx.need]
	draw_string_outline(f, Vector2(100, 482), cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 6, Color("0d3a7a"))
	draw_string(f, Vector2(100, 482), cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)
	var fx := bar.end.x - 54
	draw_line(Vector2(fx, 458), Vector2(fx, 488), Color.WHITE, 4.0)
	draw_colored_polygon(PackedVector2Array([Vector2(fx, 458), Vector2(fx + 34, 466), Vector2(fx, 476)]), Color.WHITE)

func _country_color(id: String) -> Color:
	if World.is_cleared(data, id):
		return Color("33c84a")
	return Color("f8fbff") if World.is_unlocked(data, id) else Color("9bb9d6")

func _fill_shift(poly: PackedVector2Array, col: Color, off: Vector2) -> void:
	var q := PackedVector2Array()
	for v in poly:
		q.append(v + off)
	_fill(q, col)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom(1.15)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom(1.0 / 1.15)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_down = true
				_moved = 0.0
			elif _down:
				_down = false
				if _moved < 24.0:
					_tap(e.position)
	elif e is InputEventMouseMotion and _down:
		_moved += e.relative.length()
		center -= Vector2(e.relative.x, -e.relative.y) / scale_px
		queue_redraw()
	elif e is InputEventMagnifyGesture:
		_zoom(e.factor)

func _tap(p: Vector2) -> void:
	Sfx.play("PaperIO_Tap")
	var ip := _indicator_pos()
	if ip != Vector2.INF and p.distance_to(ip) <= 110.0:
		_focus(World.current(data))
		queue_redraw()
	elif p.y > 2150.0 and p.distance_to(HomeView.HOME_SMALL_C) <= 124.0:
		get_tree().change_scene_to_file("res://view/menu.tscn")
	elif p.y > 2150.0 and p.distance_to(HomeView.SKINS_C) <= 90.0:
		Menu_.next_mode = "skins"
		get_tree().change_scene_to_file("res://view/menu.tscn")
	elif ZOOM_IN.has_point(p):
		_zoom(1.5)
	elif ZOOM_OUT.has_point(p):
		_zoom(1.0 / 1.5)
	else:
		var id := country_at(p)
		if id != "" and World.is_unlocked(data, id) and not World.is_cleared(data, id):
			data.country = id
			Save.write(data)
			get_tree().change_scene_to_file("res://view/main.tscn")
