extends Node3D
class_name MangaStadium
## The manga stadium: mown pitch with painted lines, goals and nets,
## advertising boards (original, invented brands only) and stands full of
## supporters. Mobile budget: a handful of meshes, unshaded or cel-shaded
## materials, no textures to load.
##
## The layout (see LAYOUT_* and build()) is centred on x = 0 and z = centre_z;
## the goal lines are at centre_z ± half_length. `marking_scale` is world units
## per metre for the painted lines, `goal_scale` enlarges the goals the same way
## the match enlarges its players.

const GRASS_SHADER: Shader = preload("res://src/godot/shaders/pitch_grass.gdshader")
const NET_SHADER: Shader = preload("res://src/godot/shaders/goal_net.gdshader")
const CROWD_SHADER: Shader = preload("res://src/godot/shaders/crowd.gdshader")
const HAIR_SHADER: Shader = preload("res://src/godot/shaders/toon_hair.gdshader")
const OUTLINE_SHADER: Shader = preload("res://src/godot/shaders/toon_outline.gdshader")
const GOAL_WIDTH: float = 7.32
const GOAL_HEIGHT: float = 2.44
const GOAL_DEPTH: float = 2.0
## Invented sponsor words painted on the boards.
const BOARD_WORDS: Array[String] = ["COMÈTE COLA", "ORAGE SPORT", "PIXEL BANK", "SUPER MOUSSE", "TURBO FRITES", "GALAXY JUS"]
## Real-size half pitch around one goal (the art test pitch).
const LAYOUT_TEST_PITCH: Dictionary = {
	"centre_z": 32.5, "half_length": 52.5, "half_width": 34.0, "marking_scale": 1.0,
	"goal_scale": 1.0, "line_width": 0.14, "both_goals": false
}
## The tactical match pitch of TacticalRules (100 x 140 field units).
const LAYOUT_MATCH: Dictionary = {
	"centre_z": 0.0, "half_length": 43.0, "half_width": 29.5, "marking_scale": 0.82,
	"goal_scale": 1.45, "line_width": 0.3, "both_goals": true,
	# The camera looks over the +Z end: no stand there to hide the pitch.
	"far_stand": false, "crowd_density": 0.42, "behind_goal_dim": 0.72
}

## Goal line of the near goal (the one at the smaller z).
var goal_line_z: float = -20.0
## Centre of the near goal mouth on its goal line, at ground level.
var goal_center: Vector3
## Centre of the far goal mouth (only with both_goals).
var far_goal_center: Vector3
var layout: Dictionary = {}

var _crowd_materials: Array[ShaderMaterial] = []

## Build everything. `home` and `away` tint the supporters; `stadium_layout`
## is LAYOUT_TEST_PITCH (default) or LAYOUT_MATCH.
func build(home: Color, away: Color, stadium_layout: Dictionary = LAYOUT_TEST_PITCH) -> void:
	layout = stadium_layout
	var centre := float(layout["centre_z"])
	var half_length := float(layout["half_length"])
	goal_line_z = centre - half_length
	goal_center = Vector3(0.0, 0.0, goal_line_z)
	far_goal_center = Vector3(0.0, 0.0, centre + half_length)
	_build_grass()
	_build_goal(goal_center, 0.0)
	if bool(layout.get("both_goals", false)):
		_build_goal(far_goal_center, PI)
	_build_boards()
	_build_stands(home, away)

## 0 = calm crowd, 1 = the whole stand jumps (after a goal or a technique).
func set_excitement(value: float) -> void:
	for material in _crowd_materials:
		material.set_shader_parameter("excitement", value)

## A point inside the near goal, `side` -1..1 across the mouth, `height` 0..1 up.
func goal_target(side: float, height: float) -> Vector3:
	var scale := float(layout.get("goal_scale", 1.0))
	return goal_center + Vector3(side * (GOAL_WIDTH * 0.5 - 0.4) * scale, lerpf(0.3, GOAL_HEIGHT - 0.3, height) * scale, -0.6 * scale)

func _half_width() -> float:
	return float(layout["half_width"])

func _build_grass() -> void:
	var grass := MeshInstance3D.new()
	grass.name = "Grass"
	var plane := PlaneMesh.new()
	var margin := 8.0 * float(layout["marking_scale"])
	var centre := float(layout["centre_z"])
	var half_length := float(layout["half_length"])
	if bool(layout.get("both_goals", false)):
		plane.size = Vector2(_half_width() * 2.0 + margin * 2.0, half_length * 2.0 + margin * 2.0)
		grass.position = Vector3(0.0, 0.0, centre)
	else:
		plane.size = Vector2(_half_width() * 2.0 + margin * 2.0, 70.0)
		grass.position = Vector3(0.0, 0.0, goal_line_z + 30.0)
	grass.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = GRASS_SHADER
	material.set_shader_parameter("centre_z", centre)
	material.set_shader_parameter("half_length", half_length)
	material.set_shader_parameter("half_width", _half_width())
	material.set_shader_parameter("marking_scale", float(layout["marking_scale"]))
	material.set_shader_parameter("line_width", float(layout.get("line_width", 0.14)))
	grass.material_override = material
	add_child(grass)

func _toon(color: Color, outline: bool = true) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = HAIR_SHADER
	material.set_shader_parameter("hair_color", color)
	material.set_shader_parameter("highlight_strength", 0.0)
	if outline:
		var ink := ShaderMaterial.new()
		ink.shader = OUTLINE_SHADER
		material.next_pass = ink
	return material

## Goal at `center` (goal line, ground), opening towards +Z before `yaw`.
func _build_goal(center: Vector3, yaw: float) -> void:
	var goal := Node3D.new()
	goal.name = "Goal"
	goal.position = center
	goal.rotation.y = yaw
	goal.scale = Vector3.ONE * float(layout.get("goal_scale", 1.0))
	add_child(goal)
	var white := _toon(Color("#f6f6f0"))
	var radius := 0.06
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = radius
	post_mesh.bottom_radius = radius
	post_mesh.height = GOAL_HEIGHT
	for side: float in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		post.mesh = post_mesh
		post.material_override = white
		post.position = Vector3(side * GOAL_WIDTH * 0.5, GOAL_HEIGHT * 0.5, 0.0)
		goal.add_child(post)
	var bar_mesh := CylinderMesh.new()
	bar_mesh.top_radius = radius
	bar_mesh.bottom_radius = radius
	bar_mesh.height = GOAL_WIDTH + radius * 2.0
	var bar := MeshInstance3D.new()
	bar.mesh = bar_mesh
	bar.material_override = white
	bar.rotation.z = PI * 0.5
	bar.position = Vector3(0.0, GOAL_HEIGHT, 0.0)
	goal.add_child(bar)
	var net := ShaderMaterial.new()
	net.shader = NET_SHADER
	# Back, roof and both sides of the net.
	_net_panel(goal, net, Vector2(GOAL_WIDTH, GOAL_HEIGHT), Transform3D(Basis(), Vector3(0.0, GOAL_HEIGHT * 0.5, -GOAL_DEPTH)), Vector2(40, 14))
	_net_panel(goal, net, Vector2(GOAL_WIDTH, GOAL_DEPTH), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, GOAL_HEIGHT, -GOAL_DEPTH * 0.5)), Vector2(40, 11))
	for side: float in [-1.0, 1.0]:
		_net_panel(goal, net, Vector2(GOAL_DEPTH, GOAL_HEIGHT), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(side * GOAL_WIDTH * 0.5, GOAL_HEIGHT * 0.5, -GOAL_DEPTH * 0.5)), Vector2(11, 14))

func _net_panel(parent: Node3D, material: ShaderMaterial, size: Vector2, placement: Transform3D, cells: Vector2) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var panel := MeshInstance3D.new()
	panel.mesh = quad
	var panel_material := material.duplicate() as ShaderMaterial
	panel_material.set_shader_parameter("cells", cells)
	panel.material_override = panel_material
	panel.transform = placement
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(panel)

func _build_boards() -> void:
	var colors: Array[Color] = [Color("#ffcf3f"), Color("#2f63b5"), Color("#d75236"), Color("#1fa67a"), Color("#7b4bd8"), Color("#f2f2ea")]
	var m := float(layout["marking_scale"])
	var height := 1.0 * maxf(m, float(layout.get("goal_scale", 1.0)) * 0.8)
	var ends: Array[float] = [goal_line_z - 4.0 * m]
	if bool(layout.get("both_goals", false)):
		ends.append(far_goal_center.z + 4.0 * m)
	var count := 8
	var width := (_half_width() * 2.0 + 6.0 * m) / count
	for end_index in range(ends.size()):
		var yaw := 0.0 if end_index == 0 else PI
		for index in range(count):
			var x := -_half_width() - 3.0 * m + width * (index + 0.5)
			_board(Vector3(x, height * 0.5, ends[end_index]), width, height, yaw, colors[(index + end_index) % colors.size()], BOARD_WORDS[(index + end_index * 2) % BOARD_WORDS.size()])
	var side_start := goal_line_z + 4.0 * m
	var side_end := far_goal_center.z - 4.0 * m if bool(layout.get("both_goals", false)) else goal_line_z + 58.0
	var side_count := 6 if not bool(layout.get("both_goals", false)) else 8
	var side_width := (side_end - side_start) / side_count
	for side: float in [-1.0, 1.0]:
		for index in range(side_count):
			var z := side_start + side_width * (index + 0.5)
			_board(Vector3(side * (_half_width() + 3.0 * m), height * 0.5, z), side_width, height, side * -PI * 0.5, colors[(index + 2) % colors.size()], BOARD_WORDS[(index + 3) % BOARD_WORDS.size()])

func _board(position_on_pitch: Vector3, width: float, height: float, yaw: float, color: Color, word: String) -> void:
	var board := Node3D.new()
	board.position = position_on_pitch
	board.rotation.y = yaw
	add_child(board)
	var box := BoxMesh.new()
	box.size = Vector3(width - 0.1, height, 0.2)
	var panel := MeshInstance3D.new()
	panel.mesh = box
	panel.material_override = _toon(color, false)
	board.add_child(panel)
	var label := Label3D.new()
	label.text = word
	label.font_size = 96
	label.pixel_size = 0.006 * height
	label.outline_size = 14
	label.modulate = Color.WHITE if color.get_luminance() < 0.6 else Color("#1a1a2a")
	label.outline_modulate = Color(0, 0, 0, 0.35)
	label.position = Vector3(0.0, 0.0, 0.11)
	label.shaded = false
	board.add_child(label)

func _build_stands(home: Color, away: Color) -> void:
	var m := float(layout["marking_scale"])
	var both := bool(layout.get("both_goals", false))
	var depth := 22.0 * maxf(m, 0.8)
	var length := far_goal_center.z - goal_line_z if both else 70.0
	var middle := (goal_line_z + far_goal_center.z) * 0.5 if both else goal_line_z + 30.0
	var behind := _stand(Vector2(_half_width() * 2.0 + 30.0 * m, depth), Vector3(0.0, 0.0, goal_line_z - 7.0 * m), 0.0, home, away)
	behind.name = "StandBehindGoal"
	var dim := float(layout.get("behind_goal_dim", 0.0))
	_crowd_materials.back().set_shader_parameter("dim", dim)
	var behind_roof := behind.get_child(behind.get_child_count() - 1) as MeshInstance3D
	(behind_roof.material_override as ShaderMaterial).set_shader_parameter("hair_color", Color("#e9edf5").lerp(Color("#1c2c4a"), dim))
	if both and bool(layout.get("far_stand", true)):
		var far := _stand(Vector2(_half_width() * 2.0 + 30.0 * m, depth), Vector3(0.0, 0.0, far_goal_center.z + 7.0 * m), PI, home, away)
		far.name = "StandFarGoal"
	for side: float in [-1.0, 1.0]:
		var stand := _stand(Vector2(length, depth), Vector3(side * (_half_width() + 6.0 * m), 0.0, middle), side * -PI * 0.5, home, away)
		stand.name = "StandSide%d" % int(side)

## A sloped stand facing the pitch (+Z before `yaw`), from the bottom edge at
## `base` rising away from the pitch.
func _stand(size: Vector2, base: Vector3, yaw: float, home: Color, away: Color) -> Node3D:
	var stand := Node3D.new()
	stand.position = base
	stand.rotation.y = yaw
	add_child(stand)
	var quad := QuadMesh.new()
	quad.size = size
	var crowd := MeshInstance3D.new()
	crowd.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = CROWD_SHADER
	material.set_shader_parameter("home_color", home)
	material.set_shader_parameter("away_color", away)
	var density := float(layout.get("crowd_density", 1.0))
	material.set_shader_parameter("rows", Vector2(size.x * 2.2 * 22.0 / size.y, 20.0) * density)
	crowd.material_override = material
	crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crowd_materials.append(material)
	# Tilt back 35 degrees; the bottom edge sits 1.5 m above the ground.
	var tilt := deg_to_rad(35.0)
	crowd.transform = Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3(0.0, 1.5 + size.y * 0.5 * cos(tilt), -size.y * 0.5 * sin(tilt)))
	stand.add_child(crowd)
	var roof := MeshInstance3D.new()
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(size.x, 0.6, 9.0 * size.y / 22.0)
	roof.mesh = roof_mesh
	roof.material_override = _toon(Color("#e9edf5"), false)
	var top := crowd.transform * Vector3(0.0, size.y * 0.5, 0.0)
	roof.position = top + Vector3(0.0, 4.0, 2.0)
	roof.rotation.x = deg_to_rad(-8.0)
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stand.add_child(roof)
	return stand
