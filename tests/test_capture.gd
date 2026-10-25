extends T
# Compact loop like golden L_compact_loop: right/up/left/down, 24 ticks (0.8 s) per leg, from the spawn disc.
func _loop(legs: int, arena: Arena = null) -> Sim:
	var s := Sim.new()
	s.arena = arena
	s.add_player(Vector2.ZERO)
	var ang := [0.0, PI / 2, PI, -PI / 2]
	for i in 4:
		s.queue_input(0, i * legs, ang[i])
	return s
func test_closing_loop_captures() -> void:
	var s := _loop(24)
	s.run(24 * 4 + 20)
	var p := s.players[0]
	var caps := s.events.filter(func(e): return e.type == "capture")
	eq(caps.size(), 1, "one capture event")
	ok(caps[0].gain > 40.0 and caps[0].gain < 110.0, "gain %.1f u^2 (golden ~80 for ~9x9 loop)" % caps[0].gain)
	ok(p.zone.contains(Vector2(4, 4)), "loop interior (4,4) is now owned")
	var s2 := _loop(24)
	while s2.events.is_empty() and s2.tick < 200:
		s2.step()
	eq(s2.players[0].trail.size(), 0, "trail cleared on the capture tick")
func test_out_and_back_gains_little() -> void:
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	s.queue_input(0, 0, 0.0)
	s.queue_input(0, 24, PI)
	s.run(60)
	var caps := s.events.filter(func(e): return e.type == "capture")
	ok(caps.size() == 1 and caps[0].gain < 30.0, "thin strip only (gain %.1f)" % (caps[0].gain if caps.size() else -1.0))
func test_percent_label_scale() -> void:
	var s := _loop(24, Arena.load_named("circle_128"))
	var p := s.players[0]
	var before := s.percent(p)
	near(before, 28.2 / 2826.0 * 100.0 + C.PERCENT_OFFSET, 0.02, "start disc percent of circle_128 (area share + 0.5)")
	s.run(24 * 4 + 20)
	ok(s.percent(p) > before * 2.5, "area label more than 2.5x after loop: %.2f -> %.2f" % [before, s.percent(p)])
func test_capture_clipped_to_arena() -> void:
	var s := Sim.new()
	s.arena = Arena.load_named("circle_128")
	s.add_player(Vector2(22, 0))
	var ang := [0.0, PI / 2, PI, -PI / 2]
	for i in 4:
		s.queue_input(0, i * 24, ang[i])
	s.run(24 * 4 + 20)
	for poly in s.players[0].zone.polys:
		for pt in poly:
			ok(pt.length() <= 30.02, "zone point inside arena")
func test_self_crossing_loop_still_fills() -> void:
	# figure-8 style: strip-union fills enclosed region even when the path crosses itself
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	var ang := [0.0, PI / 2, PI, -PI / 2, 0.0, PI / 2]
	for i in ang.size():
		s.queue_input(0, i * 24, ang[i])
	s.run(24 * 6 + 20)
	ok(s.players[0].zone.area() > 60.0, "area %.1f" % s.players[0].zone.area())
