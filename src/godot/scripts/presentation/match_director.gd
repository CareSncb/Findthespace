extends Node
class_name MatchDirector
## Drives the match camera: a smooth follow camera during play, a tactical
## overview, and short cinematics made of camera shots for special techniques.
## The camera is injected so any screen can hand over its own Camera3D.

signal cinematic_started(technique_id: String)
signal shot_changed(shot: String)
signal cinematic_finished(technique_id: String)

enum Mode { FOLLOW, OVERVIEW, CINEMATIC }

## Camera shots a technique may list in techniques.json.
const SHOT_TYPES: Array[String] = ["wide", "low_angle", "face_close", "side_track", "behind_actor", "ball_chase"]

var camera: Camera3D
var mode: Mode = Mode.FOLLOW
## Node the follow camera tracks (usually the controlled PlayerCharacter).
var follow_target: Node3D
## Offset of the follow camera from its target, in world units.
var follow_offset: Vector3 = Vector3(0.0, 20.0, 24.0)
## How quickly the follow camera catches up (higher = snappier).
var follow_sharpness: float = 4.0
## Seconds of target velocity added ahead of the target ("look-ahead").
var follow_lead_seconds: float = 0.35
## Added to the point the follow camera looks at (e.g. towards the goal, so a
## portrait screen shows where the play is going).
var follow_look_offset: Vector3 = Vector3.ZERO
## Overview framing used by Mode.OVERVIEW.
var overview_transform: Transform3D = Transform3D(Basis(), Vector3(0.0, 62.0, 82.0)).looking_at(Vector3.ZERO, Vector3.UP)
## Multiplies every cinematic offset; 1.0 suits a character about 3 units tall.
var character_scale: float = 1.0
## When false, cinematics leave Engine.time_scale alone (used by tests).
var use_slow_motion: bool = true

var _shots: Array[Dictionary] = []
var _shot_index: int = -1
var _shot_elapsed: float = 0.0
var _technique_id: String = ""
var _actor: Node3D
var _ball: Node3D
var _previous_time_scale: float = 1.0
var _shake_strength: float = 0.0
var _shake_remaining: float = 0.0

## Use `target_camera` for every following call.
func attach_camera(target_camera: Camera3D) -> void:
	camera = target_camera

## Camera transform for one cinematic shot. Pure: depends only on its inputs.
## `actor_forward` is the direction the actor faces; it is flattened to the
## ground plane. `scale` multiplies every offset.
static func shot_transform(shot: String, actor_position: Vector3, actor_forward: Vector3, ball_position: Vector3, scale: float = 1.0) -> Transform3D:
	var forward := Vector3(actor_forward.x, 0.0, actor_forward.z)
	forward = forward.normalized() if forward.length() > 0.001 else Vector3.FORWARD
	var right := forward.cross(Vector3.UP).normalized()
	var up := Vector3.UP
	var eye := actor_position
	var target := actor_position
	match shot:
		"wide":
			eye = actor_position - forward * 10.0 * scale + up * 8.0 * scale
			target = actor_position + forward * 4.0 * scale
		"low_angle":
			eye = actor_position + forward * 2.2 * scale + right * 1.2 * scale + up * 0.4 * scale
			target = actor_position + up * 2.0 * scale
		"face_close":
			eye = actor_position + forward * 1.6 * scale + right * 0.3 * scale + up * 2.5 * scale
			target = actor_position + up * 2.5 * scale
		"side_track":
			eye = actor_position + right * 5.0 * scale + up * 1.6 * scale
			target = actor_position + up * 1.2 * scale
		"behind_actor":
			eye = actor_position - forward * 3.5 * scale + right * 0.8 * scale + up * 2.4 * scale
			target = actor_position + forward * 6.0 * scale + up * 1.0 * scale
		"ball_chase":
			var travel := Vector3(ball_position.x - actor_position.x, 0.0, ball_position.z - actor_position.z)
			var direction := travel.normalized() if travel.length() > 0.001 else forward
			eye = ball_position - direction * 4.0 * scale + up * 1.5 * scale
			target = ball_position
		_:
			eye = actor_position - forward * 10.0 * scale + up * 8.0 * scale
	if eye.is_equal_approx(target):
		target += forward
	return Transform3D(Basis(), eye).looking_at(target, Vector3.UP)

## Follow `target` with the smooth play camera.
func follow(target: Node3D) -> void:
	follow_target = target
	if mode != Mode.CINEMATIC:
		mode = Mode.FOLLOW

## Switch to the fixed tactical overview.
func show_overview() -> void:
	if mode != Mode.CINEMATIC:
		mode = Mode.OVERVIEW

## True while a technique cinematic is playing.
func is_playing_cinematic() -> bool:
	return mode == Mode.CINEMATIC

## Play the camera shots of `technique` around `actor` and `ball`. Slows time
## to technique.slowmo until the last shot ends.
func play_cinematic(technique: TechniqueData, actor: Node3D, ball: Node3D) -> void:
	if technique == null or technique.camera.is_empty():
		return
	_shots = technique.camera.duplicate()
	_shot_index = -1
	_technique_id = technique.id
	_actor = actor
	_ball = ball
	mode = Mode.CINEMATIC
	if use_slow_motion:
		_previous_time_scale = Engine.time_scale
		Engine.time_scale = technique.slowmo
	cinematic_started.emit(_technique_id)
	_next_shot()

## Shake the camera, e.g. on an impact frame.
func shake(strength: float, seconds: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_remaining = maxf(_shake_remaining, seconds)

## Advance the camera by `delta` seconds of game time; called every frame.
func advance(delta: float) -> void:
	if camera == null:
		return
	match mode:
		Mode.CINEMATIC:
			_shot_elapsed += delta
			if _shot_elapsed >= float(_shots[_shot_index].get("duration", 0.5)):
				_next_shot()
			if mode == Mode.CINEMATIC:
				_frame_current_shot()
		Mode.FOLLOW:
			if is_instance_valid(follow_target):
				var lead := Vector3.ZERO
				if follow_target is PlayerCharacter:
					lead = (follow_target as PlayerCharacter).move_velocity * follow_lead_seconds
				var desired := follow_target.global_position + lead + follow_offset
				var weight := clampf(delta * follow_sharpness, 0.0, 1.0)
				camera.global_position = camera.global_position.lerp(desired, weight)
				camera.look_at(follow_target.global_position + lead + follow_look_offset, Vector3.UP)
		Mode.OVERVIEW:
			var weight := clampf(delta * follow_sharpness, 0.0, 1.0)
			camera.global_transform = camera.global_transform.interpolate_with(overview_transform, weight)
	if _shake_remaining > 0.0:
		_shake_remaining -= delta
		camera.h_offset = randf_range(-_shake_strength, _shake_strength)
		camera.v_offset = randf_range(-_shake_strength, _shake_strength)
		if _shake_remaining <= 0.0:
			_shake_strength = 0.0
			camera.h_offset = 0.0
			camera.v_offset = 0.0

func _process(delta: float) -> void:
	advance(delta)

func _next_shot() -> void:
	_shot_index += 1
	_shot_elapsed = 0.0
	if _shot_index >= _shots.size():
		_finish_cinematic()
		return
	var shot := String(_shots[_shot_index].get("shot", "wide"))
	shot_changed.emit(shot)
	_frame_current_shot()

func _frame_current_shot() -> void:
	if camera == null or _shot_index < 0 or _shot_index >= _shots.size():
		return
	var actor_position := _actor.global_position if is_instance_valid(_actor) else Vector3.ZERO
	var actor_forward := -_actor.global_transform.basis.z if is_instance_valid(_actor) else Vector3.FORWARD
	var ball_position := _ball.global_position if is_instance_valid(_ball) else actor_position
	camera.global_transform = shot_transform(String(_shots[_shot_index].get("shot", "wide")), actor_position, actor_forward, ball_position, character_scale)

func _finish_cinematic() -> void:
	_shots.clear()
	_shot_index = -1
	mode = Mode.FOLLOW if is_instance_valid(follow_target) else Mode.OVERVIEW
	if use_slow_motion:
		Engine.time_scale = _previous_time_scale
	cinematic_finished.emit(_technique_id)
