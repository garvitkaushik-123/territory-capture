extends T
func test_tick_and_speed() -> void:
	eq(C.TICK_HZ, 30, "tick rate")
	near(C.DT * C.TICK_HZ, 1.0, 1e-9, "dt")
	# golden C_straight: 20 px per tick at 60 px/unit
	near(C.PLAYER_SPEED * C.DT * C.PX_PER_UNIT, 20.0, 0.01, "px per tick")
func test_start_zone() -> void:
	near(PI * C.START_RADIUS * C.START_RADIUS, 28.27, 0.01, "start disc area")
	eq(C.START_POINTS, 50, "start points")
func test_collision_constants() -> void:
	near(C.BODY_CONTACT, 2.0 * C.PLAYER_RADIUS, 1e-9, "contact = 2R")
