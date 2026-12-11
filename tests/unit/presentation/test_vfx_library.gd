extends "res://tests/unit/unit_test.gd"
## VfxLibrary: every effect id builds a node in the right layer.

const SCREEN_EFFECTS: Array[String] = ["speed_lines", "impact_frame", "shout_text"]

func test_every_effect_builds_and_frees_itself() -> void:
	var overlay := Control.new()
	overlay.size = Vector2(390, 844)
	add_to_tree(overlay)
	var world := Node3D.new()
	add_to_tree(world)
	var actor := Node3D.new()
	world.add_child(actor)
	var library := VfxLibrary.new(overlay, world)
	add_to_tree(library)
	for effect_id: String in VfxLibrary.EFFECT_IDS:
		var node := library.play(effect_id, {"target": actor, "text": "Frappe !", "seconds": 0.05})
		assert_true(node != null, "%s builds a node" % effect_id)
		if node == null:
			continue
		var layer: Node = overlay if SCREEN_EFFECTS.has(effect_id) else world
		assert_true(layer.is_ancestor_of(node) or (effect_id == "ball_trail" and actor.is_ancestor_of(node)), "%s in the right layer" % effect_id)
	await tree.create_timer(0.6).timeout
	assert_eq(overlay.get_child_count(), 0, "screen effects freed")
	assert_eq(world.get_child_count(), 1, "only the actor remains in the world")
	assert_eq(actor.get_child_count(), 0, "ball trail freed")

func test_unknown_effect_returns_null() -> void:
	var library := VfxLibrary.new(Control.new(), null)
	add_to_tree(library.overlay)
	add_to_tree(library)
	assert_true(library.play("glitter") == null, "unknown id")
	assert_true(library.play("dust") == null, "world effect without a world")
