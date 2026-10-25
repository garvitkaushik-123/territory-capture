extends T
func test_players_pass_through_each_other() -> void:
	# user answer: head-on collisions have no effect, players pass through each other (no push-apart)
	var s := Sim.new()
	var a := s.add_player(Vector2(0, 0))
	var b := s.add_player(Vector2(1, 0))
	s.step()
	eq(a.pos, Vector2(0, 0), "A not pushed")
	eq(b.pos, Vector2(1, 0), "B not pushed")
	var c := s.add_player(Vector2(0, 0))
	s.step()
	eq(c.pos, Vector2(0, 0), "coincident players are fine")
	ok(a.alive and b.alive and c.alive, "nobody dies from overlapping")

func _two_runners(by: float = 12.0) -> Sim:
	# A runs right along y=0 building a trail; B starts above and runs down across it
	# (by=12 => crossing at tick ~36, after A's 32-tick spawn protection).
	var s := Sim.new()
	s.add_player(Vector2(0, 0))          # A id 0 (human)
	s.add_player(Vector2(5, by))         # B id 1
	s.queue_input(0, 0, 0.0)
	s.queue_input(1, 0, -PI / 2)
	return s
func test_trail_hit_kills_trail_owner_and_steals_zone() -> void:
	var s := _two_runners()
	s.human_id = 1                      # B is the human, A is a plain player (no revive flow)
	s.percent_base = C.PERCENT_BASE
	s.run(60)
	var a := s.players[0]
	var b := s.players[1]
	ok(not a.alive, "A (trail owner) died")
	ok(b.alive, "B (the one who touched the trail) lives")
	eq(a.killer, 1, "killer id is B")
	eq(b.kills, 1, "B kill count")
	near(b.speed, C.PLAYER_SPEED + C.SPEED_PER_KILL, 1e-9, "speed +0.5 per kill (CONFIRMED default)")
	eq(a.zone.polys.size(), 0, "victim zone removed")
	var gain := b.zone.area() - 28.27
	ok(gain > 28.27 * 0.95, "killer crossed the trail next to the victim zone and took it whole (D41): %.1f" % gain)
	eq(s.events.filter(func(e): return e.type == "death").size(), 1, "one death event")
func test_stolen_part_whole_when_killer_near_and_half_when_far() -> void:
	var s := Sim.new()
	var v := s.add_player(Vector2(0, 0))
	var k := s.add_player(Vector2(5, 0))
	var full := v.zone.area()
	near(Sim.area_of(s.stolen_part(v, k)), full, 0.01, "killer next to the zone: whole zone")
	k.pos = Vector2(40, 0)
	var half := Sim.area_of(s.stolen_part(v, k))
	ok(half > full * 0.4 and half < full * 0.6, "killer far away: about half (%.1f of %.1f)" % [half, full])
func test_human_trail_hit_starts_revive_offer_and_keeps_land() -> void:
	var s := _two_runners()               # A (id 0) is the human and is hit
	s.run(60)
	var a := s.players[0]
	ok(not a.alive and s.awaiting_revive, "human dead, revive offered")
	ok(a.zone.area() > 28.0, "land is kept while the offer is open")
	ok(not s.match_over, "match not over yet")
	var t := s.tick
	s.run(10)
	eq(s.tick, t, "sim frozen during the offer (original pauses bots)")
func test_accept_revive_respawns_in_own_zone() -> void:
	var s := _two_runners()
	s.run(60)
	var a := s.players[0]
	var area := a.zone.area()
	s.accept_revive()
	ok(a.alive and not s.awaiting_revive, "alive again")
	ok(a.zone.contains(a.pos), "respawned inside own zone")
	near(a.zone.area(), area, 1e-6, "land kept")
	ok(a.trail.size() == 0 and a.killer == -1, "clean state")
	s.run(5)
	ok(a.alive, "invulnerable right after reviving")
	ok(s.tick < a.invuln_until, "spawn protection active")
func test_decline_revive_ends_match() -> void:
	var s := _two_runners()
	s.run(60)
	s.decline_revive()
	ok(s.match_over and s.match_reason == "dead", "match over")
	eq(s.result().killer, 1, "killer reported")
func test_simultaneous_mutual_trail_touch_spares_the_human() -> void:
	var s := Sim.new()
	var a := s.add_player(Vector2(0, 0))        # human
	var b := s.add_player(Vector2(5, 10))
	a.started = true
	b.started = true
	a.pos = Vector2(4.8, 0)
	a.trail = PackedVector2Array([Vector2(3, 0), Vector2(4, 0), Vector2(4.8, 0)])
	b.pos = Vector2(4.5, 0.3)
	b.trail = PackedVector2Array([Vector2(4.5, 3), Vector2(4.5, 1.5), Vector2(4.5, 0.3)])
	Combat.step(s)
	ok(a.alive and not s.awaiting_revive, "human survives the tie (user rule)")
	ok(not b.alive and b.killer == 0, "the other player dies")
func test_own_trail_is_harmless() -> void:
	# user answer: touching your own trail does nothing
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	var legs := [[0, 0.0], [30, PI / 2], [42, PI], [56, -PI / 2]]   # right 10u, up 4u, left, then down across own first leg
	for l in legs:
		s.queue_input(0, l[0], l[1])
	s.run(100)
	ok(s.players[0].alive and not s.awaiting_revive, "crossing own trail does not kill")
func test_spawn_protection_blocks_trail_kill() -> void:
	var s := _two_runners(6.0)       # B crosses A's fresh trail at tick ~17 (< 32)
	s.run(28)
	ok(s.players[0].alive, "A protected during the first ~1 s (INVULN_TIME 1.05)")
	ok(s.tick < 32, "still inside protection window")
func test_capture_kills_player_inside_and_cuts_zones() -> void:
	var s := Sim.new()
	s.add_player(Vector2.ZERO)             # A
	var victim := s.add_player(Vector2(4, 4))   # stands still inside A's future loop (not started)
	var cutter := s.add_player(Vector2(9.5, 9.5))  # zone overlaps the loop corner; stands outside the loop
	var ang := [0.0, PI / 2, PI, -PI / 2]
	for i in 4:
		s.queue_input(0, i * 24, ang[i])
	var before_cut := cutter.zone.area()
	s.run(24 * 4)
	ok(not victim.alive, "player inside the newly captured area dies")
	eq(victim.killer, 0, "killed by the capturer")
	ok(cutter.alive, "player outside survives")
	ok(cutter.zone.area() < before_cut - 1.0, "overlapped zone was cut (%.1f -> %.1f)" % [before_cut, cutter.zone.area()])
