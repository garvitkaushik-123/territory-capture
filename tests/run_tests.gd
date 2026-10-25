# usage: godot --headless --path clone -s tests/run_tests.gd
extends SceneTree
func _init() -> void:
	T.tree = self
	var failed := 0
	var checks := 0
	var dir := DirAccess.open("res://tests")
	var files := Array(dir.get_files()).filter(func(f): return f.begins_with("test_") and f.ends_with(".gd"))
	files.sort()
	for f in files:
		var sc = load("res://tests/" + f)
		if sc == null:
			print("FAIL ", f, ": script failed to load")
			failed += 1
			continue
		var t = sc.new()
		for m in t.get_method_list():
			if String(m.name).begins_with("test_"):
				t.call(m.name)
		checks += t.checks
		for n in t.notes:
			print("NOTE ", f, ": ", n)
		for msg in t.fails:
			failed += 1
			print("FAIL ", f, ": ", msg)
		print("%s: %d checks, %d failures" % [f, t.checks, t.fails.size()])
	print("TOTAL %d checks, %d failures" % [checks, failed])
	quit(1 if failed > 0 else 0)
