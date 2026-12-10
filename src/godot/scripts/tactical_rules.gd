extends RefCounted
class_name TacticalRules

const WORLD_SCALE: float = 0.52
const FIELD_WIDTH: float = 60.0
const FIELD_LENGTH: float = 88.0

## Build the shared 3D pitch and return the nodes needed for framing and touch input.
static func build_pitch(viewport: SubViewport, session: SessionData, scenario: Dictionary) -> Dictionary:
	var world := Node3D.new()
	viewport.add_child(world)
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#071321")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#8fa6c3")
	environment.ambient_light_energy = 0.35
	environment_node.environment = environment
	world.add_child(environment_node)

	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 62.0, 82.0)
	camera.fov = 48.0
	world.add_child(camera)
	camera.look_at(Vector3(0.0, 0.0, 0.0), Vector3.UP)
	camera.make_current()

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-48.0, -25.0, 0.0)
	key_light.light_color = Color("#fff0cf")
	key_light.light_energy = 1.4
	world.add_child(key_light)
	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-36.0, 145.0, 0.0)
	fill_light.light_color = Color("#8ebcff")
	fill_light.light_energy = 0.4
	world.add_child(fill_light)
	_add_field(world)
	var controlled_player := _add_players(world, session)
	var ball := _mesh_instance(SphereMesh.new(), Color("#fff1a8"))
	ball.scale = Vector3.ONE * 0.8
	ball.position = field_to_world(_scenario_point(scenario, "ball"), 0.65)
	world.add_child(ball)
	return {"world": world, "camera": camera, "ball": ball, "player": controlled_player, "viewport": viewport}

## Update the ball to show the current situation without rebuilding the pitch.
static func set_scenario_ball(pitch: Dictionary, scenario: Dictionary, travel_seconds: float = 0.0) -> void:
	var ball: MeshInstance3D = pitch.get("ball")
	if is_instance_valid(ball):
		var destination := field_to_world(_scenario_point(scenario, "ball"), 0.65)
		if travel_seconds > 0.0:
			ball.create_tween().tween_property(ball, "position", destination, travel_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		else:
			ball.position = destination

## Convert a 100-by-140 tactical coordinate into the shared pitch's world space.
static func field_to_world(point: Vector2, height: float = 0.18) -> Vector3:
	return Vector3((point.x - 50.0) * WORLD_SCALE, height, (point.y - 67.0) * WORLD_SCALE)

## Convert a screen touch into a tactical coordinate when it lands on the pitch.
static func touch_to_field(screen_point: Vector2, screen_size: Vector2, pitch: Dictionary) -> Dictionary:
	var camera: Camera3D = pitch.get("camera")
	var viewport: SubViewport = pitch.get("viewport")
	if camera == null or viewport == null or screen_size.x <= 0.0 or screen_size.y <= 0.0:
		return {"valid": false}
	var viewport_point := screen_point * Vector2(float(viewport.size.x) / screen_size.x, float(viewport.size.y) / screen_size.y)
	var origin := camera.project_ray_origin(viewport_point)
	var direction := camera.project_ray_normal(viewport_point)
	if absf(direction.y) < 0.001:
		return {"valid": false}
	var distance := -origin.y / direction.y
	if distance < 0.0:
		return {"valid": false}
	var world_point := origin + direction * distance
	var field_point := Vector2(world_point.x / WORLD_SCALE + 50.0, world_point.z / WORLD_SCALE + 67.0)
	if field_point.x < 0.0 or field_point.x > 100.0 or field_point.y < 0.0 or field_point.y > 140.0:
		return {"valid": false}
	return {"valid": true, "point": field_point}

## Classify a touch by its distance from the intended and acceptable positions.
static func evaluate_position(point: Vector2, scenario: Dictionary, team_size: int) -> Dictionary:
	var targets: Array[Vector2] = [_scenario_point(scenario, "target")]
	for alternative: Variant in scenario.get("alternatives", []):
		if alternative is Array and alternative.size() >= 2:
			targets.append(Vector2(float(alternative[0]), float(alternative[1])))
	var nearest := targets[0]
	var nearest_distance := point.distance_to(nearest)
	for candidate: Vector2 in targets.slice(1):
		var candidate_distance := point.distance_to(candidate)
		if candidate_distance < nearest_distance:
			nearest = candidate
			nearest_distance = candidate_distance
	var good_radius := float(match_radius("good_radius", team_size))
	var close_radius := float(match_radius("close_radius", team_size))
	if String(scenario.get("role", "")) == "GK":
		good_radius *= 0.72
		close_radius *= 0.72
	var result := "good" if nearest_distance <= good_radius else "close" if nearest_distance <= close_radius else "wrong"
	return {"result": result, "target": nearest, "distance": nearest_distance}

## Build a balanced eight-situation sequence for levels 2 and 3.
static func create_tactical_rounds(team_size: int, position_id: String) -> Array[Dictionary]:
	var pool := ScenarioData.tactical_scenarios_for(team_size, position_id)
	var open_scenarios: Array[Dictionary] = []
	var close_scenarios: Array[Dictionary] = []
	for scenario: Dictionary in pool:
		if String(scenario.get("state", "")) == "open":
			open_scenarios.append(scenario)
		else:
			close_scenarios.append(scenario)
	open_scenarios.shuffle()
	close_scenarios.shuffle()
	var state_order: Array[String] = ["open", "close", "close", "open", "open", "close", "open", "close"]
	if randi_range(0, 1) == 1:
		state_order.reverse()
	var rounds: Array[Dictionary] = []
	var open_index := 0
	var close_index := 0
	for state: String in state_order:
		var selected: Dictionary
		if state == "open" and not open_scenarios.is_empty():
			selected = open_scenarios[open_index % open_scenarios.size()]
			open_index += 1
		elif not close_scenarios.is_empty():
			selected = close_scenarios[close_index % close_scenarios.size()]
			close_index += 1
		else:
			selected = pool[rounds.size() % pool.size()]
		rounds.append(selected)
	return rounds

## Return shuffled answer rings: the ideal space and two plausible alternatives.
static func ring_options(scenario: Dictionary) -> Array[Dictionary]:
	var options: Array[Dictionary] = [{"point": _scenario_point(scenario, "target"), "correct": true}]
	for decoy: Variant in scenario.get("decoys", []):
		if decoy is Array and decoy.size() >= 2:
			options.append({"point": Vector2(float(decoy[0]), float(decoy[1])), "correct": false})
	options.shuffle()
	return options

## Return the response window for a situation, easing down over the match.
static func time_for_level(level: int, round_index: int, round_count: int) -> float:
	var settings := ScenarioData.MATCH_SETTINGS
	var start_time := float(settings["level2_time_start"] if level == 2 else settings["level3_time_start"])
	var end_time := float(settings["level2_time_end"] if level == 2 else settings["level3_time_end"])
	var blend := float(round_index) / maxf(float(round_count - 1), 1.0)
	return lerpf(start_time, end_time, blend)

## Draw feedback rings over the 3D pitch from the active screen's draw callback.
static func draw_markers(canvas: CanvasItem, pitch: Dictionary, screen_size: Vector2, scenario: Dictionary, options: Array[Dictionary], hint_visible: bool, show_target: bool, team_size: int) -> void:
	var camera: Camera3D = pitch.get("camera")
	var viewport: SubViewport = pitch.get("viewport")
	if camera == null or viewport == null:
		return
	var scale_to_screen := Vector2(screen_size.x / float(viewport.size.x), screen_size.y / float(viewport.size.y))
	var target := _scenario_point(scenario, "target")
	if hint_visible and not show_target:
		_draw_field_ring(canvas, camera, scale_to_screen, target, float(match_radius("good_radius", team_size)), Color("#ffdb58"), 5.0)
	if show_target:
		_draw_field_ring(canvas, camera, scale_to_screen, target, float(match_radius("good_radius", team_size)), Color("#72ec91"), 5.0)
	for index in range(options.size()):
		var option_point: Vector2 = options[index].get("point", target)
		var screen_point := camera.unproject_position(field_to_world(option_point, 0.35)) * scale_to_screen
		canvas.draw_circle(screen_point, 24.0, Color(0.95, 0.68, 0.20, 0.36))
		canvas.draw_arc(screen_point, 24.0, 0.0, TAU, 40, Color("#fff2c0"), 3.0, true)
		canvas.draw_string(ThemeDB.fallback_font, screen_point + Vector2(-5.0, 6.0), str(index + 1), HORIZONTAL_ALIGNMENT_CENTER, 24.0, 18, Color.WHITE)

## Add the reusable low-poly pitch lines, goals, teams, and player marker.
static func _add_field(world: Node3D) -> void:
	_add_box(world, Vector3(0.0, -0.15, 0.0), Vector3(66.0, 0.3, 94.0), Color("#102a25"))
	_add_box(world, Vector3(0.0, 0.02, 0.0), Vector3(FIELD_WIDTH, 0.08, FIELD_LENGTH), Color("#246d49"))
	for stripe_index in range(8):
		var shade := Color("#2b7950") if stripe_index % 2 == 0 else Color("#236844")
		_add_box(world, Vector3(0.0, 0.075, -38.5 + float(stripe_index) * 11.0), Vector3(FIELD_WIDTH, 0.035, 11.0), shade)
	var chalk := Color("#e9f2df")
	_add_box(world, Vector3(-29.5, 0.12, 0.0), Vector3(0.18, 0.04, 86.0), chalk)
	_add_box(world, Vector3(29.5, 0.12, 0.0), Vector3(0.18, 0.04, 86.0), chalk)
	_add_box(world, Vector3(0.0, 0.12, -43.0), Vector3(59.0, 0.04, 0.18), chalk)
	_add_box(world, Vector3(0.0, 0.12, 43.0), Vector3(59.0, 0.04, 0.18), chalk)
	_add_box(world, Vector3(0.0, 0.12, 0.0), Vector3(59.0, 0.04, 0.16), chalk)
	var center_mark := CylinderMesh.new()
	center_mark.top_radius = 0.32
	center_mark.bottom_radius = 0.32
	center_mark.height = 0.05
	var center_dot := _mesh_instance(center_mark, chalk)
	center_dot.position = Vector3(0.0, 0.17, 0.0)
	world.add_child(center_dot)
	_add_goal(world, -44.0)
	_add_goal(world, 44.0)

static func _add_players(world: Node3D, session: SessionData) -> Node3D:
	var controlled_player: Node3D
	for position: Dictionary in ScenarioData.positions_for(session.team_size):
		var x_value := (float(position.get("x", 50.0)) - 50.0) * WORLD_SCALE
		var z_value := (float(position.get("y", 67.0)) - 67.0) * WORLD_SCALE
		var selected := String(position.get("id", "")) == session.position_id
		var team_player := _add_player(world, Vector3(x_value, 0.0, z_value), Color("#d75236"), selected)
		if selected:
			controlled_player = team_player
		_add_player(world, Vector3(-x_value, 0.0, -z_value), Color("#366eb8"), false)
	return controlled_player

static func _add_player(world: Node3D, location: Vector3, shirt_color: Color, selected: bool) -> Node3D:
	var player := Node3D.new()
	player.position = location
	world.add_child(player)
	if selected:
		var marker_mesh := CylinderMesh.new()
		marker_mesh.top_radius = 1.0
		marker_mesh.bottom_radius = 1.0
		marker_mesh.height = 0.08
		var marker := _mesh_instance(marker_mesh, Color("#ffd66b"))
		marker.position.y = 0.09
		player.add_child(marker)
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.62
	body_mesh.height = 1.9
	var body := _mesh_instance(body_mesh, shirt_color)
	body.position.y = 1.15
	player.add_child(body)
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.47
	head_mesh.height = 0.94
	var head := _mesh_instance(head_mesh, Color("#d9a078"))
	head.position.y = 2.35
	player.add_child(head)
	return player

static func _add_goal(world: Node3D, z_position: float) -> void:
	var goal_color := Color("#f4f4e8")
	for side: int in [-1, 1]:
		_add_box(world, Vector3(float(side) * 5.2, 2.3, z_position), Vector3(0.22, 4.6, 0.22), goal_color)
	_add_box(world, Vector3(0.0, 4.6, z_position), Vector3(10.6, 0.22, 0.22), goal_color)

static func _add_box(parent: Node3D, location: Vector3, dimensions: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var instance := _mesh_instance(mesh, color)
	instance.position = location
	parent.add_child(instance)

static func _mesh_instance(mesh: Mesh, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	instance.material_override = material
	return instance

static func _draw_field_ring(canvas: CanvasItem, camera: Camera3D, scale_to_screen: Vector2, point: Vector2, radius: float, color: Color, line_width: float) -> void:
	var center := camera.unproject_position(field_to_world(point, 0.35)) * scale_to_screen
	var edge := camera.unproject_position(field_to_world(point + Vector2(radius, 0.0), 0.35)) * scale_to_screen
	var screen_radius := maxf(center.distance_to(edge), 12.0)
	canvas.draw_circle(center, screen_radius, Color(color.r, color.g, color.b, 0.20))
	canvas.draw_arc(center, screen_radius, 0.0, TAU, 48, color, line_width, true)

static func _scenario_point(scenario: Dictionary, key: String) -> Vector2:
	var value: Variant = scenario.get(key, [50.0, 70.0])
	if value is Vector2:
		return value
	if value is Array and value.size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return Vector2(50.0, 70.0)

static func match_radius(radius_key: String, team_size: int) -> float:
	var radii: Dictionary = ScenarioData.MATCH_SETTINGS.get(radius_key, {})
	return float(radii.get(team_size, radii.get(5, 15.0)))
