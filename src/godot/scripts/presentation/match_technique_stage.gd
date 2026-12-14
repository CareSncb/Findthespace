extends Node
class_name MatchTechniqueStage
## Turns a full Spirit gauge into a special technique inside a real match.
##
## The tactical screens decide *whether* a technique happens (a good placement
## with a full gauge). This node decides *which* one (TechniqueSelector, with
## the kinds that fit the situation, see kinds_for) and stages it on the manga
## pitch: MatchDirector camera shots over the screen's own camera, VfxLibrary
## effects, the technique sound, and the ball's flight at the clip's contact
## frame. While it plays the screen pauses its own timers (is_playing()).

## Emitted once the technique, its camera shots and the ball's flight are over.
signal finished(technique_id: String, goal: bool)

## Kinds tried for each situation, best first. "attack" is our ball,
## "defend" theirs. The first group with an available technique wins.
const ATTACK_KINDS: Array = [["shot", "curve_shot", "header"], ["pass"], ["dribble"]]
const DEFEND_KINDS: Array = [["interception", "block"], ["dribble"]]
const KEEPER_DEFEND_KINDS: Array = [["save"]]
const KEEPER_ATTACK_KINDS: Array = [["pass"], ["save"]]
## Kinds that end in a goal for the child's team.
const SCORING_KINDS: Array[String] = ["shot", "curve_shot", "header"]

var director: MatchDirector
var vfx: VfxLibrary
var technique_player: TechniquePlayer
var language: String = "fr"
## Technique ids played this match, in order (for the report and trophies).
var played: Array[String] = []

var _pitch: Dictionary = {}
var _settings: Dictionary = {}
var _playing: TechniqueData
var _goal: bool = false
var _ball_busy: bool = false
var _cinematic_busy: bool = false
## Players hidden so the close-up shots are not blocked; shown again after.
var _hidden: Array[Node3D] = []

## Attach to a MangaPitch dictionary; `overlay` is a full-screen Control for
## the 2D effects (speed lines, impact frames, shout text).
func setup(pitch: Dictionary, overlay: Control, text_language: String) -> void:
	_pitch = pitch
	language = text_language
	_settings = MangaPitch.settings()
	director = MatchDirector.new()
	director.name = "Director"
	director.attach_camera(pitch.get("camera"))
	director.character_scale = float(_settings.get("director_character_scale", 1.44))
	add_child(director)
	vfx = VfxLibrary.new(overlay, pitch.get("world"))
	vfx.effect_scale = float(_settings.get("vfx_scale", 1.0))
	add_child(vfx)
	technique_player = TechniquePlayer.new()
	technique_player.setup(director, vfx, _play_sound, language)
	add_child(technique_player)
	technique_player.technique_finished.connect(_on_technique_finished)
	director.cinematic_finished.connect(_on_cinematic_finished)

## True while a technique is on screen.
func is_playing() -> bool:
	return _playing != null

## Kind groups to try for `state` ("open" = our ball, "close" = theirs) and `role`.
static func kinds_for(state: String, role: String) -> Array:
	if role == "GK":
		return KEEPER_ATTACK_KINDS if state == "open" else KEEPER_DEFEND_KINDS
	return ATTACK_KINDS if state == "open" else DEFEND_KINDS

## The technique `player` performs in this situation, or null when the role
## has none unlocked at all. Tries each kind group of kinds_for in order.
static func choose(catalog: GameCatalog, player: PlayerData, role: String, stars: int, state: String) -> TechniqueData:
	for group: Variant in kinds_for(state, role):
		var kinds: Array[String] = []
		for kind: Variant in group:
			kinds.append(String(kind))
		var technique := TechniqueSelector.pick(catalog, player, role, stars, kinds)
		if technique != null:
			return technique
	return TechniqueSelector.pick(catalog, player, role, stars, [])

## The dribble the child does before a goal or after winning the ball fast
## (web game pickSkill): keepers only use over and cruyff; a fast answer
## allows all six, otherwise the three simple ones. Moves not yet done this
## match come first. Returns a technique id from TrophyBook.SKILL_IDS.
static func pick_skill(role: String, fast: bool, done: Array) -> String:
	var pool: Array[String] = []
	if role == "GK":
		pool = ["over", "cruyff"]
	elif fast:
		pool = TrophyBook.SKILL_IDS.duplicate()
	else:
		pool = ["over", "cruyff", "elastico"]
	var fresh := pool.filter(func(id: String) -> bool: return not done.has(id))
	var choices: Array = fresh if not fresh.is_empty() else pool
	return String(choices[randi() % choices.size()])

## True when `technique` ends with the ball in the opponents' net.
static func scores(technique: TechniqueData) -> bool:
	return technique != null and SCORING_KINDS.has(technique.kind)

## Stage `technique` by `actor` (the child's player). Returns false when
## something is already playing or the input is missing.
func play(technique: TechniqueData, actor: PlayerCharacter) -> bool:
	if is_playing() or technique == null or not is_instance_valid(actor):
		return false
	var ball: Node3D = _pitch.get("ball")
	var stadium := _pitch.get("stadium") as MangaStadium
	_playing = technique
	_goal = scores(technique)
	_ball_busy = true
	_cinematic_busy = not technique.camera.is_empty()
	played.append(technique.id)
	if stadium != null:
		stadium.set_excitement(1.0)
	var target := _target_for(technique, actor)
	actor.face_towards(target if technique.kind != "save" and technique.kind != "interception" and technique.kind != "block" else ball.global_position)
	_hide_players_near(actor)
	technique_player.play(technique, actor, ball)
	var duration := technique.cinematic_seconds()
	var contact := duration * actor.rig.contact_fraction(technique.animation)
	var flight := ball.create_tween()
	match technique.kind:
		"save", "interception", "block":
			# The ball comes at the player, who stops it on the contact frame.
			flight.tween_property(ball, "global_position", actor.rig.anchor_position("chest"), maxf(contact, 0.1)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		"dribble":
			# The ball stays at the player's feet through the move.
			flight.tween_property(ball, "global_position", actor.rig.anchor_position("ball_carry"), maxf(contact, 0.1)).set_trans(Tween.TRANS_SINE)
		_:
			flight.tween_property(ball, "global_position", actor.rig.anchor_position("ball_carry"), maxf(contact * 0.6, 0.05))
			flight.tween_interval(maxf(contact * 0.4, 0.0))
			flight.tween_callback(_play_audio.bind("play_ball"))
			var start := actor.rig.anchor_position("ball_carry")
			var lift := 3.0 if technique.kind == "curve_shot" or technique.kind == "pass" else 1.2
			flight.tween_method(_fly.bind(ball, start, target, lift), 0.0, 1.0, float(_settings.get("technique_flight_seconds", 0.7))).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	flight.tween_callback(_on_ball_arrived)
	return true

## True when the technique shouts its own name on screen (VFX "shout_text").
static func shouts_its_name(technique: TechniqueData) -> bool:
	for effect: Dictionary in technique.vfx:
		if String(effect.get("id", "")) == "shout_text":
			return true
	return false

## Hide every other player close to `actor`: the close-up shots put the
## camera within a few metres of the actor, where a team mate would fill
## the screen. Opponents in the shot's line stay out too; the keeper of the
## goal being attacked is far enough to stay visible.
func _hide_players_near(actor: PlayerCharacter) -> void:
	var radius := float(_settings.get("cinematic_clear_radius", 6.0))
	for key: String in ["team_players", "opponents"]:
		for node: Variant in _pitch.get(key, []):
			var other := node as Node3D
			if not is_instance_valid(other) or other == actor or not other.visible:
				continue
			if other.global_position.distance_to(actor.global_position) < radius:
				other.visible = false
				_hidden.append(other)

func _target_for(technique: TechniqueData, actor: PlayerCharacter) -> Vector3:
	var stadium := _pitch.get("stadium") as MangaStadium
	var ball: Node3D = _pitch.get("ball")
	match technique.kind:
		"shot", "curve_shot", "header":
			if stadium != null:
				return stadium.goal_target(0.7 if randf() < 0.5 else -0.7, 0.8)
			return Vector3(0.0, 2.0, -43.0)
		"pass":
			return _forward_mate(actor)
		_:
			return ball.global_position

## The team mate furthest up the pitch in front of `actor`, at its feet.
func _forward_mate(actor: PlayerCharacter) -> Vector3:
	var best: PlayerCharacter
	for node: Variant in _pitch.get("team_players", []):
		var mate := node as PlayerCharacter
		if not is_instance_valid(mate) or mate == actor:
			continue
		if best == null or mate.global_position.z < best.global_position.z:
			best = mate
	if best == null:
		return actor.global_position + Vector3(0.0, 0.0, -15.0)
	return best.rig.anchor_position("ball_carry")

func _fly(progress: float, ball: Node3D, from: Vector3, to: Vector3, lift: float) -> void:
	var position := from.lerp(to, progress)
	position.y += sin(progress * PI) * lift
	ball.global_position = position

func _on_ball_arrived() -> void:
	_ball_busy = false
	if _goal:
		_play_audio("play_goal")
		vfx.play("shout_text", {"text": Localization.text("technique_goal", language)})
		director.shake(0.25, 0.35)
	_check_done()

func _on_technique_finished(_id: String) -> void:
	_check_done()

func _on_cinematic_finished(_id: String) -> void:
	_cinematic_busy = false
	# Hand the camera back to the screen (FOLLOW with no target does nothing).
	director.mode = MatchDirector.Mode.FOLLOW
	_check_done()

func _check_done() -> void:
	if _playing == null or _ball_busy or _cinematic_busy or technique_player.is_playing():
		return
	var id := _playing.id
	_playing = null
	for node in _hidden:
		if is_instance_valid(node):
			node.visible = true
	_hidden.clear()
	var stadium := _pitch.get("stadium") as MangaStadium
	if stadium != null:
		stadium.set_excitement(float(_settings.get("crowd_excitement", 0.25)))
	finished.emit(id, _goal)

func _play_sound(sfx: Dictionary) -> void:
	_play_audio("play_technique", sfx)

func _play_audio(method: String, argument: Variant = null) -> void:
	var audio := get_node_or_null("/root/MatchAudio")
	if audio == null:
		return
	if argument == null:
		audio.call(method)
	else:
		audio.call(method, argument)
