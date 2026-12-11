extends "res://tests/unit/unit_test.gd"
## PlayerCharacter state machine with a recording rig.

class RecordingRig extends CharacterRig:
	var played: Array[String] = []
	var clips: Array[String] = []
	var durations: Array[float] = []
	var expressions: Array[String] = []
	var looks: int = 0
	var last_speed: float = 0.0

	func apply_look(_player: PlayerData, _team: TeamData) -> void:
		looks += 1

	func play_state(state_name: String, _blend_seconds: float, duration: float = 0.0, clip_name: String = "") -> void:
		played.append(state_name)
		clips.append(clip_name)
		durations.append(duration)

	func set_locomotion(speed_ratio: float) -> void:
		last_speed = speed_ratio

	func set_expression(expression: String) -> void:
		expressions.append(expression)

var tuning: Dictionary
var character: PlayerCharacter
var rig: RecordingRig

func before_each() -> void:
	tuning = GameCatalog.load_default().tuning
	character = PlayerCharacter.new()
	character.auto_move = false
	rig = RecordingRig.new()
	var player := PlayerData.new()
	player.stats = {"speed": 99}
	character.setup(player, null, tuning, rig, 10.0)

func after_each() -> void:
	character.free()

func test_setup_applies_look_and_speed_stat() -> void:
	assert_eq(rig.looks, 1, "look applied once")
	assert_near(character.top_speed, 11.2, 0.001, "speed 99 gives the max factor 1.12")
	assert_eq(rig.played[0], "idle", "starts idle")

func test_locomotion_switches_idle_and_run() -> void:
	character.set_move_velocity(Vector3(0, 0, -11.2))
	assert_eq(character.state, PlayerCharacter.State.RUN, "full speed runs")
	assert_near(rig.last_speed, 1.0, 0.001, "rig receives the speed ratio")
	character.set_move_velocity(Vector3(0, 0, -2.0))
	assert_eq(character.state, PlayerCharacter.State.IDLE, "slow movement is idle")

func test_sharp_direction_change_triggers_turn() -> void:
	character.set_move_velocity(Vector3(0, 0, -11.0))
	character.set_move_velocity(Vector3(0, 0, 11.0))
	assert_eq(character.state, PlayerCharacter.State.TURN, "180 degrees is a turn")
	character.advance(0.3)
	assert_eq(character.state, PlayerCharacter.State.RUN, "back to running after the turn")

func test_action_lasts_its_tuned_duration() -> void:
	var finished: Array = []
	character.action_finished.connect(func(state: PlayerCharacter.State) -> void: finished.append(state))
	var duration := character.perform(PlayerCharacter.State.SHOT)
	assert_near(duration, 0.6, 0.0001, "shot duration from tuning")
	assert_eq(rig.expressions[-1], "fierce", "shot face")
	character.set_move_velocity(Vector3(0, 0, -11.0))
	assert_eq(character.state, PlayerCharacter.State.SHOT, "movement does not cancel a shot")
	character.advance(0.5)
	assert_eq(character.state, PlayerCharacter.State.SHOT, "still shooting at 0.5 s")
	character.advance(0.2)
	assert_eq(character.state, PlayerCharacter.State.RUN, "returns to running after the shot")
	assert_eq(finished, [PlayerCharacter.State.SHOT], "action_finished emitted once")

func test_priority_blocks_weaker_actions() -> void:
	character.perform(PlayerCharacter.State.CELEBRATE)
	assert_near(character.perform(PlayerCharacter.State.PASS), 0.0, 0.0001, "a pass cannot interrupt a celebration")
	assert_eq(character.state, PlayerCharacter.State.CELEBRATE, "still celebrating")
	character.advance(3.0)
	character.perform(PlayerCharacter.State.PASS)
	assert_true(character.perform(PlayerCharacter.State.REACT_HIT) > 0.0, "a contact interrupts a pass")
	assert_eq(character.state, PlayerCharacter.State.REACT_HIT, "reacting to contact")

func test_technique_uses_override_duration_and_expression() -> void:
	var duration := character.perform(PlayerCharacter.State.TECHNIQUE, 2.5, "shout", "tech_volley")
	assert_near(duration, 2.5, 0.0001, "technique duration override")
	assert_eq(rig.clips[-1], "tech_volley", "rig receives the technique clip")
	assert_near(rig.durations[-1], 2.5, 0.0001, "rig stretches the clip to the duration")
	assert_eq(character.expression, "shout", "technique expression")
	assert_eq(rig.played[-1], "technique", "rig plays the technique state")

func test_tracked_motion_runs_and_ignores_teleports() -> void:
	var tracked := PlayerCharacter.new()
	add_to_tree(tracked)
	var recording := RecordingRig.new()
	tracked.setup(null, null, {"movement": {"run_threshold": 0.6, "turn_angle_degrees": 100.0}, "animation": {"blend_seconds": 0.1, "durations": {}}}, recording, 5.0)
	tracked.auto_move = false
	tracked.track_motion = true
	tracked.advance(0.1)
	for frame in range(20):
		tracked.position += Vector3(0.0, 0.0, -0.5)
		tracked.advance(0.1)
	assert_eq(tracked.state, PlayerCharacter.State.RUN, "moving 5 units/s at top speed 5 runs")
	assert_true(tracked.move_velocity.z < -3.0, "velocity measured from the motion")
	tracked.position += Vector3(30.0, 0.0, 0.0)
	tracked.advance(0.1)
	assert_true(tracked.move_velocity.length() < 0.5, "a placement jump is not a sprint")
	for frame in range(10):
		tracked.advance(0.1)
	assert_eq(tracked.state, PlayerCharacter.State.IDLE, "standing still returns to idle")
