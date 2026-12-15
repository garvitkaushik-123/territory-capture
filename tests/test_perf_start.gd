extends T
# Diagnostics only (notes, no assertions): where does the start of a match spend its time, with the raw vs the smoothed
# arena and with 18 vs the current number of bots. Read the NOTE lines in the CI log.
const IDS := ["UnitedStatesofAmerica", "Mexico", "Brazil", "Russia"]
func _ms() -> float:
	return Time.get_ticks_usec() / 1000.0
func _new_sim(id: String, bots: int, corner: float) -> Sim:
	var s := Sim.new()
	s.arena = Arena.load_country(id, corner)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	s.add_player(s.arena.random_interior(rng, 6.0, [], 0.0))
	Population.setup(s, rng, 5, bots)
	return s
func test_start_of_match_cost() -> void:
	for id in IDS:
		var raw := Arena.load_country(id, 0.0)
		var t := _ms()
		var sm := Arena.load_country(id)
		var t_load := _ms() - t
		t = _ms()
		Geometry2D.triangulate_polygon(sm.points)
		var t_tri_sm := _ms() - t
		t = _ms()
		Geometry2D.triangulate_polygon(raw.points)
		var t_tri_raw := _ms() - t
		t = _ms()
		for i in 200:
			sm.dist_to_boundary(Vector2(i * 0.05, 0.3))
		var t_dist_sm := (_ms() - t) / 200.0
		t = _ms()
		for i in 200:
			raw.dist_to_boundary(Vector2(i * 0.05, 0.3))
		var t_dist_raw := (_ms() - t) / 200.0
		t = _ms()
		for i in 200:
			sm.near_dist(Vector2(i * 0.05, 0.3))
		var t_near_sm := (_ms() - t) / 200.0
		note("%s: arena verts raw %d smoothed %d | load %.1f ms | triangulate raw %.2f smoothed %.2f ms | dist_to_boundary per call raw %.3f smoothed %.3f ms | near_dist smoothed %.3f ms" % [id, raw.points.size(), sm.points.size(), t_load, t_tri_raw, t_tri_sm, t_dist_raw, t_dist_sm, t_near_sm])
		for corner in [0.0, C.ARENA_CORNER_RADIUS]:
			for bots in [18, C.BOT_START_COUNT]:
				t = _ms()
				var s := _new_sim(id, bots, corner)
				var t_setup := _ms() - t
				var sum := 0.0
				var worst := 0.0
				var n := s.go_tick + 90
				for i in n:
					t = _ms()
					s.step()
					var d := _ms() - t
					sum += d
					worst = maxf(worst, d)
				t = _ms()
				var polys := 0
				for p in s.players:
					for poly in p.zone.polys:
						Rounding.close_corners(poly, C.ZONE_CORNER_RADIUS)
						polys += 1
				var t_round := _ms() - t
				note("%s corner=%.1f bots=%2d: setup %.0f ms | step avg %.2f max %.1f ms over %d ticks | rounding all %d zone polys once %.1f ms" % [id, corner, bots, t_setup, sum / n, worst, n, polys, t_round])

# Diagnostics only: a minute of play with the game's bot setup; how big do zones get and what does a tick cost late in the match.
func test_one_minute_of_play() -> void:
	for id in ["Mexico", "Russia"]:
		var s := Sim.new()
		s.arena = Arena.load_country(id)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		s.add_player(s.arena.random_interior(rng, 6.0, [], 0.0))
		Population.setup(s, rng, 9, C.BOT_START_COUNT)
		s.enable_bot_respawn(C.BOT_MIN_ALIVE, 16)
		var sum := 0.0
		var worst := 0.0
		var n := 0
		for i in 60 * C.TICK_HZ:
			var t := _ms()
			s.step()
			var d := _ms() - t
			if i >= 50 * C.TICK_HZ:
				sum += d
				worst = maxf(worst, d)
				n += 1
		var verts := 0
		var most := 0
		for p in s.players:
			for poly in p.zone.polys:
				verts += poly.size()
				most = maxi(most, poly.size())
		note("%s after 60 s: %d players (alive or not), zone vertices total %d, largest polygon %d | step avg %.2f max %.1f ms over the last 10 s" % [id, s.players.size(), verts, most, sum / maxf(n, 1), worst])
