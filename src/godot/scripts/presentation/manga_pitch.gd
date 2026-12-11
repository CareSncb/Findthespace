extends RefCounted
class_name MangaPitch
## The real match pitch in the manga style: MangaStadium at the tactical
## scale of TacticalRules, MangaRig players from the named teams (the child's
## avatar in its chosen position) and the cel-shaded ball.
##
## build() returns the same dictionary as the old primitive pitch
## ("world", "camera", "ball", "player", "team_players", "opponents",
## "viewport") plus "stadium", "home", "away" and "catalog", so every match
## screen keeps its rules and touch handling. Players are PlayerCharacter
## nodes with track_motion on: screens move them with tweens and they run,
## turn and stop by themselves; actions go through react().

const BALL_SHADER: Shader = preload("res://src/godot/shaders/ball.gdshader")
const OUTLINE_SHADER: Shader = preload("res://src/godot/shaders/toon_outline.gdshader")
const MARKER_NAME: String = "ControlledMarker"

static var _catalog: GameCatalog

## The shared catalog (teams, techniques, tuning), loaded once.
static func catalog() -> GameCatalog:
	if _catalog == null:
		_catalog = GameCatalog.load_default()
	return _catalog

## Tuning of this pitch (tuning.json "match_pitch").
static func settings() -> Dictionary:
	return catalog().tuning.get("match_pitch", {})

## The full-screen view of the pitch on `parent`: a SubViewport rendered at
## the screen's real pixel size (not its 390×844 layout size, which an iPhone
## would enlarge 2-3 times and blur), shown through a TextureRect. The quality
## is data-driven (tuning "match_pitch": render_scale, max_render_height).
## Returns the SubViewport to build the pitch in.
static func create_view(parent: Control) -> SubViewport:
	var view := TextureRect.new()
	view.name = "PitchView"
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	parent.add_child(view)
	var viewport := SubViewport.new()
	viewport.name = "PitchViewport"
	viewport.size = Vector2i(390, 844)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.add_child(viewport)
	view.texture = viewport.get_texture()
	var fit := func() -> void:
		if is_instance_valid(view) and is_instance_valid(viewport):
			viewport.size = render_size(view.size, view.get_global_transform_with_canvas().get_scale() * view.get_viewport().get_final_transform().get_scale())
	view.resized.connect(fit)
	fit.call_deferred()
	return viewport

## Pixel size of the 3D image for a view of `layout_size` drawn at
## `pixel_scale` device pixels per layout unit.
static func render_size(layout_size: Vector2, pixel_scale: Vector2) -> Vector2i:
	var tuning := settings()
	var pixels := layout_size * pixel_scale.abs() * float(tuning.get("render_scale", 1.0))
	var cap := float(tuning.get("max_render_height", 1800))
	if pixels.y > cap:
		pixels *= cap / pixels.y
	return Vector2i(maxi(int(round(pixels.x)), 2), maxi(int(round(pixels.y)), 2))

## Build the pitch inside `viewport` for `session`; `scenario` may give
## custom player points ("players_us", "players_them"), "team_size",
## "position_id" and "ball" like the tactical scenarios.
static func build(viewport: SubViewport, session: SessionData, scenario: Dictionary) -> Dictionary:
	var world := Node3D.new()
	world.name = "MangaPitch"
	viewport.add_child(world)
	viewport.msaa_3d = Viewport.MSAA_2X
	_add_environment(world)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 62.0, 82.0)
	camera.fov = 68.0
	world.add_child(camera)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.make_current()
	# The child's team wears the shirt chosen in the profile (unlocked with
	# stars); the rivals take turns, one per match played, and switch to their
	# away kit when the colours clash.
	var home := catalog().home_team().with_kit_variant(session.kit_style)
	var away := catalog().rival_team(session.matches_played).against(home)
	var stadium := MangaStadium.new()
	stadium.name = "Stadium"
	world.add_child(stadium)
	stadium.build(home.kit.get("main", Color.RED), away.kit.get("main", Color.BLUE), MangaStadium.LAYOUT_MATCH)
	stadium.set_excitement(float(settings().get("crowd_excitement", 0.25)))
	var players := _add_players(world, session, scenario, home, away)
	var ball := create_ball(world, TacticalRules.field_to_world(_point(scenario, "ball"), ball_radius()))
	var pitch := {
		"world": world, "camera": camera, "ball": ball, "viewport": viewport,
		"player": players["controlled"], "team_players": players["team"], "opponents": players["opponents"],
		"stadium": stadium, "home": home, "away": away, "catalog": catalog()
	}
	face_ball(pitch)
	return pitch

## Radius of the ball in world units (bigger than life so it reads from the stands camera).
static func ball_radius() -> float:
	return float(settings().get("ball_radius", 0.34))

## The cel-shaded ball (a holder node; its mesh child spins).
static func create_ball(parent: Node3D, location: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Ball"
	var radius := ball_radius()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = sphere
	var material := ShaderMaterial.new()
	material.shader = BALL_SHADER
	var ink := ShaderMaterial.new()
	ink.shader = OUTLINE_SHADER
	material.next_pass = ink
	mesh.material_override = material
	holder.add_child(mesh)
	holder.position = location
	parent.add_child(holder)
	return holder

## Turn every player who is standing still towards the ball.
static func face_ball(pitch: Dictionary) -> void:
	var ball: Node3D = pitch.get("ball")
	if not is_instance_valid(ball):
		return
	for key: String in ["team_players", "opponents"]:
		for node: Variant in pitch.get(key, []):
			var character := node as PlayerCharacter
			if is_instance_valid(character) and character.move_velocity.length() < 0.05 and character.is_inside_tree():
				character.face_towards(ball.global_position)

## Play a one-shot action on a pitch player, if it is a PlayerCharacter.
## Returns the action's duration (0 when refused or not a character).
static func react(node: Node3D, action: PlayerCharacter.State, expression: String = "") -> float:
	var character := node as PlayerCharacter
	if not is_instance_valid(character):
		return 0.0
	return character.perform(action, 0.0, expression)

static func _add_environment(world: Node3D) -> void:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#3d8fe0")
	sky_material.sky_horizon_color = Color("#bfe6ff")
	# The match camera looks down over the stands: below the horizon is the
	# dark stadium bowl, which also keeps the HUD readable.
	sky_material.ground_horizon_color = Color("#1c2c4a")
	sky_material.ground_bottom_color = Color("#0b1424")
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.76)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = env
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 2.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = float(settings().get("shadow_distance", 150.0))
	world.add_child(sun)

static func _add_players(world: Node3D, session: SessionData, scenario: Dictionary, home: TeamData, away: TeamData) -> Dictionary:
	var team_size := int(scenario.get("team_size", session.team_size))
	var positions: Array = ScenarioData.positions_for(team_size)
	# Resolved like the HUD (ScenarioData.position_for): an unknown id falls back
	# to the first position, so there is always a controlled player.
	var selected_position := String(ScenarioData.position_for(team_size, String(scenario.get("position_id", session.position_id))).get("id", ""))
	var tuning := catalog().tuning
	var avatar := AvatarStats.create_avatar(session, tuning)
	var our_lineup := home.lineup(team_size, positions, catalog().lineup_map, avatar, selected_position)
	var their_lineup := away.lineup(team_size, positions, catalog().lineup_map)
	var arranged := TacticalRules.arrange_players(positions, scenario, selected_position)
	var controlled: PlayerCharacter
	var team_players: Array[Node3D] = []
	var opponents: Array[Node3D] = []
	for index in range(positions.size()):
		var position: Dictionary = positions[index]
		var team_point: Vector2 = arranged["us"][index]
		var opponent_point: Vector2 = arranged["them"][index]
		var selected := String(position.get("id", "")) == selected_position
		var ours := spawn(world, our_lineup[index] if index < our_lineup.size() else null, home, TacticalRules.field_to_world(team_point, 0.0))
		ours.name = "Home_%s" % String(position.get("id", str(index)))
		team_players.append(ours)
		if selected:
			controlled = ours
			_add_marker(ours)
		var theirs := spawn(world, their_lineup[index] if index < their_lineup.size() else null, away, TacticalRules.field_to_world(opponent_point, 0.0))
		theirs.name = "Away_%s" % String(position.get("id", str(index)))
		opponents.append(theirs)
	return {"controlled": controlled, "team": team_players, "opponents": opponents}

## One manga player standing at `at`, sized for the tactical pitch.
static func spawn(world: Node3D, player: PlayerData, team: TeamData, at: Vector3) -> PlayerCharacter:
	var character := PlayerCharacter.new()
	character.auto_move = false
	character.track_motion = true
	world.add_child(character)
	character.global_position = at
	var rig := MangaRig.new()
	var pitch_settings := settings()
	character.setup(player, team, catalog().tuning, rig, float(pitch_settings.get("base_speed", 8.0)))
	rig.scale = Vector3.ONE * float(pitch_settings.get("character_scale", 1.75))
	character.teleport_speed = float(pitch_settings.get("base_speed", 8.0)) * 6.0
	return character

## Yellow ring under the child's own player (does not turn with them).
static func _add_marker(character: PlayerCharacter) -> void:
	var ring := MeshInstance3D.new()
	ring.name = MARKER_NAME
	var torus := TorusMesh.new()
	var radius := float(settings().get("marker_radius", 1.15))
	torus.inner_radius = radius * 0.78
	torus.outer_radius = radius
	torus.rings = 32
	torus.ring_segments = 6
	ring.mesh = torus
	ring.scale = Vector3(1.0, 0.08, 1.0)
	ring.position.y = 0.06
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(String(settings().get("marker_color", "#ffd23f")))
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	character.add_child(ring)

static func _point(scenario: Dictionary, key: String) -> Vector2:
	var value: Variant = scenario.get(key, [50.0, 70.0])
	if value is Vector2:
		return value
	if value is Array and value.size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return Vector2(50.0, 70.0)
