# not a test: godot --headless --path clone -s tests/probe_bots.gd  (bot behaviour summary over several seeds)
extends SceneTree
func _init() -> void:
	for seed_base in [1, 2, 3]:
		var s := Sim.new()
		s.arena = Arena.load_named("circle_128")
		s.add_player(Vector2.ZERO)
		var spots := [Vector2(-14, 10), Vector2(15, -9), Vector2(2, 20)]
		for i in 3:
			s.add_bot(spots[i], seed_base * 100 + i)
		s.run(1800)   # 60 s
		var row := "seed %d:" % seed_base
		for i in range(1, 4):
			var p := s.players[i]
			row += "  bot%d alive=%s area=%.0f kills=%d" % [i, str(p.alive), p.zone.area(), p.kills]
		var caps := s.events.filter(func(e): return e.type == "capture").size()
		var deaths := s.events.filter(func(e): return e.type == "death").size()
		print(row, "  captures=", caps, " deaths=", deaths)
	quit()
