extends Node
## Plays the menu and the quit flow with simulated finger touches and saves
## screenshots. Run WITHOUT --headless (windowed, 390×844):
##   "<Godot exe>" --path . res://tools/dev/check_menu_flow.tscn -- <output folder>
## Prints CHECK lines (ok / FAILED) and exits.

var _folder := ""
var _failures := 0

func _ready() -> void:
	_run.call_deferred()

func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame

func _check(ok: bool, what: String) -> void:
	print("CHECK %s: %s" % ["ok" if ok else "FAILED", what])
	if not ok:
		_failures += 1

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png(_folder.path_join(name + ".png"))

func _touch(point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = point
	event.pressed = pressed
	Input.parse_input_event(event)

func _drag(point: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 0
	event.position = point
	event.relative = relative
	Input.parse_input_event(event)

func _tap(point: Vector2) -> void:
	_touch(point, true)
	await _wait(0.08)
	_touch(point, false)
	await _wait(0.25)

func _center(node: Control) -> Vector2:
	return node.get_global_rect().get_center()

func _run() -> void:
	_folder = String(OS.get_cmdline_user_args()[0])
	DisplayServer.window_set_size(Vector2i(390, 844))
	get_tree().root.content_scale_size = Vector2i(390, 844)
	MangaUi.watch_tree(get_tree())
	await _wait(0.3)

	# 1. The menu scrolls with a finger slid over its buttons, without pressing them.
	var main := (load("res://src/godot/scenes/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(main)
	await _wait(0.5)
	var session: SessionData = main.get("_session")
	session.player_name = "Lou"
	session.language = "fr"
	session.team_size = 5
	session.position_id = "st"
	session.daily_match_limit = 0
	main.call("_show_hub")
	await _wait(0.8)
	var hub := main.get("_current_screen") as MatchHub
	var started: Array[String] = []
	hub.mode_selected.connect(func(mode: String) -> void: started.append(mode))
	var scroll := hub.find_child("HubScroll", true, false) as ScrollContainer
	var start := Vector2(195.0, 790.0)
	_touch(start, true)
	await _wait(0.05)
	var point := start
	for step in range(12):
		point += Vector2(0.0, -40.0)
		_drag(point, Vector2(0.0, -40.0))
		await _wait(0.016)
	_touch(point, false)
	await _wait(0.6)
	_check(scroll.scroll_vertical > 300, "the menu scrolled by finger over the buttons (%d px)" % scroll.scroll_vertical)
	_check(started.is_empty(), "sliding over a mode card did not start it")
	await _shot("flow_1_menu_scrolled")

	# 2. A tap on a position chip picks it.
	scroll.scroll_vertical = 0
	await _wait(0.3)
	var winger := hub.find_child("Position_lw", true, false) as Button
	await _tap(_center(winger))
	_check(session.position_id == "lw", "tapping the left winger chip chose it (%s)" % session.position_id)
	var eleven := hub.find_child("Chip_11", true, false) as Button
	await _tap(_center(eleven))
	_check(session.team_size == 11 and session.position_id == "lw", "11-a-side keeps the left winger (%d, %s)" % [session.team_size, session.position_id])
	await _wait(0.3)
	await _shot("flow_2_position_chosen")

	# 3. A tap on a mode card starts it; the ✕ asks, then leaves to the menu.
	scroll.scroll_vertical = 2000
	await _wait(0.4)
	await _tap(_center(hub.find_child("Mode_live", true, false) as Button))
	_check(started == ["live"], "tapping the live card started it (%s)" % [started])
	await _wait(2.5)
	var match_screen := main.get("_current_screen") as Control
	_check(match_screen is LiveMatch, "the live match is on screen")
	await _shot("flow_3_live_match")
	if match_screen is LiveMatch:
		var pitch: Dictionary = match_screen.get("_pitch")
		var carrier := pitch.get("carrier") as PlayerCharacter
		var ball := pitch.get("ball") as Node3D
		var scenario: Dictionary = pitch.get("scenario", {})
		var team: Array = pitch.get("team_players" if String(scenario.get("state", "")) == "open" else "opponents", [])
		_check(carrier != null and team.has(carrier), "a player of the team with the ball carries it (%s)" % scenario.get("state", "?"))
		if carrier != null and ball != null:
			var gap := Vector2(ball.global_position.x - carrier.global_position.x, ball.global_position.z - carrier.global_position.z).length()
			_check(gap < 1.6, "the ball is at the carrier's feet (%.2f world units)" % gap)
			# Close-up evidence: freeze the match and bring the camera to the carrier.
			match_screen.process_mode = Node.PROCESS_MODE_DISABLED
			var camera := pitch.get("camera") as Camera3D
			camera.global_position = carrier.global_position + Vector3(0.0, 9.0, 13.0)
			camera.look_at(carrier.global_position + Vector3(0.0, 1.5, 0.0), Vector3.UP)
			await _wait(0.3)
			await _shot("flow_3b_ball_carrier_closeup")
			match_screen.process_mode = Node.PROCESS_MODE_INHERIT
			await _wait(0.3)
	var quit := match_screen.find_child("QuitMatch", true, false) as Button
	_check(quit != null, "the match has a quit button")
	if quit != null:
		await _tap(_center(quit))
		var overlay := main.find_child("QuitOverlay", true, false) as Control
		_check(overlay != null, "the quit button asks for confirmation")
		_check(match_screen.process_mode == Node.PROCESS_MODE_DISABLED, "the match is paused while asking")
		await _shot("flow_4_quit_asked")
		if overlay != null:
			await _tap(_center(overlay.find_child("QuitContinue", true, false) as Button))
			_check(main.find_child("QuitOverlay", true, false) == null and match_screen.process_mode == Node.PROCESS_MODE_INHERIT, "continue closes the box and resumes")
			await _tap(_center(quit))
			overlay = main.find_child("QuitOverlay", true, false) as Control
			await _tap(_center(overlay.find_child("QuitLeave", true, false) as Button))
			await _wait(0.8)
			_check(main.get("_current_screen") is MatchHub, "leaving goes back to the menu")
			await _shot("flow_5_back_to_menu")
	print("CHECKS DONE: %d failed" % _failures)
	get_tree().quit()
