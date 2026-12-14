extends Node3D
class_name PlayerCharacter
## A footballer on the pitch: identity (PlayerData), team, movement and an
## animation state machine. The look is delegated to a CharacterRig child.
##
## State rules:
## - IDLE and RUN are locomotion states, chosen from the movement speed.
## - TURN plays when a running player changes direction by at least
##   movement.turn_angle_degrees.
## - Every other state is a one-shot action lasting animation.durations[state];
##   afterwards the player returns to locomotion.
## - An action can only interrupt one of equal or lower priority (PRIORITY).

## Emitted on every state change.
signal state_changed(previous: State, current: State)
## Emitted when a one-shot action ends by itself.
signal action_finished(state: State)

enum State { IDLE, RUN, TURN, CONTROL, PASS, SHOT, HEADER, TACKLE, SAVE, REACT_HIT, CELEBRATE, DEJECTED, TECHNIQUE }

## Interrupt priority of each state; locomotion is 0.
const PRIORITY: Dictionary = {
	State.IDLE: 0, State.RUN: 0, State.TURN: 1,
	State.CONTROL: 2, State.PASS: 2, State.SHOT: 2, State.HEADER: 2, State.TACKLE: 2, State.SAVE: 2,
	State.REACT_HIT: 3,
	State.CELEBRATE: 4, State.DEJECTED: 4, State.TECHNIQUE: 4
}
## Default expression shown when a state starts.
const STATE_EXPRESSIONS: Dictionary = {
	State.IDLE: "neutral", State.RUN: "focused", State.TURN: "focused", State.CONTROL: "focused",
	State.PASS: "focused", State.SHOT: "fierce", State.HEADER: "fierce", State.TACKLE: "fierce",
	State.SAVE: "fierce", State.REACT_HIT: "sad", State.CELEBRATE: "joy", State.DEJECTED: "sad",
	State.TECHNIQUE: "shout"
}

var data: PlayerData
var team: TeamData
var rig: CharacterRig
var state: State = State.IDLE
var expression: String = "neutral"
## Planar velocity in world units per second.
var move_velocity: Vector3 = Vector3.ZERO
## Speed that counts as "top speed" for this player (after the speed stat).
var top_speed: float = 1.0
## When true the character moves itself by move_velocity each frame; screens
## that place players themselves set it to false.
var auto_move: bool = true
## When true (and auto_move is false) the character watches its own position:
## screens that tween players around get running legs and facing for free.
## Jumps larger than teleport_speed (units per second) count as placement,
## not running.
var track_motion: bool = false
var teleport_speed: float = 40.0
var _tracked_velocity: Vector3 = Vector3.ZERO
var _last_position: Vector3 = Vector3.ZERO
var _has_last_position: bool = false
var _tuning: Dictionary = {}
var _action_remaining: float = 0.0
var _facing: Vector3 = Vector3.FORWARD

## Attach identity, team, tuning (tuning.json) and the visual rig.
## `base_speed` is the match's base run speed before the speed statistic.
func setup(player_data: PlayerData, player_team: TeamData, tuning: Dictionary, character_rig: CharacterRig, base_speed: float = 1.0) -> void:
	data = player_data
	team = player_team
	_tuning = tuning
	top_speed = base_speed * (player_data.run_speed_factor(tuning) if player_data != null else 1.0)
	if rig != null and rig != character_rig and rig.get_parent() == self:
		rig.queue_free()
	rig = character_rig
	if rig != null:
		if rig.get_parent() == null:
			add_child(rig)
		rig.apply_look(player_data, player_team)
		rig.play_state(state_name(state), 0.0)
		rig.set_expression(expression)

## Lower-case name of a state, as passed to the rig ("shot", "react_hit"...).
static func state_name(value: State) -> String:
	return String(State.keys()[value]).to_lower()

## True while a one-shot action is playing.
func is_busy() -> bool:
	return _action_remaining > 0.0

## Set the movement for this frame. Changes IDLE/RUN, triggers TURN on a sharp
## direction change, and never interrupts a one-shot action.
func set_move_velocity(velocity: Vector3) -> void:
	var planar := Vector3(velocity.x, 0.0, velocity.z)
	var previous := move_velocity
	move_velocity = planar
	if rig != null:
		rig.set_locomotion(speed_ratio())
	if is_busy():
		return
	var movement: Dictionary = _tuning.get("movement", {})
	var running := speed_ratio() >= float(movement.get("run_threshold", 0.6))
	if running and state == State.RUN and previous.length() > 0.01 and planar.length() > 0.01:
		var angle := rad_to_deg(previous.angle_to(planar))
		if angle >= float(movement.get("turn_angle_degrees", 100.0)):
			perform(State.TURN)
			return
	_set_state(State.RUN if running else State.IDLE)

## Current speed as a fraction of top speed (0.0 to 1.0+).
func speed_ratio() -> float:
	return move_velocity.length() / maxf(top_speed, 0.001)

## Start a one-shot action. Returns its duration in seconds, or 0.0 when a
## higher-priority action is playing and the request is refused.
## `duration_override` > 0 replaces the tuned duration (used by techniques).
## `clip_name` plays a specific animation instead of the state's default one.
func perform(action: State, duration_override: float = 0.0, expression_override: String = "", clip_name: String = "") -> float:
	if PRIORITY[action] == 0:
		_action_remaining = 0.0
		_set_state(action)
		return 0.0
	if is_busy() and int(PRIORITY[action]) < int(PRIORITY[state]):
		return 0.0
	var durations: Dictionary = (_tuning.get("animation", {}) as Dictionary).get("durations", {})
	var duration := duration_override if duration_override > 0.0 else float(durations.get(state_name(action), 0.5))
	_action_remaining = duration
	_set_state(action, true, duration, clip_name)
	if not expression_override.is_empty():
		set_expression(expression_override)
	return duration

## Turn to face `point` on the ground plane at once (e.g. before a pass).
func face_towards(point: Vector3) -> void:
	var direction := Vector3(point.x - global_position.x, 0.0, point.z - global_position.z)
	if direction.length() < 0.001:
		return
	_facing = direction.normalized()
	if is_inside_tree():
		look_at(global_position + _facing, Vector3.UP)

## Show a facial expression (see TechniqueData.EXPRESSIONS).
func set_expression(value: String) -> void:
	expression = value
	if rig != null:
		rig.set_expression(value)

## Advance timers and facing; called every frame, and directly by tests.
func advance(delta: float) -> void:
	if track_motion and not auto_move:
		_track_motion(delta)
	if is_busy():
		_action_remaining -= delta
		if _action_remaining <= 0.0:
			_action_remaining = 0.0
			var finished := state
			action_finished.emit(finished)
			var movement: Dictionary = _tuning.get("movement", {})
			_set_state(State.RUN if speed_ratio() >= float(movement.get("run_threshold", 0.6)) else State.IDLE)
	if move_velocity.length() > 0.01:
		_facing = _facing.slerp(move_velocity.normalized(), clampf(delta * 10.0, 0.0, 1.0)).normalized()
		if is_inside_tree():
			look_at(global_position + _facing, Vector3.UP)
	if auto_move and is_inside_tree():
		global_position += move_velocity * delta

func _process(delta: float) -> void:
	advance(delta)

## Derive move_velocity from how far the character moved since last frame.
func _track_motion(delta: float) -> void:
	var here := global_position if is_inside_tree() else position
	if _has_last_position and delta > 0.0:
		var step := here - _last_position
		step.y = 0.0
		var measured := step / delta
		if measured.length() > teleport_speed:
			measured = Vector3.ZERO
			_tracked_velocity = Vector3.ZERO
		_tracked_velocity = _tracked_velocity.lerp(measured, clampf(delta * 10.0, 0.0, 1.0))
		if _tracked_velocity.length() < 0.05:
			_tracked_velocity = Vector3.ZERO
		set_move_velocity(_tracked_velocity)
	_last_position = here
	_has_last_position = true

func _set_state(next: State, restart: bool = false, duration: float = 0.0, clip_name: String = "") -> void:
	if next == state and not restart:
		return
	var previous := state
	state = next
	var blend := float((_tuning.get("animation", {}) as Dictionary).get("blend_seconds", 0.15))
	if rig != null:
		rig.play_state(state_name(next), blend, duration, clip_name)
	set_expression(String(STATE_EXPRESSIONS.get(next, "neutral")))
	state_changed.emit(previous, next)
