extends "res://tests/unit/unit_test.gd"
## MatchDirector: shot framing maths and cinematic sequencing.

func _looks_at(transform: Transform3D, target: Vector3) -> bool:
	var view := -transform.basis.z
	return view.dot((target - transform.origin).normalized()) > 0.99

func test_every_shot_type_frames_its_subject() -> void:
	var actor := Vector3(4, 0, -6)
	var ball := Vector3(4, 0.5, -20)
	for shot: String in MatchDirector.SHOT_TYPES:
		var transform := MatchDirector.shot_transform(shot, actor, Vector3.FORWARD, ball)
		var subject := ball if shot == "ball_chase" else actor + Vector3.UP * 1.5
		var view := -transform.basis.z
		assert_true(view.dot((subject - transform.origin).normalized()) > 0.6, "%s looks toward its subject" % shot)
		assert_false(transform.origin.is_equal_approx(subject), "%s camera not inside the subject" % shot)

func test_face_close_is_close_and_low_angle_is_low() -> void:
	var actor := Vector3.ZERO
	var close := MatchDirector.shot_transform("face_close", actor, Vector3.FORWARD, actor)
	assert_true(close.origin.distance_to(actor + Vector3.UP * 2.5) < 2.0, "face close-up within 2 units of the face")
	var low := MatchDirector.shot_transform("low_angle", actor, Vector3.FORWARD, actor)
	assert_true(low.origin.y < 1.0, "low angle camera below the waist")
	assert_true(_looks_at(low, actor + Vector3.UP * 2.0), "low angle looks up at the player")

func test_scale_multiplies_offsets() -> void:
	var near := MatchDirector.shot_transform("wide", Vector3.ZERO, Vector3.FORWARD, Vector3.ZERO, 1.0)
	var far := MatchDirector.shot_transform("wide", Vector3.ZERO, Vector3.FORWARD, Vector3.ZERO, 2.0)
	assert_near(far.origin.length(), near.origin.length() * 2.0, 0.001, "offsets scale")

func test_cinematic_plays_shots_in_order_and_restores_time() -> void:
	var camera := Camera3D.new()
	add_to_tree(camera)
	var actor := Node3D.new()
	add_to_tree(actor)
	var director := MatchDirector.new()
	add_to_tree(director)
	director.attach_camera(camera)
	director.follow(actor)
	var technique := TechniqueData.from_dict({"id": "t", "slowmo": 0.4, "camera": [{"shot": "face_close", "duration": 0.3}, {"shot": "wide", "duration": 0.3}]})
	var shots: Array[String] = []
	var state := {"finished": ""}
	director.shot_changed.connect(func(shot: String) -> void: shots.append(shot))
	director.cinematic_finished.connect(func(id: String) -> void: state.finished = id)
	director.play_cinematic(technique, actor, actor)
	assert_near(Engine.time_scale, 0.4, 0.0001, "slow motion during the cinematic")
	assert_true(director.is_playing_cinematic(), "cinematic mode")
	for frame in range(4):
		director.advance(0.1)
	assert_eq(shots, ["face_close", "wide"] as Array[String], "shots in order")
	for frame in range(4):
		director.advance(0.1)
	assert_eq(String(state.finished), "t", "finished signal")
	assert_near(Engine.time_scale, 1.0, 0.0001, "time scale restored")
	assert_eq(director.mode, MatchDirector.Mode.FOLLOW, "back to following the player")
