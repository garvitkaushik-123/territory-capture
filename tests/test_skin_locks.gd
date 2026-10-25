extends T
func test_slot_counts_and_order() -> void:
	var all := Skins.list()
	var o := SkinLocks.ordered(all)
	eq(o.size(), 68, "all 68 skins placed")
	eq(SkinLocks.slots().size(), 68, "68 slots")
	var kinds := {"free": 0, "challenge": 0, "locked": 0}
	for s in SkinLocks.slots():
		kinds[s.type] += 1
	eq(kinds.free, 4, "4 free skins (4/68 in the capture)")
	eq(kinds.challenge, 22, "22 challenge cards")
	eq(kinds.locked, 42, "42 plain locked cards")
	eq([o[0].name, o[1].name, o[2].name, o[3].name], ["Cube", "Brain", "Donut", "Watermelon"], "capture order of the free skins")
func test_status_by_metric() -> void:
	var all := Skins.list()
	var d := Save.defaults()
	eq(SkinLocks.unlocked_count(d, all), 4, "fresh profile: only the free skins")
	var o := SkinLocks.ordered(all)
	var st := SkinLocks.status(d, o[7].name, all)          # slot 7 = Play 15 games
	eq(st.text, "Play 15 games", "slot 7 challenge text")
	eq([st.cur, st.target, st.unlocked], [0, 15, false], "0/15 locked")
	d.games = 15
	ok(SkinLocks.status(d, o[7].name, all).unlocked, "15 games unlocks it")
	d.games = 40
	eq(SkinLocks.status(d, o[7].name, all).cur, 15, "progress is capped at the target")
	eq(SkinLocks.status(d, o[40].name, all).type, "locked", "later cards are plain locked")
	ok(not SkinLocks.status(d, o[40].name, all).unlocked, "plain locked never unlocks")
	d.kills_total = 300
	ok(SkinLocks.status(d, o[11].name, all).unlocked, "300 kills unlocks Kill 300")
	d.countries = {"A": 100.0, "B": 100.0, "C": 99.0}
	eq(SkinLocks.metric_value(d, "countries"), 2, "only fully cleared countries count")
func test_streak_rules() -> void:
	eq(Save.streak_after("", "2026-10-25", 0), 1, "first day")
	eq(Save.streak_after("2026-10-25", "2026-10-25", 1), 1, "same day keeps it")
	eq(Save.streak_after("2026-10-25", "2026-10-26", 1), 2, "next day adds one")
	eq(Save.streak_after("2026-10-25", "2026-10-28", 5), 1, "a gap restarts it")
	eq(Save.streak_after("2026-10-31", "2026-11-01", 3), 4, "month boundary")
func test_add_match_records_stats_and_unlocks() -> void:
	Save.path = "user://test_save2.json"
	Save.write(Save.defaults())
	for i in 15:
		Save.add_match("Canada", 1.0, 1, 0)
	var d := Save.read()
	eq(d.games, 15, "15 games")
	eq(d.kills_total, 15, "kills accumulate")
	ok(d.unlocked.size() >= 2, "Play 15 games and Kill 15 opponents unlocked: %s" % [d.unlocked])
	var o := SkinLocks.ordered(Skins.list())
	ok(d.unlocked.has(o[7].name), "slot 7 recorded as unlocked")
	Save.path = "user://save.json"
