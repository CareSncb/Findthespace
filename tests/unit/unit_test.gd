extends RefCounted
## Base class for the project's headless unit tests (no add-on needed).
## A suite extends this file; every method named test_* is one test.
## Run all suites: see tests/unit/run_unit_tests.gd.

## The running SceneTree, for tests that need nodes inside the tree.
var tree: SceneTree
## Messages of failed assertions in the current test.
var failures: Array[String] = []

## Called before each test; override to build fixtures.
func before_each() -> void:
	pass

## Called after each test; override to free fixtures.
func after_each() -> void:
	pass

func assert_true(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func assert_false(condition: bool, message: String) -> void:
	assert_true(not condition, message)

func assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s (expected %s, got %s)" % [message, str(expected), str(actual)])

func assert_near(actual: float, expected: float, tolerance: float, message: String) -> void:
	if absf(actual - expected) > tolerance:
		failures.append("%s (expected %.4f ± %.4f, got %.4f)" % [message, expected, tolerance, actual])

## Add `node` to the tree root; it is freed after the test by free_later().
func add_to_tree(node: Node) -> Node:
	tree.root.add_child(node)
	_owned.append(node)
	return node

var _owned: Array[Node] = []

## Free every node added with add_to_tree(); called by the runner.
func free_owned() -> void:
	for node: Node in _owned:
		if is_instance_valid(node):
			node.free()
	_owned.clear()
