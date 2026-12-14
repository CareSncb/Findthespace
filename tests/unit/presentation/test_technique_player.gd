extends "res://tests/unit/unit_test.gd"
## TechniquePlayer: a full staging of a shipped technique.

class SpyVfx extends VfxLibrary:
	var played: Array[String] = []
	var texts: Array[String] = []

	func play(effect_id: String, params: Dictionary = {}) -> Node:
		played.append(effect_id)
		if params.has("text"):
			texts.append(String(params["text"]))
		return null

func test_meteor_shot_is_fully_staged() -> void:
	var catalog := GameCatalog.load_default()
	var technique := catalog.technique("meteor_shot")
	var camera := Camera3D.new()
	add_to_tree(camera)
	var actor := PlayerCharacter.new()
	actor.auto_move = false
	add_to_tree(actor)
	actor.setup(catalog.home_team().player_in_slot("st"), catalog.home_team(), catalog.tuning, CharacterRig.new())
	var ball := Node3D.new()
	add_to_tree(ball)
	var director := MatchDirector.new()
	director.use_slow_motion = false
	add_to_tree(director)
	director.attach_camera(camera)
	var spy := SpyVfx.new()
	add_to_tree(spy)
	var sounds: Array = []
	var player := TechniquePlayer.new()
	add_to_tree(player)
	player.setup(director, spy, func(sfx: Dictionary) -> void: sounds.append(sfx), "nl")
	var state := {"finished": ""}
	player.technique_finished.connect(func(id: String) -> void: state.finished = id)
	assert_true(player.play(technique, actor, ball), "technique starts")
	assert_false(player.play(technique, actor, ball), "no second technique while playing")
	assert_eq(actor.state, PlayerCharacter.State.TECHNIQUE, "actor performs the technique")
	assert_eq(actor.expression, "shout", "technique expression")
	assert_eq(String(sounds[0].get("cue", "")), "boom", "sound cue played")
	assert_true(director.is_playing_cinematic(), "camera cinematic running")
	var steps := int(ceil(technique.cinematic_seconds() / 0.05)) + 2
	for step in range(steps):
		player.advance(0.05)
		director.advance(0.05)
		actor.advance(0.05)
	assert_eq(spy.played, ["aura", "shout_text", "impact_frame", "ball_trail", "speed_lines"] as Array[String], "effects in timeline order")
	assert_eq(spy.texts, ["Meteoorschot!"] as Array[String], "shout in Dutch")
	assert_eq(String(state.finished), "meteor_shot", "finished signal")
	assert_false(director.is_playing_cinematic(), "cinematic over")
	assert_true(actor.state == PlayerCharacter.State.IDLE, "actor back to locomotion")
