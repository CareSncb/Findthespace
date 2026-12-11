extends Node
class_name TechniquePlayer
## Stages one special technique: the actor's animation and expression, the
## camera cinematic, the timed manga effects and the sound cue.
## Dependencies are injected so the same staging runs in every match mode and
## in tests.

signal technique_started(technique_id: String)
signal technique_finished(technique_id: String)

var director: MatchDirector
var vfx: VfxLibrary
## Called once per technique with its `sfx` dictionary ({"cue", "pitch"}).
var sound: Callable
var language: String = "fr"

var _technique: TechniqueData
var _actor: PlayerCharacter
var _ball: Node3D
var _elapsed: float = 0.0
var _duration: float = 0.0
var _pending_effects: Array[Dictionary] = []

## Inject collaborators; any of them may be null/empty and is then skipped.
func setup(match_director: MatchDirector, effects: VfxLibrary, sound_callback: Callable = Callable(), text_language: String = "fr") -> void:
	director = match_director
	vfx = effects
	sound = sound_callback
	language = text_language

## True while a technique is being staged.
func is_playing() -> bool:
	return _technique != null

## Stage `technique` performed by `actor` with `ball`. Returns false when
## another technique is already playing or the input is missing.
func play(technique: TechniqueData, actor: PlayerCharacter, ball: Node3D) -> bool:
	if is_playing() or technique == null or actor == null:
		return false
	_technique = technique
	_actor = actor
	_ball = ball
	_elapsed = 0.0
	_duration = maxf(technique.cinematic_seconds(), 0.1)
	_pending_effects = technique.vfx.duplicate()
	_pending_effects.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("at", 0.0)) < float(b.get("at", 0.0)))
	actor.perform(PlayerCharacter.State.TECHNIQUE, _duration, technique.expression, technique.animation)
	if director != null:
		director.play_cinematic(technique, actor, ball)
	if sound.is_valid():
		sound.call(technique.sfx)
	technique_started.emit(technique.id)
	_fire_due_effects()
	return true

## Advance the staging by `delta` seconds of game time; called every frame.
func advance(delta: float) -> void:
	if not is_playing():
		return
	_elapsed += delta
	_fire_due_effects()
	if _elapsed >= _duration and _pending_effects.is_empty():
		var finished_id := _technique.id
		_technique = null
		_actor = null
		_ball = null
		technique_finished.emit(finished_id)

func _process(delta: float) -> void:
	advance(delta)

func _fire_due_effects() -> void:
	while not _pending_effects.is_empty() and float(_pending_effects[0].get("at", 0.0)) <= _elapsed:
		var effect: Dictionary = _pending_effects.pop_front()
		var effect_id := String(effect.get("id", ""))
		if vfx != null:
			var params := {"target": _actor, "position": _actor.global_position if _actor.is_inside_tree() else Vector3.ZERO}
			if effect_id == "ball_trail" and is_instance_valid(_ball):
				params["target"] = _ball
			if effect_id == "shout_text":
				params["text"] = _technique.shout(language)
			vfx.play(effect_id, params)
		if effect_id == "impact_frame" and director != null:
			director.shake(0.25, 0.3)
