extends T
func _load(n: String) -> Array:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/arenas/%s.json" % n))
	return d.points
func _area(p: Array) -> float:
	var a := 0.0
	for i in p.size():
		var q = p[(i + 1) % p.size()]
		a += p[i][0] * q[1] - q[0] * p[i][1]
	return absf(a) * 0.5
func test_circle_arena() -> void:
	var p := _load("circle_128")
	eq(p.size(), 128, "circle points")
	near(_area(p), 2826.0, 5.0, "circle area (pi*30^2)")
func test_all_arenas_fit_60x60() -> void:
	for n in ["2_pockets", "3_pockets", "capsule", "diamond", "hourglass", "org_1", "sparkle", "star", "triangle", "TeamBattleCircularArena"]:
		for pt in _load(n):
			ok(absf(pt[0]) <= 30.01 and absf(pt[1]) <= 30.01, "%s point inside +-30" % n)
