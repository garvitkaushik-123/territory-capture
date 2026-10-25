extends T
func test_spacing_rule() -> void:
	var t := PackedVector2Array()
	ok(Trail.maybe_add(t, Vector2.ZERO), "first point always added")
	ok(not Trail.maybe_add(t, Vector2(0.2, 0)), "0.2 < sqrt(0.05)=0.2236 not added")
	ok(Trail.maybe_add(t, Vector2(0.23, 0)), "0.23 added")
	eq(t.size(), 2, "two points")
func test_trail_grows_only_outside_zone() -> void:
	var s := Sim.new()
	var p := s.add_player(Vector2.ZERO)
	s.queue_input(0, 0, 0.0)
	s.run(3)                      # 1 unit travelled: still inside r=3
	eq(p.trail.size(), 0, "no trail inside own zone")
	s.run(30)
	ok(p.trail.size() > 20, "trail built outside zone (%d pts)" % p.trail.size())
	for i in range(1, p.trail.size()):
		ok(p.trail[i].distance_squared_to(p.trail[i - 1]) >= C.TRAIL_POINT_SQ - 1e-6, "spacing at %d" % i)
func test_trail_starts_at_zone_edge() -> void:
	var s := Sim.new()
	var p := s.add_player(Vector2.ZERO)
	s.queue_input(0, 0, 0.0)
	s.run(15)
	ok(p.trail[0].x > 2.4 and p.trail[0].x <= 3.0, "first point is the last position inside the disc (x=%.2f)" % p.trail[0].x)
