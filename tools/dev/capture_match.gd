extends SceneTree
## Plays the real live match with the manga pitch and saves screenshots plus
## a frame-rate reading (QA evidence for step 4). Run WITHOUT --headless:
##   "<Godot exe>" --path . -s res://tools/dev/capture_match.gd -- <output folder> [team_size] [position_id] [open|close|goal] [kit_style] [matches_played]

var folder: String

func _initialize() -> void:
	_run.call_deferred()

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := folder.path_join(name + ".png")
	root.get_texture().get_image().save_png(path)
	print("saved ", path)

func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame

## Average frames per second over `seconds`.
func _measure(seconds: float) -> float:
	var frames := 0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() < start + int(seconds * 1000.0):
		await process_frame
		frames += 1
	return float(frames) / seconds

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = String(args[0])
	var team_size := int(args[1]) if args.size() > 1 else 8
	var position_id := String(args[2]) if args.size() > 2 else "st"
	MangaUi.watch_tree(self)
	DisplayServer.window_set_size(Vector2i(390, 844))
	await _wait(0.2)
	var session := SessionData.new()
	session.player_name = "Lou"
	session.language = "fr"
	session.team_size = team_size
	session.position_id = position_id
	session.skin_tone = 1
	session.hair_style = 2
	session.kit_style = int(args[4]) if args.size() > 4 else 0
	# Rivals take turns by matches played: 1 = Volcans, 2 = Lynx, 3 = Marées, 4 = Faucons.
	session.matches_played = int(args[5]) if args.size() > 5 else 0
	session.stars_earned = 30
	var screen := (load("res://src/godot/scenes/live_match.tscn") as PackedScene).instantiate()
	screen.call("configure", session)
	root.add_child(screen)
	await _wait(1.5)
	var tag := "%d_%s" % [team_size, position_id]
	await _shot("match_%s_01_start" % tag)
	print("fps_start ", await _measure(2.0))
	# Move the child's player towards the target, the way a finger would.
	var scenario: Dictionary = screen.get("_rounds")[screen.get("_round_index")]
	var target: Array = scenario.get("target", [50.0, 70.0])
	screen.set("_move_target", Vector2(float(target[0]), float(target[1])))
	await _wait(0.5)
	await _shot("match_%s_02_running" % tag)
	await _wait(3.0)
	screen.set("_remaining", 0.01)
	await _wait(0.25)
	await _shot("match_%s_03_answer" % tag)
	await _wait(1.0)
	await _shot("match_%s_04_reaction" % tag)
	print("fps_reaction ", await _measure(2.0))
	# A full Spirit gauge and a good placement: the special technique.
	var wanted_state := String(args[3]) if args.size() > 3 else ""
	while true:
		while bool(screen.get("_answered")):
			await process_frame
		var upcoming: Dictionary = screen.get("_rounds")[screen.get("_round_index")]
		var goal_moment := String(upcoming.get("state", "")) == "open" and float(upcoming.get("target", [50, 70])[1]) <= 36.0
		if wanted_state.is_empty() or String(upcoming.get("state", "")) == wanted_state or (wanted_state == "goal" and goal_moment):
			break
		screen.set("_remaining", 0.01)
		await _wait(0.2)
	var spirit: SpiritGauge = screen.get("_spirit")
	if wanted_state != "goal":
		spirit.value = spirit.maximum()
		spirit.changed.emit(spirit.value)
	await _wait(0.4)
	await _shot("match_%s_05_spirit_full" % tag)
	scenario = screen.get("_rounds")[screen.get("_round_index")]
	target = scenario.get("target", [50.0, 70.0])
	var spot := Vector2(float(target[0]), float(target[1]))
	var player: Node3D = screen.get("_pitch").get("player")
	# Same mapping as TacticalRules.field_to_world (not referenced: -s runs have no autoloads).
	player.position = Vector3((spot.x - 50.0) * 0.52, 0.0, (spot.y - 67.0) * 0.52)
	screen.set("_move_target", spot)
	screen.set("_remaining", 0.01)
	var marks := [0.15, 0.6, 1.1, 1.7, 2.6, 4.0, 6.0] if wanted_state != "goal" else [0.2, 0.5, 0.9, 1.3, 1.8, 2.3, 3.0]
	var started := Time.get_ticks_msec()
	for index in range(marks.size()):
		while Time.get_ticks_msec() < started + int(float(marks[index]) * 1000.0):
			await process_frame
		await _shot("match_%s_06_technique_%d" % [tag, index])
	print("techniques ", screen.get("_stage").played, " skills ", screen.get("_skills_done"))
	quit()
