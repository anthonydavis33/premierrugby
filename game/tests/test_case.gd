class_name TestCase
extends RefCounted

var tree: SceneTree
var failures: PackedStringArray = []
var checks: int = 0
var _nodes: Array[Node] = []


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures.append(what)


func check_eq(actual: Variant, expected: Variant, what: String) -> void:
	check(actual == expected, "%s: expected %s, got %s" % [what, expected, actual])


func check_near(actual: float, expected: float, tolerance: float, what: String) -> void:
	check(absf(actual - expected) <= tolerance, "%s: expected %.3f, got %.3f" % [what, expected, actual])


func add_node(node: Node) -> void:
	_nodes.append(node)
	tree.root.add_child(node)


func cleanup() -> void:
	for node in _nodes:
		node.free()
	_nodes.clear()


static func sevens() -> MatchConfig:
	return load("res://config/sevens.tres")


static func input(stick: Vector2, buttons: int = 0) -> InputFrame:
	return InputFrame.create(stick, buttons)
