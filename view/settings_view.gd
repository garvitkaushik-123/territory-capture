# Settings modal drawn like the original's (golden 011_settings.png, 1080x2424): SOUND and MUSIC toggles, VIBRATION on/off, MINIMAP left/right,
# the store/support buttons (inert in the clone) and the close button. State lives in the save file (mute, music_off, vibration, minimap_left).
class_name SettingsView
extends RefCounted

const PANEL := Rect2(22, 506, 1033, 1254)
const SOUND_BOX := Rect2(87, 762, 443, 136)
const MUSIC_BOX := Rect2(548, 762, 443, 136)
const VIB_BOX := Rect2(87, 975, 443, 136)
const MAP_BOX := Rect2(548, 975, 443, 136)
const CLOSE_C := Vector2(538, 2299)
const NAVY := Color("0d2a8c")

static func _t(n: String) -> Texture2D:
	return UI.tex(n)

static func _txt(ci: CanvasItem, t: String, c: Vector2, size: int, col := Color.WHITE, outline := 9) -> void:
	var f := UI.font()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := c - Vector2(w * 0.5, -size * 0.35)
	ci.draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, NAVY)
	ci.draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

static func _box(ci: CanvasItem, r: Rect2, bg: Color, border: Color, radius := 40, bw := 6) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	ci.draw_style_box(s, r)

# green/red rounded toggle button; label optional, otherwise three bars
static func _toggle(ci: CanvasItem, r: Rect2, on: bool, label := "") -> void:
	var base := Color("3ccf2c") if on else Color("e8283c")
	_box(ci, r, base, NAVY, 22, 5)
	_box(ci, Rect2(r.position + Vector2(5, 5), Vector2(r.size.x - 10, r.size.y * 0.45)), base.lightened(0.35), Color(0, 0, 0, 0), 18, 0)
	if label != "":
		_txt(ci, label, r.get_center(), 46)
	else:
		for k in 3:
			ci.draw_rect(Rect2(r.get_center() + Vector2(-26 + k * 20, -18), Vector2(11, 38)), Color.WHITE)

static func _button(ci: CanvasItem, r: Rect2, text: String) -> void:
	_box(ci, r, Color("2fa6f0"), Color("1a56c0"), 34, 6)
	_box(ci, Rect2(r.position + Vector2(10, 8), Vector2(r.size.x - 20, r.size.y * 0.36)), Color("62c8ff"), Color(0, 0, 0, 0), 26, 0)
	if text != "":
		var lines := text.split("\n")
		for i in lines.size():
			_txt(ci, lines[i], r.get_center() + Vector2(0, (i - (lines.size() - 1) * 0.5) * 46 + 4), 44, Color.WHITE, 8)

static func draw(ci: CanvasItem, data: Dictionary, size: Vector2) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.02, 0.1, 0.72))
	_box(ci, PANEL, Color("2d6cf0"), Color("1a2fa0"), 70, 7)
	_txt(ci, "SETTINGS", Vector2(538, 590), 100, Color.WHITE, 12)
	_box(ci, Rect2(PANEL.position + Vector2(8, 158), PANEL.size - Vector2(16, 166)), Color("1fd0ff"), Color("d6f4ff"), 56, 12)
	for lab in [["SOUND", 309, 731], ["MUSIC", 770, 731], ["VIBRATION", 309, 943], ["MINIMAP", 770, 943]]:
		_txt(ci, lab[0], Vector2(lab[1], lab[2]), 40)
	for b in [SOUND_BOX, MUSIC_BOX, VIB_BOX, MAP_BOX]:
		_box(ci, b, Color("e4f4fc"), Color("9cc8e8"), 44, 6)
		ci.draw_rect(Rect2(b.position + Vector2(100, b.size.y * 0.5 - 7), Vector2(b.size.x - 150, 14)), Color("bfe3f5"))
	ci.draw_texture(_t("ui_crops/set_speaker"), SOUND_BOX.position + Vector2(14, 22))
	ci.draw_texture(_t("ui_crops/set_note"), MUSIC_BOX.position + Vector2(18, 22))
	ci.draw_texture(_t("ui_crops/set_vibration"), VIB_BOX.position + Vector2(8, 16))
	ci.draw_texture(_t("ui_crops/set_map"), MAP_BOX.position + Vector2(8, 18))
	_toggle(ci, Rect2(SOUND_BOX.end.x - 118, SOUND_BOX.position.y + 28, 90, 82), not data.get("mute", false))
	_toggle(ci, Rect2(MUSIC_BOX.end.x - 118, MUSIC_BOX.position.y + 28, 90, 82), not data.get("music_off", false))
	_toggle(ci, Rect2(VIB_BOX.end.x - 192, VIB_BOX.position.y + 26, 170, 84), data.get("vibration", true), "ON" if data.get("vibration", true) else "OFF")
	_toggle(ci, Rect2(MAP_BOX.end.x - 192, MAP_BOX.position.y + 26, 170, 84), true, "LEFT" if data.get("minimap_left", true) else "RIGHT")
	_button(ci, Rect2(87, 1189, 443, 132), "Restore\\npurchases".replace("\\n", "\n"))
	_button(ci, Rect2(548, 1189, 443, 132), "Your data")
	_button(ci, Rect2(87, 1349, 443, 132), "Help & Support")
	_button(ci, Rect2(548, 1349, 443, 132), "Redeem Code")
	_button(ci, Rect2(87, 1508, 443, 132), "")
	_button(ci, Rect2(548, 1508, 443, 132), "")
	ci.draw_texture_rect(_t("ui_crops/avatar"), Rect2(Vector2(250, 1520), Vector2(110, 110)), false)
	ci.draw_texture(_t("ui_crops/set_discord"), Vector2(727, 1531))
	_txt(ci, "research clone", Vector2(538, 1698), 34, Color("2b4fb8"), 0)
	ci.draw_texture(_t("ui_crops/set_close"), CLOSE_C - Vector2(65, 62))

# returns "sound" | "music" | "vibration" | "minimap" | "close" | "panel" | "" (outside the panel)
static func hit(p: Vector2) -> String:
	if p.distance_to(CLOSE_C) <= 70.0:
		return "close"
	if SOUND_BOX.has_point(p):
		return "sound"
	if MUSIC_BOX.has_point(p):
		return "music"
	if VIB_BOX.has_point(p):
		return "vibration"
	if MAP_BOX.has_point(p):
		return "minimap"
	return "panel" if PANEL.has_point(p) else ""

# applies a hit to the save data; returns true when the data changed
static func apply(action: String, data: Dictionary) -> bool:
	match action:
		"sound":
			data.mute = not data.get("mute", false)
			Sfx.set_muted(data.mute)
		"music":
			data.music_off = not data.get("music_off", false)
			Sfx.set_music_off(data.music_off)
		"vibration":
			data.vibration = not data.get("vibration", true)
		"minimap":
			data.minimap_left = not data.get("minimap_left", true)
		_:
			return false
	return true
