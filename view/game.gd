# Renders a Sim: player-centred camera (60 px/unit), arena, zones, trails, players. Steering via mouse/touch swipe.
extends Node2D
const S := C.PX_PER_UNIT
const MINT := Color("e8fff4")
const SEA := Color("50f0eb")
const ZONE_COLORS := [Color("ff9fc4"), Color("8fd96b"), Color("6fb8ff"), Color("ffd35c"), Color("c08bff")]
const TRAIL_COLORS := [Color(1, 0.84, 0.92, 0.9), Color(0.85, 1, 0.8, 0.9), Color(0.8, 0.9, 1, 0.9), Color(1, 0.95, 0.75, 0.9), Color(0.9, 0.85, 1, 0.9)]
var sim: Sim
var cam := Camera2D.new()
var hud: Hud
var steer := Steer.new()
var acc := 0.0
var tex_zone: Texture2D
var tex_head: Texture2D
var skin_name := "Donut"
var popup := {}
var country := "UnitedStatesOfAmerica"
var _ev_seen := 0
var _saved := false
var demo := false
var shot_dir := ""
var shots: Array = [3, 10, 40, 70, 100, 104]
var revives_used := 0
var _hold := 0
var _skin_rng := RandomNumberGenerator.new()
var minimap_left := true
var vibrate := true
var _start_t := 0.0
var _t := 0.0                # seconds since start, drives the water and speed-line animation
var _caps: Array = []        # capture animations: {poly: PackedVector2Array (world), c: Vector2 (screen-independent world centre), r: float, t0: float}
var bot_skin := {}          # bot player id -> skin name (own zone texture and head)
var _bands: Array = []      # [mesh in world units, colour] outside the arena, outermost first (triangulated once, not every frame)
var _arena_mesh: ArrayMesh
var _alpha := 1.0          # how far the screen is between the previous and the current sim tick (0..1): positions are drawn interpolated, so 30 Hz sim steps look smooth on a 60 Hz screen
var force_end := ""        # dev: --end-demo / --revive-demo kill the player at tick 60 for screenshots

func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	skin_name = Save.read().skin
	tex_head = Skins.preview(skin_name)
	tex_zone = Skins.zone(skin_name)
	add_child(cam)
	if cam.is_inside_tree():
		cam.make_current()
	hud = Hud.new()
	hud.game = self
	var layer := CanvasLayer.new()
	layer.add_child(hud)
	add_child(layer)
	for a in OS.get_cmdline_user_args():
		if a == "--demo":
			demo = true
		elif a == "--end-demo" or a == "--revive-demo":
			demo = true
			force_end = a
		elif a.begins_with("--shots="):
			shot_dir = a.substr(8)
	Sfx.muted = Save.read().get("mute", false)
	Sfx.music_off = Save.read().get("music_off", false)
	minimap_left = Save.read().get("minimap_left", true)
	vibrate = Save.read().get("vibration", true)
	Sfx.music("PaperIO_Music_Track2_Full_Loop")
	_new_match()

func _new_match() -> void:
	revives_used = 0
	popup = {}
	_end_snd = false
	_revive_snd = false
	_was_edge = false
	Sfx.play("PlayerSpawn")
	_ev_seen = 0
	_saved = false
	sim = Sim.new()
	var save := Save.read()
	country = World.current(save)
	sim.arena = Arena.load_country(country)         # all country arenas are scaled to 4,284 u^2 (start disc = 0.66 %)
	var seed := randi() if not demo else 1234
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var spawn := sim.arena.random_interior(rng, 6.0, [], 0.0)     # the human appears at a random point (original: anywhere, ~8-30 u from the nearest bot)
	sim.add_player(spawn)                        # human
	_skin_rng.seed = seed + 99
	Population.setup(sim, rng, seed, C.BOT_START_COUNT)
	sim.enable_bot_respawn(C.BOT_MIN_ALIVE, seed + 7)         # replacements keep the match busy to the end
	# spawn pop: the start disc appears with the same flash and ring as a capture (original start sequence, no countdown)
	for zp in sim.players[0].zone.polys:
		var sc := Vector2.ZERO
		for v in zp:
			sc += v
		sc /= zp.size()
		_caps.append({"poly": zp, "c": sc, "r": 3.0, "t0": _t})
	_start_t = _t
	if demo:
		var ang := [0.0, PI / 2, PI, -PI / 2]
		for i in 4:
			sim.queue_input(0, i * 26, ang[i])

func w2s(v: Vector2) -> Vector2:
	return Vector2(v.x, -v.y) * S

# where to draw a player this frame: between its last two sim positions (render interpolation)
func _dpos(p: Player) -> Vector2:
	if not p.alive or not p.started:
		return p.pos
	return p.prev_pos.lerp(p.pos, _alpha)

func _process(delta: float) -> void:
	_t += delta
	var ez := clampf((_t - _start_t) / 0.8, 0.0, 1.0)
	cam.zoom = Vector2.ONE * lerpf(0.82, 1.0, 1.0 - pow(1.0 - ez, 3.0))
	acc = minf(acc + delta, 0.2)
	while acc >= C.DT and not sim.match_over:
		sim.step()
		acc -= C.DT
		if demo and shot_dir != "" and sim.tick in shots:
			_shoot(sim.tick)
	_alpha = 1.0 if (sim.match_over or sim.awaiting_revive) else clampf(acc / C.DT, 0.0, 1.0)
	if force_end != "" and sim.tick == 60 and not sim.match_over and not sim.awaiting_revive:
		sim.kill(sim.players[0], 1)
		if force_end == "--end-demo":
			sim.decline_revive()
	if force_end != "" and (sim.match_over or sim.awaiting_revive):
		_hold += 1
	if demo and shot_dir != "" and (sim.tick > 118 or _hold > 20 or sim.awaiting_revive):
		await _shoot(999)
		get_tree().quit()
	while _ev_seen < sim.events.size():
		var e: Dictionary = sim.events[_ev_seen]
		_ev_seen += 1
		if e.type == "spawn":
			bot_skin[e.pid] = _pick_bot_skin(_skin_rng)
			var sp: Player = sim.players[e.pid]
			if sp.pos.distance_to(sim.players[0].pos) < 35.0 and not sp.zone.polys.is_empty():
				_caps.append({"poly": sp.zone.polys[0], "c": sp.pos, "r": 3.0, "t0": _t})
		if vibrate and e.pid == 0 and (e.type == "death" or e.type == "capture"):
			Input.vibrate_handheld(35)
		var snd := Sfx.for_event(e)
		if snd != "":
			Sfx.play(snd)
		if e.type == "capture" and e.pid == 0:
			for ap in e.get("added", []):
				var c := Vector2.ZERO
				for v in ap:
					c += v
				c /= maxf(1.0, ap.size())
				var rr := 0.0
				for v in ap:
					rr = maxf(rr, c.distance_to(v))
				_caps.append({"poly": ap, "c": c, "r": rr, "t0": _t})
			var txt := Hud.popup_text(e.gain / sim.arena.area() * 100.0)
			if txt != "":
				popup = {"text": txt, "tick": sim.tick}
				Sfx.play("PaperIO_Ingame_Popup")
	if sim.match_over and not _saved and not demo:
		_saved = true
		Save.add_match(country, sim.result().percent, sim.players[0].kills, revives_used)         # progress adds the percent shown on the board (incl. the +0.5 %): original 15 % -> 16 % after a 0.68 % match
	_edge_sound()
	_end_sounds()
	cam.position = w2s(_dpos(sim.players[0]))
	queue_redraw()
	hud.queue_redraw()

func _shoot(tick: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/shot_%03d.png" % [shot_dir, tick])

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if sim.awaiting_revive:
				if Hud.REVIVE_BTN.has_point(e.position):
					sim.accept_revive()
					revives_used += 1
				elif Hud.DECLINE_BTN.has_point(e.position):
					sim.decline_revive()
				return
			if sim.match_over:
				if ResultView.BONUS_BTN.has_point(e.position):
					Save.add_bonus(country, ResultView.BONUS_POINTS)
				get_tree().change_scene_to_file("res://view/menu.tscn")
				return
			steer.press(e.position)
		else:
			steer.release()
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var a := steer.move(e.position)
		if not is_nan(a):
			sim.queue_input(0, sim.tick, a)
	elif e is InputEventScreenTouch:
		if e.pressed:
			steer.press(e.position)
		else:
			steer.release()
	elif e is InputEventScreenDrag:
		var a2 := steer.move(e.position)
		if not is_nan(a2):
			sim.queue_input(0, sim.tick, a2)

func _poly(pts: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for p in pts:
		o.append(w2s(p))
	return o

# bots wear a random skin that has a zone texture (the original's bots do too)
func _pick_bot_skin(rng: RandomNumberGenerator) -> String:
	var pool: Array = Skins.list().filter(func(k): return k.zone != "" and k.name != skin_name)
	return pool[rng.randi() % pool.size()].name

# rim of the playground: bands outside the arena edge, colours sampled from PlaygroundBorder_02 (light glow, solid blue bands) then water
func _make_bands() -> void:
	_bands = []
	for b in [[3.0, Color("62f0ee")], [2.1, Color("8fdff7")], [1.5, Color("7bd1f4")], [0.9, Color("9ce6f2")], [0.45, Color("70ecf9")], [0.12, Color("dfffff")]]:
		var polys := Geometry2D.offset_polygon(sim.arena.points, b[0], Geometry2D.JOIN_ROUND)
		for q in polys:
			if not Geometry2D.is_polygon_clockwise(q):
				var m := _mesh(q)
				if m != null:
					_bands.append([m, b[1]])
	_arena_mesh = _mesh(sim.arena.points)

# a filled polygon as a mesh, so it is triangulated once instead of on every draw_colored_polygon call
static func _mesh(poly: PackedVector2Array) -> ArrayMesh:
	return UI.poly_mesh(poly)

# colour of a player: pink for the human, the average zone-texture colour of the bot's skin
func pcolor(pid: int) -> Color:
	if pid == 0 or not bot_skin.has(pid):
		return ZONE_COLORS[pid % ZONE_COLORS.size()]
	return Skins.avg_color(bot_skin[pid])

func _tex_zone(p: Player) -> Texture2D:
	return tex_zone if p.id == 0 else Skins.zone(bot_skin.get(p.id, skin_name))

func _tex_head(p: Player) -> Texture2D:
	return tex_head if p.id == 0 else Skins.preview(bot_skin.get(p.id, skin_name))

# slowly drifting surface texture over the water (original: animated water shader)
func _water() -> void:
	var wt := UI.tex("BackgroundWater")
	var org := cam.position - Vector2(700, 1300)
	var off := Vector2(_t * 14.0, _t * 6.0)
	var step := 384.0
	var x0 := floorf((org.x - off.x) / step) * step + off.x
	var y0 := floorf((org.y - off.y) / step) * step + off.y
	for iy in 8:
		for ix in 5:
			draw_texture_rect(wt, Rect2(x0 + ix * step, y0 + iy * step, step, step), false, Color(1, 1, 1, 0.16))

# reveal radius (screen px) of a capture animation: the new land is uncovered from its centre outward over the first 0.7 s
func _reveal_r(cp: Dictionary) -> float:
	var a: float = clampf((_t - cp.t0) / 0.7, 0.0, 1.0)
	return cp.r * S * 1.2 * (1.0 - pow(1.0 - a, 2.0))

# hides the part of the freshly captured area the wave has not reached yet (drawn right after the zones, under trails and heads)
func _capture_cover() -> void:
	for cp in _caps:
		if _t - cp.t0 >= 0.7:
			continue
		var pp := _cap_poly(cp)
		if pp.is_empty():
			continue
		var circ := PackedVector2Array()
		var sc := w2s(cp.c)
		var rr := _reveal_r(cp)
		for i in 40:
			circ.append(sc + Vector2.from_angle(TAU * i / 40.0) * rr)
		for piece in Geometry2D.clip_polygons(pp, circ):
			if not Geometry2D.is_polygon_clockwise(piece) and Geometry2D.triangulate_polygon(piece).size() >= 3:
				draw_colored_polygon(piece, MINT)

# screen polygon of a capture animation, converted and checked once (empty when it cannot be drawn)
func _cap_poly(cp: Dictionary) -> PackedVector2Array:
	if not cp.has("pp"):
		var pp := _poly(cp.poly)
		cp["pp"] = pp if Geometry2D.triangulate_polygon(pp).size() >= 3 else PackedVector2Array()
	return cp["pp"]

func _capture_fx() -> void:
	var keep: Array = []
	for cp in _caps:
		var a: float = (_t - cp.t0) / 1.5
		if a >= 1.0:
			continue
		keep.append(cp)
		var pp := _cap_poly(cp)
		if pp.is_empty():
			continue
		var flash := clampf(1.0 - a * 1.6, 0.0, 1.0)
		var circ := PackedVector2Array()
		var sc0 := w2s(cp.c)
		for i in 40:
			circ.append(sc0 + Vector2.from_angle(TAU * i / 40.0) * _reveal_r(cp))
		for inside in Geometry2D.intersect_polygons(pp, circ):
			if not Geometry2D.is_polygon_clockwise(inside) and Geometry2D.triangulate_polygon(inside).size() >= 3:
				draw_colored_polygon(inside, Color(1, 1, 1, 0.92 * flash))
		var sc := w2s(cp.c)
		var R: float = cp.r * S * 1.25
		var rr := R * (1.0 - pow(1.0 - a, 2.0))
		draw_arc(sc, rr, 0.0, TAU, 72, Color(1.0, 0.72, 0.9, 0.8 * (1.0 - a)), 46.0 * (1.0 - a) + 6.0)
		draw_arc(sc, rr * 0.82, 0.0, TAU, 72, Color(0.7, 0.92, 1.0, 0.7 * (1.0 - a)), 24.0 * (1.0 - a) + 3.0)
		draw_arc(sc, rr * 1.1, 0.0, TAU, 72, Color(1, 1, 1, 0.65 * (1.0 - a)), 18.0)
		var st := UI.tex("Star_4")
		for k in 7:
			var ang: float = k * 0.9 + float(cp.t0) * 3.0
			var pr := rr * (0.35 + 0.1 * k) * 0.9
			var q := sc + Vector2.from_angle(ang) * pr
			var sz := 46.0 * (1.0 - a) * (0.6 + 0.4 * sin(_t * 12.0 + k))
			draw_texture_rect(st, Rect2(q - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(1, 1, 1, 0.9 * (1.0 - a)))
	_caps = keep

func _speed_lines(p: Player) -> void:
	var c := w2s(_dpos(p))
	var dir := Vector2(cos(p.heading), -sin(p.heading))
	var perp := Vector2(-dir.y, dir.x)
	for k in [-1, 0, 1]:
		var a0: Vector2 = c - dir * 38.0 + perp * (k * 17.0)
		var len := 90.0 + 26.0 * sin(_t * 22.0 + k * 1.7)
		draw_line(a0, a0 - dir * len, Color(1, 1, 1, 0.55), 6.0)
		draw_line(a0 - dir * len * 0.3, a0 - dir * len, Color(1, 1, 1, 0.25), 3.0)

# screen-space bounding box test against the visible area (zones and trails far away are not drawn: Godot triangulates every polygon each frame)
func _visible(pp: PackedVector2Array) -> bool:
	if pp.is_empty():
		return false
	var lo := pp[0]
	var hi := pp[0]
	for v in pp:
		lo = lo.min(v)
		hi = hi.max(v)
	var half := Vector2(540, 1212) / maxf(cam.zoom.x, 0.1) * 1.3
	return Rect2(lo, hi - lo).intersects(Rect2(cam.position - half, half * 2.0))

# Everything needed to draw one zone polygon, cached by polygon content so it is only rebuilt when that zone changes:
# bounding box (screen px) at once, and on first sight the rounded outline (Rounding) as screen-space meshes (triangulated
# once, not on every frame) with its outline ring.
var _zone_cache := {}      # polygon hash -> {src, rect (screen px), parts: null or [[mesh with UVs, ring]], frame}
func _zone_entry(poly0: PackedVector2Array) -> Dictionary:
	if poly0.size() < 3:
		return {}
	var h := hash(poly0)
	var e = _zone_cache.get(h)
	if e == null or e.src != poly0:
		var pp0 := _poly(poly0)
		var lo := pp0[0]
		var hi := pp0[0]
		for v in pp0:
			lo = lo.min(v)
			hi = hi.max(v)
		e = {"src": poly0, "rect": Rect2(lo, hi - lo).grow(20.0), "parts": null, "frame": 0}
		_zone_cache[h] = e
	e.frame = Engine.get_process_frames()
	return e

func _zone_parts(e: Dictionary) -> Array:
	if e.parts == null:
		var parts: Array = []
		var rounded: Array = Rounding.close_corners(e.src, C.ZONE_CORNER_RADIUS) if C.ZONE_CORNER_RADIUS > 0.0 else [e.src]
		for poly in rounded:
			var pp := _poly(poly)
			var uv := PackedVector2Array()
			for v in pp:
				uv.append(v / 512.0)          # 1 texture px = 1 viewport px (golden sprinkle size)
			var m := UI.poly_mesh(pp, uv)
			if m == null:
				continue
			var ring := pp.duplicate()
			ring.append(pp[0])
			parts.append([m, ring])
		e.parts = parts
	return e.parts

# drops cache entries of zones that have not been drawn for a while (changed or gone); runs every few seconds, not per lookup
func _trim_zone_cache() -> void:
	var now := Engine.get_process_frames()
	if now % 120 != 0:
		return
	for k in _zone_cache.keys():
		if now - _zone_cache[k].frame > 120:
			_zone_cache.erase(k)

func _draw() -> void:
	if sim == null:
		return
	if _bands.is_empty():
		_make_bands()
	draw_rect(Rect2(-4000, -4000, 8000, 8000), SEA)
	_water()
	var w2s_xf := Transform2D(Vector2(S, 0), Vector2(0, -S), Vector2.ZERO)        # world (y up, units) -> canvas (y down, px)
	for bd in _bands:
		draw_mesh(bd[0], null, w2s_xf, bd[1])
	if _arena_mesh != null:
		draw_mesh(_arena_mesh, null, w2s_xf, MINT)
	var half := Vector2(540, 1212) / maxf(cam.zoom.x, 0.1) * 1.3
	var view := Rect2(cam.position - half, half * 2.0)
	var side_xf := Transform2D(0.0, Vector2(0, 14))          # the darker "side" of a zone: the same mesh drawn 14 px lower
	for p in sim.players:
		if p.zone.polys.is_empty():
			continue
		var zt := _tex_zone(p)
		var col := pcolor(p.id)
		var side_col := col.darkened(0.38)
		var top_col := Color.WHITE if zt != null else col
		for poly0 in p.zone.polys:
			var e := _zone_entry(poly0)
			if e.is_empty():
				continue
			var r: Rect2 = e.rect
			if not r.intersects(view):
				continue
			for part in _zone_parts(e):
				draw_mesh(part[0], null, side_xf, side_col)
				draw_mesh(part[0], zt, Transform2D.IDENTITY, top_col)
				draw_polyline(part[1], Color(1, 1, 1, 0.35), 3.0)
	_trim_zone_cache()
	_capture_cover()
	for p in sim.players:
		if p.trail.size() >= 1:
			var pts := _poly(p.trail)
			var head := w2s(_dpos(p))
			if p.trail[p.trail.size() - 1] == p.pos:
				pts[pts.size() - 1] = head          # the newest trail point is the head itself: follow the interpolated head
			else:
				pts.append(head)
			if pts.size() >= 2 and _visible(pts):
				draw_polyline(pts, pcolor(p.id).lightened(0.55), C.TRAIL_HALF_WIDTH * 2.0 * S, true)
				draw_polyline(pts, pcolor(p.id).darkened(0.1), 3.0, true)
				var n := pts.size()
				if n >= 3:
					draw_polyline(pts.slice(maxi(0, n - 7)), Color(1, 1, 1, 0.8), 34.0, true)     # bright streak behind the head
	for p in sim.players:
		if not p.alive:
			continue
		var c := w2s(_dpos(p))
		draw_set_transform(c + Vector2(0, 30), 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, 38, Color(0, 0, 0.2, 0.18))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if p.id == 0:
			_speed_lines(p)
		draw_texture_rect(UI.tex("Glow"), Rect2(c - Vector2(95, 95), Vector2(190, 190)), false, Color(1, 1, 1, 0.55))
		draw_texture_rect(_tex_head(p), Rect2(c - Vector2(46, 46), Vector2(92, 92)), false)
	_capture_fx()

var _was_edge := false
var _revive_snd := false
var _end_snd := false
# edge-riding sounds (original: EdgingOn / EdgingLoop / EdgingOff)
func _edge_sound() -> void:
	var edge: bool = sim.players[0].alive and sim.players[0].at_edge
	if edge and not _was_edge:
		Sfx.play("EdgingOn")
		Sfx.loop_start("EdgingLoop")
	elif _was_edge and not edge:
		Sfx.loop_stop("EdgingLoop")
		Sfx.play("EdgingOff")
	_was_edge = edge

func _end_sounds() -> void:
	if sim.awaiting_revive and not _revive_snd:
		_revive_snd = true
		Sfx.loop_stop("EdgingLoop")
		Sfx.play("PaperIO_Notification_Amaj")
	elif not sim.awaiting_revive:
		_revive_snd = false
	if sim.match_over and not _end_snd:
		_end_snd = true
		Sfx.loop_stop("EdgingLoop")
		Sfx.play("PaperIO_Country_Completed_Amaj" if sim.match_reason == "complete" else "PaperIO_GameOver")
