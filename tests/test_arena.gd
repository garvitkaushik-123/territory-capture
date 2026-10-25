extends T
func test_contains_and_area() -> void:
	var a := Arena.load_named("circle_128")
	ok(a.contains(Vector2.ZERO), "centre inside")
	ok(a.contains(Vector2(29.9, 0)), "29.9 inside r=30")
	ok(not a.contains(Vector2(31, 0)), "31 outside")
	near(a.area(), 2826.0, 5.0, "area")
func test_closest_point_on_boundary() -> void:
	var a := Arena.load_named("circle_128")
	var c := a.closest_point(Vector2(40, 0))
	near(c.length(), 30.0, 0.02, "closest point lies on r=30")
	near(c.y, 0.0, 0.3, "and straight toward the query")
func test_wall_run_stays_inside_and_slides() -> void:
	var s := Sim.new()
	s.arena = Arena.load_named("circle_128")
	s.add_player(Vector2(20, 0))
	s.queue_input(0, 0, deg_to_rad(20))   # heading into the wall at a shallow angle
	for i in 150:
		s.step()
		ok(s.arena.contains(s.players[0].pos), "inside at tick %d" % i)
	ok(s.players[0].at_edge, "at_edge flag set while riding the wall")
	ok(s.players[0].pos.y > 5.0, "slid along the wall (y=%.1f)" % s.players[0].pos.y)
	near(s.players[0].pos.length(), 30.0, 0.05, "hugging the boundary")
func test_edge_flag_threshold() -> void:
	var s := Sim.new()
	s.arena = Arena.load_named("circle_128")
	var p := s.add_player(Vector2(10, 0))
	s.queue_input(0, 0, PI)    # away from the wall
	s.run(3)
	ok(not p.at_edge, "centre area is not at edge")
func test_every_arena_loads_with_positive_area() -> void:
	for n in ["2_pockets", "3_pockets", "capsule", "circle_128", "diamond", "hourglass", "org_1", "sparkle", "star", "triangle", "TeamBattleCircularArena"]:
		ok(Arena.load_named(n).area() > 1000.0, n + " area > 1000")
