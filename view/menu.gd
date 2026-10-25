# Main menu + skins screen (M12 minimal). Layout in 1080x2424 viewport px.
class_name Menu_
extends Control
const COLS := 3
const GRID_X0 := 54.0
const GRID_Y0 := 523.0
const CELL_W := 338.0            # column pitch; the card itself is CARD_W wide
const CELL_H := 442.0
const CARD_W := 296.0
const CARD_H := 370.0
const VIEW_TOP := 470.0          # cards scroll under the header above this line and under the nav bar below NAV_TOP
const NAV_TOP := 2214.0
static var next_mode := "home"
const PLAY_C := HomeView.PLAY_C
const PLAY_R := HomeView.PLAY_R
const SKINS_C := HomeView.SKINS_C
const MUTE_BTN := HomeView.GEAR_RECT
const BACK_BTN := Rect2(40, 60, 220, 110)
var settings_open := false
var mode := "home"               # "home" | "skins"
var scroll := 0.0
var data := {}
var _press := Vector2.ZERO
var _moved := 0.0
var _down := false

static func skin_cell_at(pos: Vector2, scroll_y: float, count: int) -> int:
	if pos.y < VIEW_TOP or pos.y > NAV_TOP:
		return -1
	var x := pos.x - GRID_X0
	var y := pos.y - GRID_Y0 + scroll_y
	if x < 0 or y < 0:
		return -1
	var col := int(x / CELL_W)
	var row := int(y / CELL_H)
	if col >= COLS or fmod(x, CELL_W) > CARD_W or fmod(y, CELL_H) > CARD_H:
		return -1
	var i := row * COLS + col
	return i if i < count else -1

static func max_scroll(count: int, view_h: float = 2424.0) -> float:
	var rows := ceili(count / float(COLS))
	return maxf(0.0, GRID_Y0 + rows * CELL_H - NAV_TOP + 30.0)

func _ready() -> void:
	data = Save.read()
	mode = next_mode
	next_mode = "home"
	if not SkinLocks.status(data, data.skin, Skins.list()).unlocked:
		data.skin = "Donut"             # a locked skin cannot be selected
		Save.write(data)
	Sfx.muted = data.get("mute", false)
	Sfx.music_off = data.get("music_off", false)
	Sfx.music("PaperIO_Music_Track1_Brighter_Full_Loop")
	for s in Skins.list():
		Skins.preview(s.name)             # load up front: textures first used inside _draw show up blank for a frame
	await get_tree().process_frame
	queue_redraw()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--menu-shots="):
			_shots(a.substr(13))

# dev helper: godot --path clone -- --menu-shots=<dir> saves home/skins screenshots and quits
func _shots(dir: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await _snap(dir + "/menu_home.png")
	mode = "skins"
	queue_redraw()
	await _snap(dir + "/menu_skins.png")
	scroll = 1500.0
	queue_redraw()
	await _snap(dir + "/menu_skins_scrolled.png")
	mode = "home"
	settings_open = true
	queue_redraw()
	await _snap(dir + "/menu_settings.png")
	get_tree().quit()

func _snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _label(txt: String, pos: Vector2, size: int, col := Color.WHITE) -> void:
	var f := UI.font()
	draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 10, Color(0.1, 0.15, 0.5))
	draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("3aa0ff"))
	draw_rect(Rect2(0, 0, size.x, 900), Color("57b8ff"))
	if mode == "home":
		_draw_home()
	else:
		_draw_skins()
	if settings_open:
		SettingsView.draw(self, data, size)

func _draw_home() -> void:
	HomeView.draw(self, data, size)

func _bg_tiles(r: Rect2) -> void:
	var t := UI.tex("character_selection_bg")
	var y := r.position.y
	while y < r.end.y:
		var x := r.position.x
		while x < r.end.x:
			draw_texture_rect(t, Rect2(x, y, 512, 512), false)
			x += 512
		y += 512

func _locked_card(r: Rect2, sk: Dictionary, lk: Dictionary) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color("2b3fd6")
	st.set_corner_radius_all(52)
	st.border_color = Color("1a2a9e")
	st.set_border_width_all(8)
	st.shadow_color = Color(0, 0.02, 0.3, 0.45)
	st.shadow_size = 10
	draw_style_box(st, r)
	var band := StyleBoxFlat.new()
	band.bg_color = Color("3550ee", 0.55)
	band.set_corner_radius_all(40)
	draw_style_box(band, Rect2(r.position + Vector2(8, 8), Vector2(CARD_W - 16, CARD_H * 0.5)))
	draw_texture_rect(Skins.preview(sk.name), Rect2(r.get_center() - Vector2(120, 150), Vector2(240, 240)), false, Color(0.1, 0.2, 0.95, 0.35))
	var f := UI.font()
	if lk.type == "challenge":
		var lines: PackedStringArray = _wrap(lk.text)
		var y := r.position.y + 56.0
		for ln in lines:
			var w := f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
			draw_string_outline(f, Vector2(r.get_center().x - w * 0.5, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 6, Color("0d1a7a"))
			draw_string(f, Vector2(r.get_center().x - w * 0.5, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE)
			y += 40.0
		var bar := Rect2(r.position + Vector2(24, CARD_H - 84), Vector2(CARD_W - 48, 56))
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color("0d1a7a")
		bs.set_corner_radius_all(24)
		draw_style_box(bs, bar)
		if lk.cur > 0:
			var fs := StyleBoxFlat.new()
			fs.bg_color = Color("3bd62e")
			fs.set_corner_radius_all(24)
			draw_style_box(fs, Rect2(bar.position, Vector2(maxf(40.0, bar.size.x * lk.cur / float(lk.target)), bar.size.y)))
		var t := "%d/%d" % [lk.cur, lk.target]
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		draw_string_outline(f, Vector2(bar.get_center().x - tw * 0.5, bar.position.y + 42), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 6, Color("0d1a7a"))
		draw_string(f, Vector2(bar.get_center().x - tw * 0.5, bar.position.y + 42), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.WHITE)
	else:
		var tw2 := f.get_string_size("Locked", HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
		draw_string_outline(f, Vector2(r.get_center().x - tw2 * 0.5, r.end.y - 36), "Locked", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, 6, Color("0d1a7a"))
		draw_string(f, Vector2(r.get_center().x - tw2 * 0.5, r.end.y - 36), "Locked", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color("a9c4ff"))
	draw_texture(UI.tex("ui_crops/lock"), r.get_center() + Vector2(-45, -40 if lk.type == "challenge" else -62))

# two-line wrap of a challenge title at roughly 16 characters
static func _wrap(t: String) -> PackedStringArray:
	if t.length() <= 17:
		return PackedStringArray([t])
	var words := t.split(" ")
	var a := ""
	var b := ""
	for w in words:
		if a.length() + w.length() + 1 <= 17 and b == "":
			a = w if a == "" else a + " " + w
		else:
			b = w if b == "" else b + " " + w
	return PackedStringArray([a, b])

func _draw_skins() -> void:
	_bg_tiles(Rect2(0, 0, size.x, size.y))
	var all := Skins.list()
	var skins := SkinLocks.ordered(all)
	for i in skins.size():
		var col := i % COLS
		var row := i / COLS
		var r := Rect2(GRID_X0 + col * CELL_W, GRID_Y0 + row * CELL_H - scroll, CARD_W, CARD_H)
		if r.end.y < VIEW_TOP or r.position.y > NAV_TOP:
			continue
		var lk := SkinLocks.status(data, skins[i].name, all)
		if not lk.unlocked:
			_locked_card(r, skins[i], lk)
			continue
		var sel: bool = skins[i].name == data.skin
		var st := StyleBoxFlat.new()
		st.bg_color = Color("c4e6fb")
		st.set_corner_radius_all(52)
		st.border_color = Color.WHITE
		st.set_border_width_all(10)
		st.shadow_color = Color("a4e028", 0.55) if sel else Color(0, 0.05, 0.4, 0.35)
		st.shadow_size = 22 if sel else 10
		draw_style_box(st, r)
		var top := StyleBoxFlat.new()
		top.bg_color = Color("e4f6ff")
		top.corner_radius_top_left = 44
		top.corner_radius_top_right = 44
		top.corner_radius_bottom_left = 90
		top.corner_radius_bottom_right = 90
		draw_style_box(top, Rect2(r.position + Vector2(10, 10), Vector2(CARD_W - 20, CARD_H * 0.5)))
		if sel:
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.set_corner_radius_all(56)
			ring.border_color = Color("a4e028")
			ring.set_border_width_all(8)
			ring.set_expand_margin_all(8)
			draw_style_box(ring, r)
			draw_texture_rect(UI.tex("checkmark"), Rect2(r.end - Vector2(104, 56), Vector2(90, 80)), false)
		draw_texture_rect(Skins.preview(skins[i].name), Rect2(r.get_center() - Vector2(135, 150), Vector2(270, 270)), false)
	# fixed header over the scrolling cards
	_bg_tiles(Rect2(0, 0, size.x, VIEW_TOP))
	HomeView.currency_bar(self)
	var ban := Rect2(44, 355, 990, 112)
	var hc := UI.tex("header_category")
	var capw := 70.0 * ban.size.y / 136.0
	var tint := Color("dbeeff")
	draw_texture_rect_region(hc, Rect2(ban.position, Vector2(capw, ban.size.y)), Rect2(0, 0, 70, 136), tint)
	draw_texture_rect_region(hc, Rect2(ban.position + Vector2(capw, 0), Vector2(ban.size.x - 2 * capw, ban.size.y)), Rect2(70, 0, 76, 136), tint)
	draw_texture_rect_region(hc, Rect2(ban.end - Vector2(capw, ban.size.y), Vector2(capw, ban.size.y)), Rect2(146, 0, 70, 136), tint)
	draw_texture_rect(UI.tex("icon_characters"), Rect2(94, 345, 126, 126), false)
	_label("Classic", Vector2(240, 438), 66)
	var cnt := "%d/%d" % [SkinLocks.unlocked_count(data, all), skins.size()]
	var f := UI.font()
	var w := f.get_string_size(cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	draw_string(f, Vector2(900 - w * 0.5, 440), cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color("0d2a8c"))
	HomeView.nav_bar(self, size, "skins")

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = true
			_press = e.position
			_moved = 0.0
		elif _down:
			_down = false
			if _moved < 24.0:
				_tap(e.position)
	elif e is InputEventMouseMotion and _down:
		_moved += e.relative.length()
		if mode == "skins":
			scroll = clampf(scroll - e.relative.y, 0.0, max_scroll(Skins.list().size(), size.y))
			queue_redraw()

func _tap(p: Vector2) -> void:
	if settings_open:
		var act := SettingsView.hit(p)
		if act == "close" or act == "":
			settings_open = false
		elif SettingsView.apply(act, data):
			Save.write(data)
		Sfx.play("PaperIO_Tap")
		queue_redraw()
		return
	if mode == "home" and HomeView.GEAR_RECT.has_point(p):
		settings_open = true
		queue_redraw()
		return
	Sfx.play("PaperIO_Tap")
	if p.distance_to(HomeView.WORLD_C) <= 95.0 and p.y > 2150.0:
		get_tree().change_scene_to_file("res://view/worldmap.tscn")
		return
	if mode == "home":
		if p.distance_to(PLAY_C) <= PLAY_R:
			var cid := World.current(data)
			if World.is_cleared(data, cid):
				get_tree().change_scene_to_file("res://view/worldmap.tscn")      # nothing left here: choose a country
			else:
				data.country = cid
				Save.write(data)
				get_tree().change_scene_to_file("res://view/main.tscn")
		elif HomeView.COUNTRY_TAP.has_point(p):
			get_tree().change_scene_to_file("res://view/worldmap.tscn")
		elif p.distance_to(SKINS_C) <= 90.0:
			mode = "skins"
			scroll = 0.0
	else:
		if p.distance_to(HomeView.HOME_SMALL_C) <= 124.0:
			mode = "home"
		else:
			var ord := SkinLocks.ordered(Skins.list())
			var i := skin_cell_at(p, scroll, ord.size())
			if i >= 0 and SkinLocks.status(data, ord[i].name, Skins.list()).unlocked:
				data.skin = ord[i].name
				Sfx.play("PaperIO_Skin_Pickup_Amaj")
				Save.write(data)
	queue_redraw()
