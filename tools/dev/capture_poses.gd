extends SceneTree
## Renders a row of bodies, each frozen at one clip and time, into a PNG.
## Run WITHOUT --headless (it renders):
##   "<Godot exe>" --path . -s res://tools/dev/capture_poses.gd -- <out.png> <yaw_degrees> clip:time [clip:time ...]
## yaw_degrees turns every body (0 = seen from the front, 90 = seen from its right side).

const BODY_SCENE: String = "res://assets/characters/quaternius/body/Superhero_Male_FullBody.gltf"
const LIBRARY: String = "res://assets/characters/animations/football_library.res"
const SPACING: float = 1.6

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var output := String(args[0])
	var yaw := deg_to_rad(float(args[1]))
	var shots := args.slice(2)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(maxi(360, 300 * shots.size()), 560)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#2d3a4a")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	world.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	world.add_child(light)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	floor_mesh.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#3f7a3a")
	floor_mesh.material_override = floor_material
	world.add_child(floor_mesh)
	var library: AnimationLibrary = load(LIBRARY)
	var width := SPACING * float(shots.size() - 1)
	for index in range(shots.size()):
		var parts := String(shots[index]).split(":")
		var body: Node3D = (load(BODY_SCENE) as PackedScene).instantiate()
		body.position = Vector3(-width * 0.5 + SPACING * index, 0, 0)
		body.rotation.y = -yaw
		world.add_child(body)
		var player := AnimationPlayer.new()
		body.add_child(player)
		player.root_node = NodePath("..")
		player.add_animation_library("", library)
		player.play(parts[0])
		player.seek(float(parts[1]), true)
		player.pause()
		var label := Label3D.new()
		label.text = String(shots[index])
		label.font_size = 28
		label.pixel_size = 0.004
		label.position = body.position + Vector3(0, 2.25, 0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		world.add_child(label)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.9
	camera.position = Vector3(0, 1.6, 12)
	world.add_child(camera)
	camera.look_at(Vector3(0, 1.0, 0), Vector3.UP)
	camera.current = true
	for frame in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	viewport.get_texture().get_image().save_png(output)
	print("saved ", output)
	quit()
