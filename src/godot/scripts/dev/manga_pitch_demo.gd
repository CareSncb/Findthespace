extends Control
class_name MangaPitchDemo
## Step 3 art-direction test pitch (portrait, 390 x 844).
##
## Real systems, nothing faked: MangaRig characters driven by PlayerCharacter,
## the SpiritGauge filled by "good decision" taps (in the game they come from
## placement answers), TechniqueSelector/TechniquePlayer for the special
## techniques with MatchDirector camera shots, VfxLibrary effects and the
## synthesised MatchAudio cues. Every button plays a real move.

const LANGUAGES: Array[String] = ["fr", "nl"]
const TEXT: Dictionary = {
	"good": {"fr": "Bonne place !", "nl": "Goede plek!"},
	"bad": {"fr": "Mauvaise place", "nl": "Slechte plek"},
	"run": {"fr": "Courir", "nl": "Lopen"},
	"stop": {"fr": "Stop", "nl": "Stop"},
	"pass": {"fr": "Passe", "nl": "Pass"},
	"shot": {"fr": "Tir", "nl": "Schot"},
	"header": {"fr": "Tête", "nl": "Kopbal"},
	"tackle": {"fr": "Tacle", "nl": "Tackle"},
	"control": {"fr": "Contrôle", "nl": "Controle"},
	"celebrate": {"fr": "Fête", "nl": "Feest"},
	"dejected": {"fr": "Déçu", "nl": "Ontgoocheld"},
	"spirit": {"fr": "Esprit", "nl": "Spirit"},
	"goal": {"fr": "BUT !", "nl": "GOAL!"},
	"saved": {"fr": "Arrêt !", "nl": "Redding!"},
	"locked": {"fr": "Remplis la jauge", "nl": "Vul de meter"}
}

var catalog: GameCatalog
var tuning: Dictionary
var language: String = "fr"
var spirit: SpiritGauge
var stadium: MangaStadium
var director: MatchDirector
var vfx: VfxLibrary
var technique_player: TechniquePlayer
var camera: Camera3D
var world: Node3D
var ball: Node3D
var striker: PlayerCharacter
var mate: PlayerCharacter
var defender: PlayerCharacter
var keeper: PlayerCharacter
var techniques: Array[TechniqueData] = []
var technique_index: int = 0

var _viewport: SubViewport
var _overlay: Control
var _gauge: ProgressBar
var _gauge_label: Label
var _technique_button: Button
var _technique_label: Label
var _buttons: Dictionary = {}
var _running: bool = false
var _run_direction: float = -1.0
## Who carries the ball (null while it flies).
var _carrier: PlayerCharacter
var _flight: Dictionary = {}
var _timers: Array[Dictionary] = []
var _ball_spin: float = 0.0

func _ready() -> void:
	catalog = GameCatalog.load_default()
	tuning = catalog.tuning
	spirit = SpiritGauge.new(tuning.get("spirit", {}))
	for technique in catalog.techniques:
		techniques.append(technique)
	_build_view()
	_build_world()
	_build_ui()
	_refresh_texts()
	_give_ball(striker)

# --- Scene ---------------------------------------------------------------------

func _build_view() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(_viewport)
	world = Node3D.new()
	_viewport.add_child(world)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)

func _build_world() -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#3d8fe0")
	sky_material.sky_horizon_color = Color("#bfe6ff")
	sky_material.ground_horizon_color = Color("#bfe6ff")
	sky_material.ground_bottom_color = Color("#4b8a3a")
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.76)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = env
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 2.5
	sun.directional_shadow_max_distance = 60.0
	world.add_child(sun)
	stadium = MangaStadium.new()
	world.add_child(stadium)
	var home := catalog.home_team()
	var away := catalog.rival_team()
	stadium.build(home.kit.get("main", Color.RED), away.kit.get("main", Color.BLUE))
	striker = _spawn(home, "st", Vector3(0.0, 0.0, 2.0))
	mate = _spawn(home, "lw", Vector3(-11.0, 0.0, -6.0))
	defender = _spawn(away, "rcb", Vector3(3.5, 0.0, -7.0))
	keeper = _spawn(away, "gk", Vector3(0.0, 0.0, stadium.goal_line_z + 0.8))
	striker.face_towards(stadium.goal_center)
	mate.face_towards(striker.global_position)
	defender.face_towards(striker.global_position)
	keeper.face_towards(striker.global_position)
	ball = _make_ball()
	world.add_child(ball)
	camera = Camera3D.new()
	camera.fov = 52.0
	world.add_child(camera)
	camera.current = true
	director = MatchDirector.new()
	director.attach_camera(camera)
	director.follow_offset = Vector3(0.0, 6.0, 7.0)
	director.follow_look_offset = Vector3(0.0, 0.0, -5.0)
	director.character_scale = 0.72
	add_child(director)
	camera.global_position = striker.global_position + director.follow_offset
	camera.look_at(striker.global_position + director.follow_look_offset, Vector3.UP)
	director.follow(striker)
	vfx = VfxLibrary.new(_overlay, world)
	vfx.effect_scale = 0.5
	add_child(vfx)
	technique_player = TechniquePlayer.new()
	technique_player.setup(director, vfx, _play_technique_sound, language)
	add_child(technique_player)
	technique_player.technique_finished.connect(_on_technique_finished)
	director.cinematic_finished.connect(func(_id: String) -> void: stadium.set_excitement(0.3))

func _spawn(team: TeamData, slot: String, at: Vector3) -> PlayerCharacter:
	var character := PlayerCharacter.new()
	world.add_child(character)
	character.global_position = at
	var rig := MangaRig.new()
	character.setup(team.player_in_slot(slot), team, tuning, rig, 5.5)
	return character

func _make_ball() -> Node3D:
	var holder := Node3D.new()
	holder.name = "Ball"
	var sphere := SphereMesh.new()
	sphere.radius = 0.11
	sphere.height = 0.22
	sphere.radial_segments = 24
	sphere.rings = 12
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = sphere
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/godot/shaders/ball.gdshader")
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://src/godot/shaders/toon_outline.gdshader")
	ink.set_shader_parameter("outline_width", 0.006)
	material.next_pass = ink
	mesh.material_override = material
	holder.add_child(mesh)
	return holder

# --- Interface -----------------------------------------------------------------

func _build_ui() -> void:
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 14
	top.offset_right = -14
	top.offset_top = 14
	add_child(top)
	var row := HBoxContainer.new()
	top.add_child(row)
	_gauge_label = _label("", 18)
	row.add_child(_gauge_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var language_button := _button("FR / NL", func() -> void:
		language = LANGUAGES[(LANGUAGES.find(language) + 1) % LANGUAGES.size()]
		technique_player.language = language
		_refresh_texts())
	language_button.custom_minimum_size = Vector2(90, 40)
	row.add_child(language_button)
	_gauge = ProgressBar.new()
	_gauge.max_value = 1.0
	_gauge.step = 0.001
	_gauge.show_percentage = false
	_gauge.custom_minimum_size = Vector2(0, 18)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#ffcf3f")
	fill.set_corner_radius_all(9)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.08, 0.1, 0.18, 0.75)
	back.set_corner_radius_all(9)
	back.border_color = Color.WHITE
	back.set_border_width_all(2)
	_gauge.add_theme_stylebox_override("fill", fill)
	_gauge.add_theme_stylebox_override("background", back)
	top.add_child(_gauge)
	spirit.changed.connect(func(_value: int) -> void: _refresh_gauge())

	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 10
	bottom.offset_right = -10
	bottom.offset_bottom = -14
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.add_theme_constant_override("separation", 8)
	add_child(bottom)
	var picker := HBoxContainer.new()
	bottom.add_child(picker)
	picker.add_child(_button("◀", func() -> void: _cycle_technique(-1)))
	_technique_button = _button("", _play_selected_technique)
	_technique_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_technique_button.custom_minimum_size = Vector2(0, 58)
	_technique_button.add_theme_font_size_override("font_size", 20)
	picker.add_child(_technique_button)
	picker.add_child(_button("▶", func() -> void: _cycle_technique(1)))
	_technique_label = _label("", 14)
	_technique_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(_technique_label)
	var decisions := HBoxContainer.new()
	bottom.add_child(decisions)
	for key: String in ["good", "bad"]:
		var decision := _button("", func() -> void: _decision(key == "good"))
		decision.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		decision.custom_minimum_size = Vector2(0, 46)
		decisions.add_child(decision)
		_buttons[key] = decision
	var grid := GridContainer.new()
	grid.columns = 4
	bottom.add_child(grid)
	var actions: Dictionary = {
		"run": _toggle_run, "pass": _pass, "shot": _shot, "header": _header,
		"tackle": _tackle, "control": func() -> void: striker.perform(PlayerCharacter.State.CONTROL),
		"celebrate": func() -> void: striker.perform(PlayerCharacter.State.CELEBRATE),
		"dejected": func() -> void: striker.perform(PlayerCharacter.State.DEJECTED)
	}
	for key: String in actions:
		var action_button := _button("", actions[key])
		action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_button.custom_minimum_size = Vector2(0, 44)
		grid.add_child(action_button)
		_buttons[key] = action_button

func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.12))
	label.add_theme_constant_override("outline_size", 6)
	return label

func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(func() -> void:
		_audio("play_tap")
		action.call())
	button.add_theme_font_size_override("font_size", 16)
	return button

func _refresh_texts() -> void:
	for key: String in _buttons:
		var label_key := key
		if key == "run" and _running:
			label_key = "stop"
		(_buttons[key] as Button).text = String(TEXT[label_key][language])
	_refresh_gauge()

func _refresh_gauge() -> void:
	_gauge.value = spirit.ratio()
	_gauge_label.text = "%s %d%%" % [TEXT["spirit"][language], roundi(spirit.ratio() * 100.0)]
	var technique := techniques[technique_index]
	_technique_button.text = "⚡ " + technique.display_name(language)
	_technique_button.disabled = not spirit.is_full() or technique_player.is_playing()
	var who := _actor_for(technique)
	_technique_label.text = "%s — %s" % [who.data.first_name, TEXT["locked"][language]] if not spirit.is_full() else who.data.first_name + " #" + str(who.data.number)

# --- Gameplay ------------------------------------------------------------------

func _decision(correct: bool) -> void:
	spirit.register_decision(correct, 800 if correct else -1)
	if correct:
		_audio("play_correct")
	else:
		_audio("play_miss")
		striker.perform(PlayerCharacter.State.DEJECTED)

func _cycle_technique(step: int) -> void:
	technique_index = posmod(technique_index + step, techniques.size())
	_refresh_gauge()

func _toggle_run() -> void:
	_running = not _running
	if not _running:
		striker.set_move_velocity(Vector3.ZERO)
	_refresh_texts()

func _actor_for(technique: TechniqueData) -> PlayerCharacter:
	match technique.kind:
		"save":
			return keeper
		"interception", "block":
			return defender
	return striker

func _play_selected_technique() -> void:
	var technique := techniques[technique_index]
	if not spirit.is_full() or technique_player.is_playing():
		return
	_running = false
	for character in [striker, mate, defender, keeper]:
		character.set_move_velocity(Vector3.ZERO)
	_reset_positions()
	var actor := _actor_for(technique)
	spirit.consume()
	stadium.set_excitement(1.0)
	var duration := technique.cinematic_seconds()
	var clip := technique.animation
	var contact := duration * actor.rig.contact_fraction(clip)
	match technique.kind:
		"shot", "curve_shot", "dribble", "pass", "header":
			_give_ball(striker)
			striker.face_towards(stadium.goal_center if technique.kind != "pass" else mate.global_position)
		"save":
			# The striker shoots first; the keeper's technique stops it.
			_give_ball(striker)
			striker.face_towards(stadium.goal_center)
			striker.perform(PlayerCharacter.State.SHOT)
			_kick(stadium.goal_target(0.0, 0.5), 0.15, contact + 0.05, 0.6)
		"interception", "block":
			_give_ball(striker)
			striker.face_towards(defender.global_position)
			striker.perform(PlayerCharacter.State.PASS)
			_kick(defender.rig.anchor_position("chest"), 0.1, contact, 0.3)
	technique_player.play(technique, actor, ball)
	match technique.kind:
		"shot", "curve_shot", "header":
			var corner := stadium.goal_target(0.8, 0.85)
			_kick(corner, contact, 0.55, 0.8 if technique.kind == "curve_shot" else 0.4, true)
			_after(contact + 0.2, func() -> void: keeper.perform(PlayerCharacter.State.SAVE))
		"pass":
			_kick(mate.rig.anchor_position("ball_carry"), contact, 0.6, 0.8)
			_after(contact + 0.6, func() -> void:
				mate.perform(PlayerCharacter.State.CONTROL)
				_give_ball(mate))
		"save":
			_after(contact + 0.05, func() -> void: _hold_ball(keeper))
		"interception", "block":
			_after(contact, func() -> void: _give_ball(defender))
		"dribble":
			_give_ball(striker)
	_refresh_gauge()

func _on_technique_finished(_id: String) -> void:
	_refresh_gauge()

func _pass() -> void:
	if _carrier != striker:
		_give_ball(striker)
	striker.face_towards(mate.global_position)
	var duration := striker.perform(PlayerCharacter.State.PASS)
	var contact := duration * striker.rig.contact_fraction("pass")
	_kick(mate.rig.anchor_position("ball_carry"), contact, 0.9, 0.2)
	_after(contact + 0.9, func() -> void:
		mate.perform(PlayerCharacter.State.CONTROL)
		_give_ball(mate)
		_after(0.8, func() -> void:
			mate.face_towards(striker.global_position)
			var back := mate.perform(PlayerCharacter.State.PASS)
			_kick(striker.rig.anchor_position("ball_carry"), back * mate.rig.contact_fraction("pass"), 0.9, 0.2)
			_after(back * mate.rig.contact_fraction("pass") + 0.9, func() -> void: _give_ball(striker))))

func _shot() -> void:
	if _carrier != striker:
		_give_ball(striker)
	striker.face_towards(stadium.goal_center)
	var duration := striker.perform(PlayerCharacter.State.SHOT)
	var contact := duration * striker.rig.contact_fraction("shot")
	var target := stadium.goal_target(-0.4, 0.4)
	_kick(target, contact, 0.7, 0.5)
	_after(contact + 0.25, func() -> void:
		keeper.face_towards(target)
		keeper.perform(PlayerCharacter.State.SAVE))
	_after(contact + 0.7, func() -> void:
		_hold_ball(keeper)
		_announce(TEXT["saved"][language])
		_after(1.4, _reset_ball))

func _header() -> void:
	# The winger crosses, the striker heads it in.
	_give_ball(mate)
	mate.face_towards(striker.global_position)
	var duration := mate.perform(PlayerCharacter.State.PASS)
	var contact := duration * mate.rig.contact_fraction("pass")
	var head := striker.rig.anchor_position("head")
	_kick(head, contact, 1.1, 2.5)
	var header_duration := float((tuning["animation"]["durations"] as Dictionary).get("header", 0.55))
	var header_contact := header_duration * striker.rig.contact_fraction("header")
	_after(contact + 1.1 - header_contact, func() -> void:
		striker.face_towards(stadium.goal_center)
		striker.perform(PlayerCharacter.State.HEADER))
	_after(contact + 1.1, func() -> void: _kick(stadium.goal_target(0.6, 0.3), 0.0, 0.5, 0.2, true))

func _tackle() -> void:
	_give_ball(striker)
	defender.face_towards(striker.global_position)
	var duration := defender.perform(PlayerCharacter.State.TACKLE)
	_after(duration * defender.rig.contact_fraction("tackle"), func() -> void:
		striker.perform(PlayerCharacter.State.REACT_HIT)
		_give_ball(defender))
	_after(2.0, _reset_ball)

## Fly the ball to `target` after `delay` seconds, lasting `seconds`, with an
## arc `height` metres high. `goal` celebrates when it lands in the net.
func _kick(target: Vector3, delay: float, seconds: float, height: float, goal: bool = false) -> void:
	_after(delay, func() -> void:
		_carrier = null
		_flight = {"from": ball.global_position, "to": target, "elapsed": 0.0, "seconds": seconds, "height": height, "goal": goal}
		_audio("play_ball"))

func _after(seconds: float, action: Callable) -> void:
	_timers.append({"left": seconds, "action": action})

func _give_ball(character: PlayerCharacter) -> void:
	_flight = {}
	_carrier = character

func _hold_ball(character: PlayerCharacter) -> void:
	_flight = {}
	_carrier = null
	ball.global_position = character.rig.anchor_position("chest") + (-character.global_transform.basis.z) * 0.25

func _reset_ball() -> void:
	_reset_positions()
	_give_ball(striker)

func _reset_positions() -> void:
	striker.global_position = Vector3(0.0, 0.0, 2.0)
	striker.face_towards(stadium.goal_center)
	defender.global_position = Vector3(3.5, 0.0, -7.0)
	defender.face_towards(striker.global_position)
	mate.global_position = Vector3(-11.0, 0.0, -6.0)
	mate.face_towards(striker.global_position)
	keeper.global_position = Vector3(0.0, 0.0, stadium.goal_line_z + 0.8)
	keeper.face_towards(striker.global_position)

func _announce(text: String) -> void:
	vfx.play("shout_text", {"text": text})

func _goal_scored() -> void:
	_audio("play_goal")
	stadium.set_excitement(1.0)
	_announce(TEXT["goal"][language])
	keeper.perform(PlayerCharacter.State.DEJECTED)
	_after(0.3, func() -> void: striker.perform(PlayerCharacter.State.CELEBRATE))
	_after(3.0, func() -> void:
		stadium.set_excitement(0.3)
		_reset_ball())

func _play_technique_sound(sfx: Dictionary) -> void:
	_audio("play_technique", sfx)

## Call a MatchAudio autoload method when the autoload is present (it is not
## when the scene runs from a tool script).
func _audio(method: String, argument: Variant = null) -> void:
	var audio := get_node_or_null("/root/MatchAudio")
	if audio == null:
		return
	if argument == null:
		audio.call(method)
	else:
		audio.call(method, argument)

func _process(delta: float) -> void:
	for timer in _timers.duplicate():
		timer["left"] = float(timer["left"]) - delta
		if float(timer["left"]) <= 0.0:
			_timers.erase(timer)
			(timer["action"] as Callable).call()
	if _running and not striker.is_busy() and not technique_player.is_playing():
		if striker.global_position.z < -9.0:
			_run_direction = 1.0
		elif striker.global_position.z > 4.0:
			_run_direction = -1.0
		striker.set_move_velocity(Vector3(0.6 * _run_direction, 0.0, 4.6 * _run_direction))
	_update_ball(delta)

func _update_ball(delta: float) -> void:
	if not _flight.is_empty():
		_flight["elapsed"] = float(_flight["elapsed"]) + delta
		var t := clampf(float(_flight["elapsed"]) / float(_flight["seconds"]), 0.0, 1.0)
		var from: Vector3 = _flight["from"]
		var to: Vector3 = _flight["to"]
		var position := from.lerp(to, t)
		position.y += sin(PI * t) * float(_flight["height"])
		ball.global_position = position
		_ball_spin += delta * 20.0
		if t >= 1.0:
			var was_goal := bool(_flight["goal"])
			_flight = {}
			if was_goal:
				ball.global_position = to
				_goal_scored()
	elif _carrier != null:
		var spot := _carrier.rig.anchor_position("ball_carry")
		ball.global_position = ball.global_position.lerp(Vector3(spot.x, 0.11, spot.z), clampf(delta * 18.0, 0.0, 1.0))
		_ball_spin += _carrier.move_velocity.length() * delta / 0.11
	var mesh := ball.get_node("Mesh") as Node3D
	mesh.rotation = Vector3(_ball_spin, _ball_spin * 0.3, 0.0)
