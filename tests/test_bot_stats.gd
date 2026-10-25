extends T
# Bot behaviour against the original's measured statistics (tools/bot_stats.py over the Frida traces, DIFFS D16/D51):
# time outside the own zone 0.32-0.40 (median/mean), 0.144 captures per bot-second, 0.7-1.5 trail kills per bot-minute, speed ~10.5 u/s.
func test_bot_statistics_in_the_original_range() -> void:
	var out_t := 0.0
	var bot_t := 0.0
	var caps := 0
	var kills := 0
	for seed_value in [11, 12]:
		var s := Sim.new()
		s.arena = Arena.load_country("Mexico")
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		s.add_player(s.arena.random_interior(rng, 6.0, [], 0.0))
		Population.setup(s, rng, seed_value, 18)
		s.players[0].invuln_until = 1 << 30
		var seen := 0
		for t in 1500:
			s.step()
			if s.match_over or s.awaiting_revive or not s.players[0].alive:
				s.match_over = false
				s.awaiting_revive = false
				s.players[0].alive = true
				s.players[0].zone = Zone.disc(s.players[0].pos, C.START_RADIUS, C.START_POINTS)
			if t < s.go_tick:
				seen = s.events.size()
				continue
			for p in s.players:
				if p.id != 0 and p.alive:
					bot_t += 1.0 / 30.0
					if p.trail.size() > 3:
						out_t += 1.0 / 30.0
			while seen < s.events.size():
				var e: Dictionary = s.events[seen]
				seen += 1
				if e.type == "capture" and e.pid != 0 and e.gain / s.arena.area() * 100.0 > 0.05:
					caps += 1
				elif e.type == "death" and e.pid != 0 and e.get("why", "") == "trail":
					kills += 1
	var out_frac := out_t / bot_t
	var cap_rate := caps / bot_t
	var kill_rate := kills / (bot_t / 60.0)
	print("  bots: outside %.2f, captures %.3f/s, trail kills %.2f/min over %.0f bot-s" % [out_frac, cap_rate, kill_rate, bot_t])
	ok(out_frac > 0.22 and out_frac < 0.55, "time outside the zone %.2f (original 0.32-0.40)" % out_frac)
	ok(cap_rate > 0.07 and cap_rate < 0.40, "captures per bot-second %.3f (original 0.144, clone is about 2x: DIFFS D51)" % cap_rate)
	ok(kill_rate > 0.4 and kill_rate < 2.6, "trail kills per bot-minute %.2f (original 0.7-1.5)" % kill_rate)
