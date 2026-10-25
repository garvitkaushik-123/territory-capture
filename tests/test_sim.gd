extends T
func _mk() -> Sim:
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	return s
func test_tick_counts() -> void:
	var s := _mk()
	s.run(30)
	eq(s.tick, 30, "30 steps = 30 ticks (1 s)")
func test_idle_until_first_input() -> void:
	var s := _mk()
	s.run(30)
	eq(s.players[0].pos, Vector2.ZERO, "no movement before first input (golden A_idle_forward)")
func test_input_applies_at_its_tick() -> void:
	var s := _mk()
	s.queue_input(0, 10, 0.0)
	s.run(10)
	eq(s.players[0].pos, Vector2.ZERO, "still idle before tick 10")
	s.run(1)
	ok(s.players[0].pos.x > 0.0, "moved after input tick")
func test_replay_is_deterministic() -> void:
	var a := _mk()
	a.queue_input(0, 0, 0.0); a.queue_input(0, 20, 1.2); a.queue_input(0, 45, -2.0)
	a.run(90)
	var b := Sim.replay(a.input_log, null, [Vector2.ZERO])
	b.run(90)
	eq(a.state_hash(), b.state_hash(), "replay hash equals original")
	var c := _mk()
	c.queue_input(0, 0, 0.0); c.queue_input(0, 20, 1.3)
	c.run(90)
	ok(a.state_hash() != c.state_hash(), "different input => different hash")
