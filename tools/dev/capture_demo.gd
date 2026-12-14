extends SceneTree
## Plays the manga test pitch and saves screenshots of each moment (art review
## and QA evidence). Run WITHOUT --headless:
##   "<Godot exe>" --path . -s res://tools/dev/capture_demo.gd -- <output folder>

var demo: MangaPitchDemo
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

func _run() -> void:
	folder = String(OS.get_cmdline_user_args()[0])
	print("capture start")
	DisplayServer.window_set_size(Vector2i(390, 844))
	await _wait(0.2)
	demo = (load("res://src/godot/scenes/dev/manga_pitch_demo.tscn") as PackedScene).instantiate()
	root.add_child(demo)
	print("demo added")
	await _wait(1.5)
	await _shot("demo_01_kickoff")
	demo._toggle_run()
	await _wait(0.9)
	await _shot("demo_02_run")
	demo._toggle_run()
	await _wait(0.6)
	demo._pass()
	await _wait(0.35)
	await _shot("demo_03_pass")
	await _wait(3.5)
	demo._shot()
	await _wait(0.75)
	await _shot("demo_04_shot_save")
	await _wait(2.5)
	for index in range(6):
		demo._decision(true)
	await _wait(0.4)
	await _shot("demo_05_spirit_full")
	demo.technique_index = demo.techniques.find(demo.catalog.technique("meteor_shot"))
	demo._play_selected_technique()
	var marks := [0.12, 0.55, 0.95, 1.45, 2.4, 3.6, 5.2]
	var started := Time.get_ticks_msec()
	for index in range(marks.size()):
		while Time.get_ticks_msec() < started + int(float(marks[index]) * 1000.0 * 3.0):
			await process_frame
		await _shot("demo_06_meteor_%d" % index)
	await _wait(3.0)
	for index in range(6):
		demo._decision(true)
	demo.technique_index = demo.techniques.find(demo.catalog.technique("granite_hand"))
	demo._play_selected_technique()
	await _wait(1.2)
	await _shot("demo_07_granite_hand")
	await _wait(4.0)
	quit()
