extends Node
## Frame-rate profile of the live match (step 5). Plays a match with vsync off
## and prints, per phase, frames per second, frame-time percentiles, CPU and
## GPU time of the pitch viewport, draw calls, triangles, objects and memory.
## Run WITHOUT --headless (it renders):
##   "<Godot exe>" --path . res://tools/dev/perf_match.tscn -- <team_size> <position_id> [window_w window_h]

var _screen: Node
var _pitch_viewport: SubViewport

func _ready() -> void:
	_run.call_deferred()

func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame

func _sample(phase: String, seconds: float) -> void:
	var frames: Array[float] = []
	var draw_calls := 0.0
	var primitives := 0.0
	var objects := 0.0
	var gpu := 0.0
	var cpu := 0.0
	var count := 0
	var last := Time.get_ticks_usec()
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append(float(now - last) / 1000.0)
		last = now
		draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		objects += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		if _pitch_viewport != null:
			var rid := _pitch_viewport.get_viewport_rid()
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		count += 1
	var hitches: Array[String] = []
	for index in range(frames.size()):
		if frames[index] > 50.0:
			hitches.append("#%d=%.0fms" % [index, frames[index]])
	if not hitches.is_empty():
		print("HITCH %s %s" % [phase, ", ".join(hitches)])
	print("FACES %s painted %d in %.0f ms" % [phase, FacePainter.painted_count, FacePainter.painted_ms])
	frames.sort()
	var total := 0.0
	for frame in frames:
		total += frame
	var n := maxi(count, 1)
	print("PERF %s | fps %.1f | frame ms avg %.2f p95 %.2f max %.2f | pitch gpu ms %.2f cpu ms %.2f | draw calls %d | triangles %d | objects %d | video MB %.0f | static MB %.0f" % [
		phase, float(count) / seconds, total / n, frames[int(frames.size() * 0.95)], frames[-1],
		gpu / n, cpu / n, int(draw_calls / n), int(primitives / n), int(objects / n),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	])

func _triangles(mesh: Mesh) -> int:
	var total := 0
	for surface in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(surface)
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		total += (indices as PackedInt32Array).size() / 3 if indices != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var team_size := int(args[0]) if args.size() > 0 else 11
	var position_id := String(args[1]) if args.size() > 1 else "st"
	var window := Vector2i(int(args[2]), int(args[3])) if args.size() > 3 else Vector2i(390, 844)
	if not args.has("game_settings"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	DisplayServer.window_set_size(window)
	print("PERF focus %s | max_fps %d" % [DisplayServer.window_is_focused(), Engine.max_fps])
	if args.has("novoice"):
		get_node("/root/MatchAudio").set("voice_enabled", false)
	await _wait(0.3)
	if args.has("audio"):
		var audio := get_node("/root/MatchAudio")
		for cue: String in ["boom", "whoosh", "spin", "zap", "snap", "wall", "catch"]:
			var started := Time.get_ticks_usec()
			audio.call("make_technique_cue", cue, 1.0)
			print("AUDIO cue %s %.1f ms" % [cue, (Time.get_ticks_usec() - started) / 1000.0])
		var music_started := Time.get_ticks_usec()
		audio.call("_make_music", true)
		print("AUDIO music %.1f ms" % [(Time.get_ticks_usec() - music_started) / 1000.0])
	var session := SessionData.new()
	session.player_name = "Lou"
	session.language = "fr"
	session.team_size = team_size
	session.position_id = position_id
	session.stars_earned = 30
	_screen = (load("res://src/godot/scenes/live_match.tscn") as PackedScene).instantiate()
	_screen.call("configure", session)
	get_tree().root.add_child(_screen)
	await _wait(1.0)
	for node in _screen.find_children("*", "SubViewport", true, false):
		_pitch_viewport = node as SubViewport
	if _pitch_viewport != null:
		RenderingServer.viewport_set_measure_render_time(_pitch_viewport.get_viewport_rid(), true)
		print("PERF window %s | pitch viewport %s | msaa %d | scale3d %.2f" % [window, _pitch_viewport.size, _pitch_viewport.msaa_3d, _pitch_viewport.scaling_3d_scale])
	await _wait(1.0)
	await _sample("%dv%d idle" % [team_size, team_size], 4.0)
	if args.has("breakdown"):
		var world: Node = _screen.get("_pitch").get("world")
		var sun := world.find_children("*", "DirectionalLight3D", true, false)[0] as DirectionalLight3D
		sun.shadow_enabled = false
		await _sample("no shadows", 2.0)
		sun.shadow_enabled = true
		var people: Array = []
		people.append_array(world.find_children("*", "PlayerCharacter", true, false))
		for person: Node3D in people:
			person.visible = false
		await _sample("no players", 2.0)
		for person: Node3D in people:
			person.visible = true
		var stadium: Node3D = _screen.get("_pitch").get("stadium")
		stadium.visible = false
		await _sample("no stadium", 2.0)
		stadium.visible = true
		for person: Node3D in people:
			for mesh in person.find_children("*", "MeshInstance3D", true, false):
				var instance := mesh as MeshInstance3D
				if instance.mesh != null:
					print("MESH %s %s surfaces %d tris %d lod %s" % [person.name, instance.name, instance.mesh.get_surface_count(), _triangles(instance.mesh), instance.lod_bias])
			break
	var scenario: Dictionary = _screen.get("_rounds")[_screen.get("_round_index")]
	var target: Array = scenario.get("target", [50.0, 70.0])
	_screen.set("_move_target", Vector2(float(target[0]), float(target[1])))
	await _sample("%dv%d running" % [team_size, team_size], 4.0)
	var spirit: SpiritGauge = _screen.get("_spirit")
	spirit.value = spirit.maximum()
	var player: Node3D = _screen.get("_pitch").get("player")
	scenario = _screen.get("_rounds")[_screen.get("_round_index")]
	target = scenario.get("target", [50.0, 70.0])
	player.position = TacticalRules.field_to_world(Vector2(float(target[0]), float(target[1])), 0.0)
	_screen.set("_move_target", Vector2(float(target[0]), float(target[1])))
	_screen.set("_remaining", 0.01)
	await _wait(0.2)
	await _sample("%dv%d technique" % [team_size, team_size], 3.5)
	get_tree().quit()
