# Screen-space HUD: kills (top-left), leaderboard top-3 + own row (top-right), result overlay.
class_name Hud
extends Control
var game
const NAMES := ["You", "Bea_Smile", "Plegasus", "Agung123", "Juampi"]
const XP_FULL_PERCENT := 100.0         # golden: the bar shows the match percent on a 0-100 scale (3 % = a 3 % sliver)
const MINI_LEFT := Rect2(56, 1950, 350, 185)
const MINI_RIGHT := Rect2(674, 1950, 350, 185)

func _mini() -> Rect2:
	return MINI_LEFT if game.minimap_left else MINI_RIGHT
const REVIVE_BTN := Rect2(240, 1250, 600, 150)
const DECLINE_BTN := Rect2(340, 1450, 400, 100)

# floating text after a capture (golden: "CLEAN!" +1.0 %, "SOLID!" +1.9 %; thresholds INFERRED)
static func popup_text(gain_pct: float) -> String:
	if gain_pct >= 1.5:
		return "SOLID!"
	if gain_pct >= 0.4:
		return "CLEAN!"
	return ""

static func xp_fraction(percent: float) -> float:
	return clampf(percent / XP_FULL_PERCENT, 0.0, 1.0)

# world point -> minimap rect (uniform scale, y flipped, centred)
static func mini_point(p: Vector2, bounds: Rect2, rect: Rect2) -> Vector2:
	var s := minf(rect.size.x / bounds.size.x, rect.size.y / bounds.size.y)
	var c := rect.position + rect.size * 0.5
	var bc := bounds.position + bounds.size * 0.5
	return c + Vector2((p.x - bc.x) * s, -(p.y - bc.y) * s)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _label(txt: String, pos: Vector2, size: int, col := Color.WHITE) -> void:
	var f := UI.font()
	draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(0.1, 0.1, 0.4))
	draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw() -> void:
	if game == null or game.sim == null:
		return
	var sim: Sim = game.sim
	var me: Player = sim.players[0]
	if sim.match_over:
		if _res_data.is_empty():
			_res_data = Save.read()
		ResultView.draw(self, _res_data, _res_data.skin, Vector2(1080, 2424), sim.result().coverage)
		return
	_kills(me.kills)
	_xp_bar(sim)
	_minimap(sim)
	_popup(sim)
	if _lb_tick != sim.tick or _lb.is_empty():
		_lb_tick = sim.tick          # the board only changes when the sim steps (30 Hz), not every drawn frame
		_lb = sim.leaderboard()
	var lb := _lb
	var rows: Array = lb.slice(0, 3)
	var mine: Dictionary = lb.filter(func(r): return r.pid == 0)[0]
	var mine_extra: bool = mine.rank > 3
	var y := 424.0
	for r in rows:
		_lb_row(r, y)
		y += 121.0
	if mine_extra:
		_lb_row(mine, 813.0)
	if sim.awaiting_revive:
		draw_rect(Rect2(0, 0, 1080, 2424), Color(0, 0.05, 0.3, 0.6))
		_label("YOU DIED", Vector2(300, 950), 120)
		if sim.players[0].killer >= 0:
			_label("by %s" % NAMES[sim.players[0].killer % NAMES.size()], Vector2(400, 1060), 56)
		ResultView.green_button(self, REVIVE_BTN, "REVIVE", "")
		_label("No, thanks", Vector2(DECLINE_BTN.get_center().x - 150, DECLINE_BTN.get_center().y + 24), 62)
		return
var _res_data := {}
var _lb_tick := -1
var _lb: Array = []
var _mini_arena: Arena               # arena and side the cached minimap outline below was built for
var _mini_for_left := true
var _mini_bounds := Rect2()
var _mini_arena_mesh: ArrayMesh      # minimap arena, triangulated once (Russia's smoothed outline costs ~30 ms per triangulation)
var _mini_ring := PackedVector2Array()
var _mini_tick := -1
var _mini_side := true
var _mini_cache: Array = []

func _kills(n: int) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.97, 0.99, 1.0, 0.95)
	st.set_corner_radius_all(45)
	st.shadow_color = Color(0, 0, 0, 0.12)
	st.shadow_size = 8
	draw_style_box(st, Rect2(48, 382, 218, 90))
	draw_texture_rect(UI.tex("Icon_Skull_0"), Rect2(48, 372, 112, 112), false)
	var f := UI.font()
	var t := str(n)
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
	draw_string_outline(f, Vector2(236 - w, 442), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, 14, Color("0d2a8c"))
	draw_string(f, Vector2(236 - w, 442), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, Color.WHITE)

const RANK_COL := [Color("ffc21f"), Color("c3c9e6"), Color("e8924a")]

func _lb_row(r: Dictionary, y: float) -> void:
	var col: Color = game.pcolor(r.pid)
	var x0 := 790.0 if r.rank <= 3 else 810.0
	var st := StyleBoxFlat.new()
	st.bg_color = col.lightened(0.15)
	st.corner_radius_top_left = 38
	st.corner_radius_bottom_left = 38
	draw_style_box(st, Rect2(x0, y - 36, 1080 - x0, 76))
	draw_texture_rect(UI.tex("ui_crops/avatar"), Rect2(Vector2(x0 - 62, y - 59), Vector2(118, 118)), false, Color.WHITE.lerp(col, 0.0 if r.pid == 0 else 0.35))
	if r.rank == 1:
		draw_texture_rect(UI.tex("crown_gold"), Rect2(x0 - 36, y - 110, 72, 72), false)
	var bc: Color = RANK_COL[r.rank - 1] if r.rank <= 3 else Color("3d6fe0")
	draw_circle(Vector2(x0 - 62, y + 38), 24, Color("0d2a8c"))
	draw_circle(Vector2(x0 - 62, y + 38), 20, bc)
	var f := UI.font()
	var n := str(r.rank)
	var nw := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	draw_string(f, Vector2(x0 - 62 - nw * 0.5, y + 48), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("0d2a8c") if r.rank <= 3 else Color.WHITE)
	var parts := ("%.2f" % r.percent).split(".")        # formatting once avoids ".100%" when the decimals round up
	var whole: String = parts[0]
	var dec := ".%s%%" % parts[1]
	var ww := f.get_string_size(whole, HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x
	var dw := f.get_string_size(dec, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	var tx := 1080 - 30 - ww - dw
	draw_string_outline(f, Vector2(tx, y + 20), whole, HORIZONTAL_ALIGNMENT_LEFT, -1, 58, 9, Color("0d2a8c"))
	draw_string(f, Vector2(tx, y + 20), whole, HORIZONTAL_ALIGNMENT_LEFT, -1, 58, Color.WHITE)
	draw_string_outline(f, Vector2(tx + ww, y + 20), dec, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, 7, Color("0d2a8c"))
	draw_string(f, Vector2(tx + ww, y + 20), dec, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color.WHITE)

func _xp_bar(sim: Sim) -> void:
	var pct := sim.percent(sim.players[0])
	var r := Rect2(97, 236, 871, 60)
	draw_style_box(UI.bar_style("fill_bar_fill", Color("4f4cc0")), r)
	draw_style_box(UI.bar_style("fill_bar_fill", Color("7d78ee")), UI.fraction_rect(r, xp_fraction(pct)))
	draw_style_box(UI.bar_style("fill_bar_outline", Color("1d1f6b")), r)
	for m in [[0.35, "icon_gem_header"], [0.50, "icon_coin_header"]]:
		var mx: float = r.position.x + r.size.x * m[0]
		draw_line(Vector2(mx, r.position.y - 10), Vector2(mx, r.end.y), Color(1, 1, 1, 0.45), 4.0)
		draw_texture_rect(UI.tex(m[1]), Rect2(mx - 30, r.position.y - 62, 60, 60), false)
	draw_texture_rect(UI.tex("Star_4"), Rect2(r.end.x - 52, r.position.y - 28, 110, 110), false)
	_label("%d%%" % int(pct), Vector2(r.position.x + 22, r.position.y + 44), 40)

func _minimap(sim: Sim) -> void:
	if _mini_arena != sim.arena or _mini_for_left != game.minimap_left:
		_mini_arena = sim.arena
		_mini_for_left = game.minimap_left
		var pts := sim.arena.points
		_mini_bounds = Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			_mini_bounds = _mini_bounds.expand(p)
		var poly := PackedVector2Array()
		for p in pts:
			poly.append(mini_point(p, _mini_bounds, _mini()))
		var simple := Zone._dp(poly, 0.5)          # half a minimap pixel: thousands of outline points become a few hundred
		_mini_arena_mesh = UI.poly_mesh(simple)
		if _mini_arena_mesh != null:
			poly = simple
		else:
			_mini_arena_mesh = UI.poly_mesh(poly)          # the simplified outline crossed itself somewhere: use the full one
		_mini_ring = poly.duplicate()
		_mini_ring.append(poly[0])
		_mini_tick = -1
	var bounds := _mini_bounds
	draw_rect(_mini().grow(8), Color(1, 1, 1, 0.35))
	if _mini_arena_mesh != null:
		draw_mesh(_mini_arena_mesh, null, Transform2D.IDENTITY, Color(1, 1, 1, 0.9))
	draw_polyline(_mini_ring, Color("3a56b0"), 6.0)
	if _mini_tick < 0 or sim.tick - _mini_tick >= 10 or _mini_side != game.minimap_left:
		_mini_tick = sim.tick
		_mini_side = game.minimap_left
		_mini_cache = []
		for p in sim.players:
			var zc: Color = game.pcolor(p.id)
			for zp in p.zone.polys:
				var mp := PackedVector2Array()
				for v in zp:
					mp.append(mini_point(v, bounds, _mini()))
				if mp.size() >= 3:
					var m := UI.poly_mesh(Zone._dp(mp, 1.0))        # simplified to the minimap's pixel scale, triangulated once per refresh
					if m != null:
						_mini_cache.append([m, Color(zc, 0.85)])
	for e in _mini_cache:
		draw_mesh(e[0], null, Transform2D.IDENTITY, e[1])
	for p in sim.players:
		if not p.alive:
			continue
		var c := mini_point(p.pos, bounds, _mini())
		if p.id == 0:
			draw_set_transform(c, -p.heading + PI / 2, Vector2(0.6, 0.6))      # original arrow_player.png points up
			draw_texture_rect(UI.tex("arrow_player"), Rect2(-16, -16, 32, 32), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(c, 10, Color("1a2f8a"))
			draw_circle(c, 7, game.pcolor(p.id))

func _popup(sim: Sim) -> void:
	var pu: Dictionary = game.popup
	if pu.is_empty():
		return
	var age: int = sim.tick - pu.tick
	if age > 36:
		return
	var a := 1.0 - age / 36.0
	var y := 1000.0 - age * 3.0
	var f := UI.font()
	draw_string_outline(f, Vector2(300, y), pu.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 110, 12, Color(0.1, 0.1, 0.4, a))
	draw_string(f, Vector2(300, y), pu.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 110, Color(1, 0.9, 0.2, a))
