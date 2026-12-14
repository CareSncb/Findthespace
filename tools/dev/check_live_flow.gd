extends Node
## Plays a whole live match the way a child would (good, wrong, nearly
## right and missing answers in turn) and checks the web game's flow: each
## phase's carrier belongs to the team with the ball and has it at his feet,
## possession follows the answers, goals count, half-time, full time.
## Windowed for screenshots, or --headless for the checks only:
##   "<Godot exe>" [--headless] --path . res://tools/dev/check_live_flow.tscn -- <output folder> [team_size] [position_id] [speed] [spirit]
## "spirit" keeps the Spirit gauge full, so every good shot is a technique.
## Prints PHASE and CHECK lines and exits.

var _folder := ""
var _failures := 0
var _report: Dictionary = {}

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print("CHECK %s: %s" % ["ok" if ok else "FAILED", what])
	if not ok:
		_failures += 1

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png(_folder.path_join(name + ".png"))

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = String(args[0]) if args.size() > 0 else "user://"
	var team_size := int(args[1]) if args.size() > 1 else 5
	var position_id := String(args[2]) if args.size() > 2 else "st"
	Engine.time_scale = float(args[3]) if args.size() > 3 else 2.0
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(Vector2i(390, 844))
		get_tree().root.content_scale_size = Vector2i(390, 844)
	var session := SessionData.new()
	session.player_name = "Lou"
	session.language = "fr"
	session.team_size = team_size
	session.position_id = position_id
	session.stars_earned = 30
	var screen := (load("res://src/godot/scenes/live_match.tscn") as PackedScene).instantiate() as LiveMatch
	screen.configure(session)
	screen.match_finished.connect(func(report: Dictionary) -> void: _report = report)
	get_tree().root.add_child(screen)
	var always_spirit := args.size() > 4 and String(args[4]) == "spirit"
	var answers := ["good", "wrong", "good", "close", "none", "good"]
	var phase := -1
	var turnovers := 0
	var last_state := ""
	var shots := 0
	while _report.is_empty():
		await get_tree().process_frame
		if not screen._deciding or screen._round_index == phase:
			continue
		phase = screen._round_index
		var scenario: Dictionary = screen._rounds[phase]
		var c: Dictionary = scenario["web"]
		var state := String(c["state"])
		if not last_state.is_empty() and state != last_state:
			turnovers += 1
		last_state = state
		if always_spirit:
			var spirit: SpiritGauge = screen._spirit
			spirit.value = spirit.maximum()
			spirit.changed.emit(spirit.value)
		var answer := String(answers[phase % answers.size()])
		var ideal: Vector2 = c["ideal"]
		var point := ideal
		if answer == "wrong":
			point = Vector2(clampf(100.0 - ideal.x, 6.0, 94.0), clampf(140.0 - ideal.y, 10.0, 130.0))
		elif answer == "close":
			point = ideal + Vector2(WebRules.radius(team_size).x + 3.0, 0.0)
		if answer != "none":
			screen._move_target = point
			screen._last_tap = point
			screen._first_move_ms = Time.get_ticks_msec()
		if phase == 1 or phase == 2:
			await get_tree().create_timer(0.5, true, false, true).timeout
			await _shot("live_phase_%02d_deciding" % phase)
		# The ball reaches the carrier before the decision ends.
		while screen._deciding and not screen._pass_done:
			await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		var carrier := screen._ball_owner
		var team: Array = screen._pitch["team_players" if state == "open" else "opponents"]
		var at_feet := carrier != null and Vector2(screen._ball_node().global_position.x - carrier.global_position.x, screen._ball_node().global_position.z - carrier.global_position.z).length() < 1.8
		var gap := -1.0 if carrier == null else Vector2(screen._ball_node().global_position.x - carrier.global_position.x, screen._ball_node().global_position.z - carrier.global_position.z).length()
		_check(carrier != null and team.has(carrier) and at_feet, "phase %d (%s, %s): the carrier of the team with the ball has it at his feet (owner %s, his team %s, gap %.2f)" % [phase, c["id"], state, carrier.name if carrier != null else "none", team.has(carrier), gap])
		var judged := WebRules.judge(c, {"kind": "tap", "point": point} if answer != "none" else {"kind": "late"})
		print("PHASE %02d %-22s %-5s answer=%-5s judged=%-5s score %d-%d" % [phase, c["id"], state, answer, judged["res"], screen._team_goals, screen._opponent_goals])
		if phase == 3:
			while not screen._answered or screen._deciding:
				await get_tree().process_frame
			await get_tree().create_timer(0.35, true, false, true).timeout
			await _shot("live_phase_03_resolve")
	_check(int(_report.get("total", 0)) == int(ScenarioData.MATCH_SETTINGS["live_phase_count"]), "the whole match was played (%d phases)" % int(_report.get("total", 0)))
	_check(turnovers >= 6, "the ball changed teams during the match (%d times)" % turnovers)
	_check(int(_report.get("team_goals", 0)) + int(_report.get("opponent_goals", 0)) > 0, "goals were scored (%d-%d)" % [int(_report.get("team_goals", 0)), int(_report.get("opponent_goals", 0))])
	_check(int(_report.get("correct", 0)) > 0, "good answers counted (%d)" % int(_report.get("correct", 0)))
	print("DONE %d failures" % _failures)
	Engine.time_scale = 1.0
	get_tree().quit(1 if _failures > 0 else 0)
