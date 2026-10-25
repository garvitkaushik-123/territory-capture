extends T
func test_swipe_directions_match_golden_mapping() -> void:
	var s := Steer.new()
	s.press(Vector2(500, 1500))
	near(s.move(Vector2(800, 1500)), 0.0, 1e-9, "finger right => heading right")
	near(s.move(Vector2(800, 1100)), PI / 2, 1e-9, "finger up (screen y down) => heading +y (world up)")
	near(absf(s.move(Vector2(400, 1100))), PI, 1e-9, "finger left => heading left")
	near(s.move(Vector2(400, 1500)), -PI / 2, 1e-9, "finger down => heading -y")
func test_threshold_and_press_state() -> void:
	var s := Steer.new()
	ok(is_nan(s.move(Vector2(100, 100))), "no direction before press")
	s.press(Vector2(0, 0))
	ok(is_nan(s.move(Vector2(5, 5))), "below 12 px: no new direction")
	ok(not is_nan(s.move(Vector2(20, 0))), "above threshold: direction")
	s.release()
	ok(is_nan(s.move(Vector2(200, 0))), "after release: nothing")
