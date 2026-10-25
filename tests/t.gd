# Minimal test base: tests extend T, define test_* methods, use ok()/eq()/near().
class_name T
extends RefCounted
static var tree: SceneTree          # set by run_tests.gd so tests can add nodes
var fails: Array[String] = []
var checks := 0
var notes: Array[String] = []
func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond: fails.append(msg)
func eq(a, b, msg: String) -> void:
	ok(a == b, "%s: expected %s got %s" % [msg, str(b), str(a)])
func near(a: float, b: float, tol: float, msg: String) -> void:
	ok(absf(a - b) <= tol, "%s: expected %s +-%s got %s" % [msg, str(b), str(tol), str(a)])
func note(msg: String) -> void:
	notes.append(msg)
