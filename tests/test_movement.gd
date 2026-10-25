extends T
func test_straight_run_speed() -> void:
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	s.queue_input(0, 0, 0.0)
	s.run(90)   # 3 s
	near(s.players[0].pos.x, 30.0, 0.01, "10 u/s for 3 s (golden C_straight 20 px/tick)")
	near(s.players[0].pos.y, 0.0, 1e-6, "no drift")
func test_turn_rate_limit() -> void:
	near(Movement.turn_toward(0.0, PI / 2, C.TURN_RATE * C.DT), C.TURN_RATE * C.DT, 1e-9, "one tick turns at most TURN_RATE*dt")
	near(Movement.turn_toward(0.0, 0.1, C.TURN_RATE * C.DT), 0.1, 1e-9, "small turn snaps to target")
func test_turns_take_shorter_way() -> void:
	var h := Movement.turn_toward(PI - 0.1, -PI + 0.1, 1.0)
	near(h, -PI + 0.1, 1e-9, "crosses +-pi (0.2 rad) instead of the long way")
	var h2 := Movement.turn_toward(PI - 0.1, -PI + 0.1, 0.05)
	near(h2, wrapf(PI - 0.05, -PI, PI), 1e-9, "partial step goes the short way")
func test_90_degree_turn_takes_6_ticks() -> void:
	# 8 rad/s (BaseAngularSpeed 4 x rotation multiplier 2, CONFIRMED) at 30 Hz = 0.267 rad/tick -> 90 deg needs 6 ticks
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	s.queue_input(0, 0, 0.0)
	s.queue_input(0, 30, PI / 2)
	s.run(30 + 5)
	ok(absf(s.players[0].heading - PI / 2) > 1e-6, "not finished after 5 ticks")
	s.run(1)
	near(s.players[0].heading, PI / 2, 1e-6, "90 deg done after 6 ticks at 8 rad/s")
func test_corner_radius_is_speed_over_turn_rate() -> void:
	# Constant angular speed: radius = v / omega = 10 / 8 = 1.25 u (code-derived). The golden H trail-corner fit said 0.35-0.7 u
	# but that measured the rounded outer edge of a 0.9 u wide trail ribbon (DIFFS D26).
	var s := Sim.new()
	var p := s.add_player(Vector2.ZERO)
	s.queue_input(0, 0, 0.0)
	s.queue_input(0, 30, PI / 2)
	s.run(30)
	var turning_ticks := 0
	while absf(p.heading - PI / 2) > 1e-9 and turning_ticks < 30:
		s.step()
		turning_ticks += 1
	var r := turning_ticks * C.PLAYER_SPEED * C.DT / (PI / 2)
	ok(r > 1.1 and r < 1.5, "effective corner radius %.2f u near v/omega = 1.25" % r)
func test_bot_turn_boost_by_distance() -> void:
	near(Bot.turn_boost(1.0), 2.0, 1e-9, "full boost at <= 2")
	near(Bot.turn_boost(2.0), 2.0, 1e-9, "full boost at 2")
	near(Bot.turn_boost(4.0), 1.5, 1e-9, "half boost at 4")
	near(Bot.turn_boost(6.0), 1.0, 1e-9, "none at 6")
	near(Bot.turn_boost(20.0), 1.0, 1e-9, "none far away")
func test_boosted_bot_turns_faster() -> void:
	var s := Sim.new()
	var p := s.add_player(Vector2.ZERO)
	s.queue_input(0, 0, PI / 2, 2.0)
	s.step()
	near(p.heading, C.TURN_RATE * 2.0 * C.DT, 1e-9, "x2 angular speed")

func test_no_movement_when_dead() -> void:
	var s := Sim.new()
	var p := s.add_player(Vector2.ZERO)
	p.alive = false
	s.queue_input(0, 0, 0.0)
	s.run(10)
	eq(p.pos, Vector2.ZERO, "dead player stays")
