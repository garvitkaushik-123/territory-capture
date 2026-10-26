extends T
# Every view script must compile. The other tests only touch sim/ code, so a parse error in view/ (a method that does not exist,
# a typo) used to pass CI and then break the game scene on the phone.
func test_every_view_script_compiles() -> void:
	var dir := DirAccess.open("res://view")
	var n := 0
	for f in dir.get_files():
		if not f.ends_with(".gd"):
			continue
		var s = load("res://view/" + f)
		ok(s != null and s.can_instantiate(), "view/%s compiles" % f)
		n += 1
	ok(n >= 10, "found the view scripts (%d)" % n)
