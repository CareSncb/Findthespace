extends SceneTree
## Renders manga rigs of named players into a PNG (art review).
## Run WITHOUT --headless:
##   "<Godot exe>" --path . -s res://tools/dev/capture_rig.gd -- <out.png> <yaw_degrees> <zoom> team:player:clip:time[:expression] ...
## zoom: "body" frames whole bodies, "face" frames the heads.

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var output := String(args[0])
	var yaw := deg_to_rad(float(args[1]))
	var zoom := String(args[2])
	var shots := args.slice(3)
	var catalog := GameCatalog.load_default()
	var viewport := SubViewport.new()
	var cell := 300 if zoom == "body" else 260
	viewport.size = Vector2i(cell * shots.size(), 560 if zoom == "body" else 260 if shots.size() > 1 else 400)
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#9fd3f0")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.62, 0.64, 0.72)
	environment.environment.ambient_light_energy = 1.0
	world.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, -35 + rad_to_deg(yaw), 0)
	light.light_energy = 1.1
	light.shadow_enabled = true
	light.shadow_bias = 0.06
	light.shadow_normal_bias = 2.5
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	world.add_child(light)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	floor_mesh.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#5aa046")
	floor_mesh.material_override = floor_material
	world.add_child(floor_mesh)
	var spacing := 1.1 if zoom == "body" else 0.42
	var width := spacing * float(shots.size() - 1)
	var rigs: Array[MangaRig] = []
	for index in range(shots.size()):
		var parts := String(shots[index]).split(":")
		var team := catalog.team(parts[0])
		var player: PlayerData = null
		for candidate in team.players:
			if candidate.first_name == parts[1] or candidate.id == parts[1]:
				player = candidate
		var rig := MangaRig.new()
		world.add_child(rig)
		rig.position = Vector3(-width * 0.5 + spacing * index, 0, 0)
		# Rigs face -Z; turn them to face the camera (+Z) then by yaw.
		rig.rotation.y = PI - yaw
		if parts.size() > 4:
			rig.expression = parts[4]
		rig.apply_look(player, team)
		rig.animation_tree.active = false
		rig.animation_player.play(parts[2])
		rig.animation_player.seek(float(parts[3]), true)
		rig.animation_player.pause()
		rigs.append(rig)
	var camera := Camera3D.new()
	if zoom == "body":
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 2.5
		camera.position = Vector3(0, 1.5, 12)
		world.add_child(camera)
		camera.look_at(Vector3(0, 1.05, 0), Vector3.UP)
	else:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 0.4
		camera.position = Vector3(0, 1.85, 6)
		world.add_child(camera)
		camera.look_at(Vector3(0, 1.75, 0), Vector3.UP)
	camera.current = true
	for frame in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png(output)
	print("saved ", output)
	quit()
