extends "res://tests/unit/unit_test.gd"
## MangaRig: builds a catalog player, maps states to clips, stretches actions
## to the requested duration and exposes anchors.

var catalog: GameCatalog
var rig: MangaRig

func before_each() -> void:
	catalog = GameCatalog.load_default()
	rig = MangaRig.new()
	add_to_tree(rig)

func _player(team_id: String, slot: String) -> PlayerData:
	return catalog.team(team_id).player_in_slot(slot)

func test_builds_body_kit_face_and_hair() -> void:
	rig.apply_look(_player("cometes", "st"), catalog.team("cometes"))
	assert_true(rig.skeleton != null, "skeleton found")
	assert_true(rig.animation_tree != null and rig.animation_tree.active, "animation tree running")
	assert_true(rig.face_decal != null and rig.face_decal.texture_albedo != null, "painted face")
	assert_true(rig.hair_instance != null, "manga hair")
	var head := rig.skeleton.find_bone("Head")
	assert_near(rig.skeleton.get_bone_pose_scale(head).x, MangaRig.HEAD_SCALE, 0.001, "manga head proportion")
	assert_eq(rig.body_material.get_shader_parameter("shirt_number"), 9, "Adam wears number 9")

func test_girls_use_the_female_body_and_keepers_their_kit() -> void:
	rig.apply_look(_player("cometes", "lcm"), catalog.team("cometes"))
	assert_eq(rig.body_type, "female", "Louise uses the female body")
	var keeper_rig := MangaRig.new()
	add_to_tree(keeper_rig)
	var team := catalog.team("cometes")
	keeper_rig.apply_look(_player("cometes", "gk"), team)
	assert_eq(keeper_rig.body_material.get_shader_parameter("shirt_main"), team.kit["keeper"], "keeper shirt colour")
	assert_eq(keeper_rig.body_material.get_shader_parameter("keeper_gloves"), true, "keeper gloves")

func test_actions_are_stretched_to_the_requested_duration() -> void:
	rig.apply_look(_player("cometes", "st"), catalog.team("cometes"))
	rig.play_state("shot", 0.1, 1.2)
	assert_eq(rig.current_clip, "shot", "shot clip")
	assert_near(float(rig.animation_tree.get("parameters/action_speed/scale")), 0.6 / 1.2, 0.001, "0.6 s clip played over 1.2 s")
	rig.play_state("technique", 0.1, 3.2, "tech_shot_power")
	assert_eq(rig.current_clip, "tech_shot_power", "technique clip override")
	assert_near(float(rig.animation_tree.get("parameters/action_speed/scale")), 0.5, 0.001, "1.6 s clip over 3.2 s")
	rig.play_state("technique", 0.1, 1.0, "no_such_clip")
	assert_eq(rig.current_clip, "tech_shot_power", "unknown clip falls back to the state's clip")
	rig.play_state("idle", 0.1)
	assert_eq(rig.current_clip, "", "idle returns to locomotion")

func test_every_technique_animation_exists() -> void:
	rig.apply_look(_player("cometes", "st"), catalog.team("cometes"))
	for technique: TechniqueData in catalog.techniques:
		rig.play_state("technique", 0.0, 1.0, technique.animation)
		assert_eq(rig.current_clip, technique.animation, "%s plays %s" % [technique.id, technique.animation])

func test_contact_moment_comes_from_the_clip() -> void:
	rig.apply_look(_player("cometes", "st"), catalog.team("cometes"))
	assert_near(rig.contact_fraction("shot"), 0.32 / 0.6, 0.001, "shot contact")
	assert_near(rig.contact_fraction("tech_shot_power"), 0.95 / 1.6, 0.001, "meteor strike")
	assert_near(rig.contact_fraction("idle"), 0.5, 0.001, "clip without contact")

func test_expression_changes_the_face() -> void:
	rig.apply_look(_player("cometes", "st"), catalog.team("cometes"))
	rig.set_expression("neutral")
	var neutral := rig.face_decal.texture_albedo
	rig.set_expression("shout")
	assert_true(rig.face_decal.texture_albedo != neutral, "shout paints another face")

func test_anchors_are_on_the_body() -> void:
	rig.apply_look(_player("cometes", "st"), catalog.team("cometes"))
	rig.global_position = Vector3(5, 0, 3)
	var head := rig.anchor_position("head")
	assert_true(head.y > 1.5 and head.y < 2.3, "head anchor at head height (%s)" % head)
	assert_true(absf(head.x - 5.0) < 0.5 and absf(head.z - 3.0) < 0.5, "head anchor above the rig")
	var carry := rig.anchor_position("ball_carry")
	assert_near(carry.y, 0.0, 0.001, "ball carry on the ground")
	assert_true(carry.z < 3.0, "ball carried in front (the rig faces -Z)")
