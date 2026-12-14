extends SceneTree
## Records a few sample matches on a throwaway profile (never saved), then
## saves screenshots of the trophy cabinet on the progress screen and of the
## shirt choice in the profile. QA evidence for step 4. Run WITHOUT --headless:
##   "<Godot exe>" --path . -s res://tools/dev/capture_trophies.gd -- <output folder>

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

func _events(count: int, good: int, state: String) -> Array:
	var events: Array = []
	for index in range(count):
		events.append({"id": "x%d" % index, "state": state, "correct": index < good, "response_ms": 900})
	return events

func _run() -> void:
	folder = String(OS.get_cmdline_user_args()[0])
	DisplayServer.window_set_size(Vector2i(390, 844))
	await _wait(0.2)
	var session := SessionData.new()
	session.player_name = "Lou"
	session.language = "fr"
	session.team_size = 5
	session.position_id = "st"
	# Sample season: wins, a clean sheet, dribbles, three formats.
	for day in range(3):
		session.record_match({"correct": 12, "total": 15, "team_goals": 3, "opponent_goals": 0, "stars": 3, "skills": ["over", "cruyff", "elastico", "roulette"], "techniques": ["meteor_shot"], "scenario_events": _events(8, 8, "open") + _events(7, 4, "close")}, "live")
		session.trophy_stats["last_day"] = "2026-12-0%d" % (day + 1)
	session.team_size = 8
	session.record_match({"correct": 7, "total": 8, "stars": 3, "scenario_events": _events(8, 7, "close")}, "true_match")
	session.team_size = 11
	session.position_id = "cm"
	session.record_match({"correct": 8, "total": 8, "stars": 3, "scenario_events": _events(4, 4, "open") + _events(4, 4, "close")}, "open_close")
	print("won ", session.won_trophies())
	var screen := (load("res://src/godot/scenes/progress_dashboard.tscn") as PackedScene).instantiate()
	screen.call("configure", session)
	root.add_child(screen)
	await _wait(0.6)
	var title := screen.find_child("TrophyCabinetTitle", true, false) as Control
	var scroll: Node = title
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if title != null and scroll is ScrollContainer:
		(scroll as ScrollContainer).ensure_control_visible(title)
		await _wait(0.3)
		(scroll as ScrollContainer).scroll_vertical += 600
	await _wait(0.4)
	await _shot("trophies_1_cabinet")
	if scroll is ScrollContainer:
		(scroll as ScrollContainer).scroll_vertical += 650
	await _wait(0.4)
	await _shot("trophies_2_cabinet_more")
	screen.queue_free()
	quit()
