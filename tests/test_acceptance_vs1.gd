extends T
# VS1 acceptance (PLAN.md section 4) against golden recordings. Numbers are emitted as NOTE lines for DIFFS.md.

func _loop(legs: int) -> Sim:
	var s := Sim.new()
	s.arena = Arena.load_named("circle_128")
	s.add_player(Vector2.ZERO)
	var ang := [0.0, PI / 2, PI, -PI / 2]
	for i in 4:
		s.queue_input(0, i * legs, ang[i])
	return s

func test_a1_straight_run_speed_golden_C() -> void:
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	s.queue_input(0, 0, 0.0)
	s.step()
	var prev := s.players[0].pos
	var worst := 0.0
	var sum := 0.0
	for i in 89:
		s.step()
		var px := (s.players[0].pos - prev).length() * C.PX_PER_UNIT
		worst = maxf(worst, absf(px - 20.0))
		sum += px
		prev = s.players[0].pos
	ok(worst <= 0.4, "px per tick within 20 +-0.4 (worst dev %.3f)" % worst)
	note("A1 speed: mean %.3f px/tick at 60 px/u (golden C: 20.1-20.8, mode 20) = %.2f u/s" % [sum / 89.0, sum / 89.0 / C.PX_PER_UNIT * C.TICK_HZ])

func test_a2_idle_before_first_input_golden_A() -> void:
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	s.run(90)
	eq(s.players[0].pos, Vector2.ZERO, "no movement without input")

func test_a3_start_disc() -> void:
	var s := Sim.new()
	var p := s.add_player(Vector2.ZERO)
	eq(p.zone.polys[0].size(), 50, "50 points")
	var r := 0.0
	for v in p.zone.polys[0]:
		r = maxf(r, v.length())
	near(r, 3.0, 1e-6, "radius 3.0")
	near(p.zone.area(), 28.2, 0.15, "area ~ pi r^2")

func test_a4_trail_spacing() -> void:
	var s := Sim.new()
	var p := s.add_player(Vector2.ZERO)
	s.queue_input(0, 0, 0.0)
	s.run(60)
	var lo := INF
	var hi := 0.0
	for i in range(2, p.trail.size()):
		var d := p.trail[i].distance_to(p.trail[i - 1])
		lo = minf(lo, d)
		hi = maxf(hi, d)
	ok(lo >= sqrt(C.TRAIL_POINT_SQ) - 1e-6 and hi < sqrt(C.TRAIL_POINT_SQ) + 0.35, "spacing %.3f..%.3f in [0.2236, 0.5736)" % [lo, hi])
	note("A4 trail spacing %.3f..%.3f u (rule >= 0.2236, one tick = 0.333)" % [lo, hi])

func test_a5_capture_gain_golden_L() -> void:
	# golden L: 0.66 % -> 2.54 % = x3.85 zone growth for ~9x9 loop (legs 0.8 s + swipe latency)
	var best_leg := 0
	var best_err := INF
	for legs in [22, 24, 25, 26, 27, 28]:
		var s := _loop(legs)
		var before := s.players[0].zone.area()
		while s.events.is_empty() and s.tick < 400:
			s.step()
		var gain: float = s.events[0].gain
		var ratio: float = (before + gain) / before
		note("A5 legs=%d ticks: gain %.1f u^2, zone x%.2f" % [legs, gain, ratio])
		if absf(ratio - 3.85) < best_err:
			best_err = absf(ratio - 3.85)
			best_leg = legs
	ok(best_err < 0.3, "some leg length in 22-28 ticks reproduces x3.85 within 0.3 (best leg %d, err %.2f)" % [best_leg, best_err])
	ok(best_leg >= 24 and best_leg <= 28, "matching leg length plausible for 0.8 s swipes at 30 Hz (24-28 ticks)")

func test_a6_steering_and_corner_radius_golden_H_K() -> void:
	var s := Sim.new()
	var p := s.add_player(Vector2.ZERO)
	s.queue_input(0, 0, 0.0)
	s.queue_input(0, 30, PI / 2)
	s.run(30)
	var n := 0
	while absf(p.heading - PI / 2) > 1e-9 and n < 30:
		s.step()
		n += 1
	var r := n * C.PLAYER_SPEED * C.DT / (PI / 2)
	ok(r > 1.1 and r < 1.5, "corner radius %.2f near v/omega = 10/8 = 1.25 (golden trail-corner fit 0.35-0.7 measured the ribbon edge, D26)" % r)
	note("A6 effective corner radius %.2f u (code: v/omega 1.25; golden H fit 0.35-0.7 median 0.52, discrepancy D26)" % r)
	for pair in [[0.0, Vector2(1, 0)], [PI / 2, Vector2(0, 1)], [PI, Vector2(-1, 0)], [-PI / 2, Vector2(0, -1)]]:
		var q := Sim.new()
		var qp := q.add_player(Vector2.ZERO)
		q.queue_input(0, 0, pair[0])
		q.run(14)
		var before := qp.pos
		q.step()
		var dir: Vector2 = (qp.pos - before).normalized()
		ok(dir.dot(pair[1]) > 0.999, "swipe %.2f rad: moves toward %s once the turn completes" % [pair[0], str(pair[1])])

func test_a7_trail_kill_ends_match_with_killer_golden_K() -> void:
	var s := Sim.new()
	s.add_player(Vector2(0, 0))
	s.add_player(Vector2(5, 12))
	s.queue_input(0, 0, 0.0)
	s.queue_input(1, 0, -PI / 2)
	s.run(200)
	ok(s.awaiting_revive, "death offers a revive (user answer)")
	s.decline_revive()
	ok(s.match_over and s.match_reason == "dead", "declining ends the match")
	eq(s.result().killer, 1, "result names the killer")

func test_a8_players_pass_through() -> void:
	var s := Sim.new()
	var a := s.add_player(Vector2(0, 0))
	var b := s.add_player(Vector2(0.4, 0.3))
	s.step()
	ok(a.pos == Vector2(0, 0) and b.pos == Vector2(0.4, 0.3), "overlapping players are untouched (user answer: pass through)")

func test_a9_camera_centred_on_player_golden_002() -> void:
	var g = load("res://view/game.gd").new()
	T.tree.root.add_child(g)
	if g.sim == null:
		g._ready()                                   # SceneTree not running yet inside the test runner's _init
	g.sim.queue_input(0, 0, 0.0)
	g._process(0.2)
	var p: Player = g.sim.players[0]
	# the camera follows the drawn (interpolated) head: between the last two sim positions, so at most one tick behind
	near(g.cam.position.x, g.w2s(g._dpos(p)).x, 1e-6, "camera x follows the drawn player")
	near(g.cam.position.y, g.w2s(g._dpos(p)).y, 1e-6, "camera y follows the drawn player")
	ok(g.cam.position.distance_to(g.w2s(p.pos)) <= p.speed * C.DT * g.S + 1e-3, "camera at most one tick behind the sim position")
	near(g.S, 60.0, 1e-9, "60 px per unit")
	g.get_parent().remove_child(g)
	g.free()

func test_a10_percent_label_scale_golden_L() -> void:
	var s := Sim.new()
	s.arena = Arena.load_named("circle_128")
	s.percent_base = C.PERCENT_BASE
	var p := s.add_player(Vector2.ZERO)
	near(s.percent(p), 0.683, 0.01, "start zone label 0.68 % (Frida, Mexico: 0.5 + 100 * 28.27 / 15447)")
	s.add_player(Vector2(20, 0))
	s.players[1].zone.absorb(Zone.disc(Vector2(20, 5), 3.0, 50).polys)
	ok(s.percent(s.players[1]) > s.percent(p), "bigger zone => bigger label")
