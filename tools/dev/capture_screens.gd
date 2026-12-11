extends Node
## Saves one screenshot per menu screen (390×844, French) on a throwaway
## profile that is never saved. QA evidence for the manga UI. Run WITHOUT
## --headless:
##   "<Godot exe>" --path . res://tools/dev/capture_screens.tscn -- <output folder> [prefix] [screen,screen]

const SCREENS: Array[String] = [
	"player_select", "profile_setup", "match_hub", "training_hub",
	"open_close_match", "choose_position_match", "true_match", "theme_match",
	"progress_dashboard", "parent_dashboard", "coach_series_hub"
]

func _ready() -> void:
	_run.call_deferred()

func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := String(args[0])
	var prefix := String(args[1]) if args.size() > 1 else "screen"
	DisplayServer.window_set_size(Vector2i(390, 844))
	get_tree().root.content_scale_size = Vector2i(390, 844)
	MangaUi.watch_tree(get_tree())
	await _wait(0.2)
	var session := SessionData.new()
	session.player_name = "Lou"
	session.language = "fr"
	session.team_size = 5
	session.position_id = "st"
	session.stars_earned = 14
	session.record_match({"correct": 6, "total": 8, "team_goals": 2, "opponent_goals": 1, "stars": 2, "scenario_events": []}, "live")
	var wanted: Array = Array(String(args[2]).split(",")) if args.size() > 2 else SCREENS
	for screen_name: String in wanted:
		print("capturing ", screen_name)
		var screen := (load("res://src/godot/scenes/%s.tscn" % screen_name) as PackedScene).instantiate() as Control
		if screen is ProfileSetup:
			screen.call("configure", session, false)
		elif screen is ThemeMatch:
			screen.call("configure", session, "daily")
		else:
			screen.call("configure", session)
		get_tree().root.add_child(screen)
		await _wait(1.2)
		await RenderingServer.frame_post_draw
		var path := folder.path_join("%s_%s.png" % [prefix, screen_name])
		get_tree().root.get_texture().get_image().save_png(path)
		print("saved ", path)
		screen.queue_free()
		await _wait(0.2)
	get_tree().quit()
