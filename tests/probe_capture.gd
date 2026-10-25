# not a test (no test_ prefix): godot --headless --path clone -s tests/probe_capture.gd
extends SceneTree
func _init() -> void:
	for legs in [20, 24, 28]:
		var s := Sim.new()
		s.arena = Arena.load_named("circle_128")
		s.add_player(Vector2.ZERO)
		var ang := [0.0, PI / 2, PI, -PI / 2]
		for i in 4:
			s.queue_input(0, i * legs, ang[i])
		var before := s.players[0].zone.area()
		while s.events.is_empty() and s.tick < 300:
			s.step()
		print("legs=%d ticks -> capture at tick %d gain %.1f u^2 (zone %.1f -> %.1f, %.2f%% -> %.2f%%)" % [legs, s.tick, s.events[0].gain, before, s.players[0].zone.area(), before / 2826.0 * 100, s.percent(s.players[0])])
	quit()
