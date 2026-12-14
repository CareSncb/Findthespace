extends Node
class_name VfxLibrary
## Manga effects, created by id so techniques can list them in data.
## Screen effects go into `overlay` (a full-screen Control above the 3D view);
## world effects go into `world` (the pitch's Node3D). Every effect frees
## itself when it ends. Mobile budget: CPU particles, unshaded materials, no
## post-processing pass.
##
## play() parameters (all optional):
##   position: Vector3  world position (aura, dust)
##   target:   Node3D   node to follow (ball_trail, aura, afterimage)
##   color:    Color    tint (aura, speed_lines, ball_trail)
##   text:     String   words to show (shout_text)
##   seconds:  float    duration override

const EFFECT_IDS: Array[String] = ["speed_lines", "impact_frame", "aura", "ball_trail", "dust", "shout_text", "afterimage"]
const DEFAULT_SECONDS: Dictionary = {
	"speed_lines": 0.6, "impact_frame": 0.2, "aura": 1.2, "ball_trail": 1.0,
	"dust": 0.8, "shout_text": 1.1, "afterimage": 0.6
}

var overlay: Control
var world: Node3D
## Size of world effects relative to the original pitch scale (characters about
## 3 units tall). The manga stadium uses real metres and sets about 0.5.
var effect_scale: float = 1.0

const AURA_SHADER: Shader = preload("res://src/godot/shaders/aura.gdshader")

## Radial manga speed lines drawn around the screen centre.
class SpeedLines extends Control:
	var line_color: Color = Color(1, 1, 1, 0.85)
	var line_count: int = 48
	var inner_ratio: float = 0.42
	var seed_value: int = 7

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var center := size * 0.5
		var outer := size.length() * 0.6
		for index in range(line_count):
			var angle := TAU * float(index) / float(line_count) + rng.randf_range(-0.05, 0.05)
			var direction := Vector2.from_angle(angle)
			var start := center + direction * outer * rng.randf_range(inner_ratio, inner_ratio + 0.2)
			var width := rng.randf_range(1.5, 5.0)
			draw_line(start, center + direction * outer, line_color, width)

## Create the library. Either target may be null; effects needing it are skipped.
func _init(screen_overlay: Control = null, world_root: Node3D = null) -> void:
	overlay = screen_overlay
	world = world_root

## Start effect `effect_id`. Returns the created node, or null when the id is
## unknown or its target layer is missing.
func play(effect_id: String, params: Dictionary = {}) -> Node:
	var seconds := float(params.get("seconds", DEFAULT_SECONDS.get(effect_id, 0.5)))
	match effect_id:
		"speed_lines":
			return _speed_lines(params, seconds)
		"impact_frame":
			return _impact_frame(seconds)
		"shout_text":
			return _shout_text(String(params.get("text", "!")), seconds)
		"aura":
			return _aura(params, seconds)
		"ball_trail":
			return _ball_trail(params, seconds)
		"dust":
			return _dust(params, seconds)
		"afterimage":
			return _afterimage(params, seconds)
	return null

func _speed_lines(params: Dictionary, seconds: float) -> Node:
	if overlay == null:
		return null
	var lines := SpeedLines.new()
	lines.line_color = params.get("color", Color(1, 1, 1, 0.85))
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(lines)
	var tween := lines.create_tween()
	tween.tween_property(lines, "modulate:a", 0.0, seconds).from(1.0)
	tween.tween_callback(lines.queue_free)
	return lines

func _impact_frame(seconds: float) -> Node:
	if overlay == null:
		return null
	var flash := ColorRect.new()
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 1, 1, 0.9)
	overlay.add_child(flash)
	# Real time: an impact frame is a flash, even while the match is in slow motion.
	var tween := flash.create_tween().set_ignore_time_scale(true)
	tween.tween_property(flash, "color", Color(0, 0, 0, 0.75), seconds * 0.4)
	tween.tween_property(flash, "color", Color(0, 0, 0, 0.0), seconds * 0.6)
	tween.tween_callback(flash.queue_free)
	return flash

func _shout_text(text: String, seconds: float) -> Node:
	if overlay == null:
		return null
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_override("font", MangaUi.headline_font())
	label.add_theme_font_size_override("font_size", 52)
	label.add_theme_color_override("font_color", Color("#fff3c4"))
	label.add_theme_color_override("font_outline_color", Color("#141018"))
	label.add_theme_constant_override("outline_size", 14)
	label.rotation_degrees = -6.0
	overlay.add_child(label)
	label.pivot_offset = overlay.size * 0.5
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, seconds * 0.2).from(Vector2.ONE * 1.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(seconds * 0.5)
	tween.tween_property(label, "modulate:a", 0.0, seconds * 0.3)
	tween.tween_callback(label.queue_free)
	return label

func _aura(params: Dictionary, seconds: float) -> Node:
	if world == null:
		return null
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.7 * effect_scale
	mesh.bottom_radius = 1.0 * effect_scale
	mesh.height = 4.2 * effect_scale
	mesh.radial_segments = 24
	mesh.rings = 6
	mesh.cap_top = false
	mesh.cap_bottom = false
	var aura := MeshInstance3D.new()
	aura.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = AURA_SHADER
	material.set_shader_parameter("aura_color", params.get("color", Color("#ffcf4a")))
	aura.material_override = material
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(aura)
	_place(aura, params, Vector3(0.0, 1.9 * effect_scale, 0.0))
	var target: Variant = params.get("target")
	if target is Node3D:
		# Follow the character while it moves during the technique.
		aura.reparent(target as Node3D, true)
	var tween := aura.create_tween()
	tween.tween_property(aura, "scale", Vector3(1.1, 1.05, 1.1), seconds * 0.3).from(Vector3(0.6, 0.7, 0.6))
	tween.tween_interval(seconds * 0.4)
	tween.tween_method(func(value: float) -> void: material.set_shader_parameter("intensity", value), 1.0, 0.0, seconds * 0.3)
	tween.tween_callback(aura.queue_free)
	return aura

func _ball_trail(params: Dictionary, seconds: float) -> Node:
	var target: Variant = params.get("target")
	var parent: Node3D = target if target is Node3D else world
	if parent == null:
		return null
	var trail := CPUParticles3D.new()
	trail.local_coords = false
	trail.amount = 40
	trail.lifetime = 0.35
	trail.direction = Vector3.ZERO
	trail.spread = 0.0
	trail.initial_velocity_min = 0.0
	trail.initial_velocity_max = 0.0
	trail.gravity = Vector3.ZERO
	trail.scale_amount_min = 0.5
	trail.scale_amount_max = 0.8
	var dot := SphereMesh.new()
	dot.radius = 0.22 * effect_scale
	dot.height = 0.44 * effect_scale
	dot.radial_segments = 8
	dot.rings = 4
	trail.mesh = dot
	trail.material_override = _glow_material(params.get("color", Color("#9be7ff")), 0.35)
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	trail.scale_amount_curve = curve
	parent.add_child(trail)
	if parent == world:
		_place(trail, params, Vector3.ZERO)
	trail.emitting = true
	_free_after(trail, seconds + trail.lifetime)
	return trail

func _dust(params: Dictionary, seconds: float) -> Node:
	if world == null:
		return null
	var dust := CPUParticles3D.new()
	dust.one_shot = true
	dust.explosiveness = 0.9
	dust.amount = 24
	dust.lifetime = seconds
	dust.direction = Vector3.UP
	dust.spread = 75.0
	dust.initial_velocity_min = 2.0 * effect_scale
	dust.initial_velocity_max = 4.5 * effect_scale
	dust.gravity = Vector3(0.0, -6.0 * effect_scale, 0.0)
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.2
	var puff := SphereMesh.new()
	puff.radius = 0.25 * effect_scale
	puff.height = 0.5 * effect_scale
	puff.radial_segments = 6
	puff.rings = 3
	dust.mesh = puff
	dust.material_override = _glow_material(Color("#d8c9a8"), 0.7, false)
	world.add_child(dust)
	_place(dust, params, Vector3(0.0, 0.2, 0.0))
	dust.emitting = true
	_free_after(dust, seconds + 0.1)
	return dust

func _afterimage(params: Dictionary, seconds: float) -> Node:
	if world == null:
		return null
	var holder := Node3D.new()
	world.add_child(holder)
	var target: Variant = params.get("target")
	var origin: Vector3 = (target as Node3D).global_position if target is Node3D else params.get("position", Vector3.ZERO)
	var behind: Vector3 = -(target as Node3D).global_transform.basis.z if target is Node3D else Vector3.FORWARD
	var silhouette := CapsuleMesh.new()
	silhouette.radius = 0.55 * effect_scale
	silhouette.height = 3.0 * effect_scale
	for index in range(3):
		var ghost := MeshInstance3D.new()
		ghost.mesh = silhouette
		ghost.material_override = _glow_material(params.get("color", Color("#7fd8ff")), 0.35 - 0.1 * float(index))
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ghost)
		ghost.global_position = origin - behind * 0.9 * effect_scale * float(index + 1) + Vector3(0.0, 1.5 * effect_scale, 0.0)
		var tween := ghost.create_tween()
		tween.tween_property(ghost, "transparency", 1.0, seconds).set_delay(0.05 * float(index))
	_free_after(holder, seconds + 0.2)
	return holder

func _place(node: Node3D, params: Dictionary, lift: Vector3) -> void:
	var target: Variant = params.get("target")
	if target is Node3D:
		node.global_position = (target as Node3D).global_position + lift
	else:
		node.global_position = (params.get("position", Vector3.ZERO) as Vector3) + lift

func _free_after(node: Node, seconds: float) -> void:
	var tween := node.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(node.queue_free)

func _glow_material(color: Color, alpha: float, additive: bool = true) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color.r, color.g, color.b, clampf(alpha, 0.05, 1.0))
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
