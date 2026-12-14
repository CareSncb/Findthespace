extends RefCounted
class_name TacticalRules

## Field (100 x 140) to world: the goal lines y = 0 and y = 140 sit on the
## stadium's goal lines (MangaStadium.LAYOUT_MATCH half_length 43) and
## x = 0..100 spans its touchlines (half_width 29.5), so the web game's
## spots near a goal are near the 3D goal too.
const SCALE_X: float = 0.59
const SCALE_Z: float = 86.0 / 140.0
const CENTRE_Y: float = 70.0
const FIELD_WIDTH: float = 60.0
const FIELD_LENGTH: float = 88.0

## Build the shared 3D pitch and return the nodes needed for framing and touch input.
## The match uses the manga stadium and players (MangaPitch); the low-poly
## pitch below stays available as build_primitive_pitch for tooling.
static func build_pitch(viewport: SubViewport, session: SessionData, scenario: Dictionary) -> Dictionary:
	return MangaPitch.build(viewport, session, scenario)

## The original low-poly pitch with capsule players.
static func build_primitive_pitch(viewport: SubViewport, session: SessionData, scenario: Dictionary) -> Dictionary:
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
	camera.fov = 68.0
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
	_add_stands(world)
	_add_field(world)
	var player_setup := _add_players(world, session, scenario)
	var ball := create_ball(world, field_to_world(_scenario_point(scenario, "ball"), 0.65))
	return {"world": world, "camera": camera, "ball": ball, "player": player_setup["controlled"], "team_players": player_setup["team"], "opponents": player_setup["opponents"], "viewport": viewport}

## Update the ball to show the current situation without rebuilding the pitch.
static func set_scenario_ball(pitch: Dictionary, scenario: Dictionary, travel_seconds: float = 0.0) -> void:
	var ball: Node3D = pitch.get("ball")
	if is_instance_valid(ball):
		var destination := field_to_world(_scenario_point(scenario, "ball"), _ball_height(pitch))
		if travel_seconds > 0.0:
			MatchAudio.play_ball()
			ball.create_tween().tween_callback(MangaPitch.face_ball.bind(pitch)).set_delay(travel_seconds)
			var pass_tween := ball.create_tween().set_parallel(true)
			pass_tween.tween_property(ball, "position", destination, travel_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			pass_tween.tween_property(ball, "rotation", ball.rotation + Vector3(TAU, 0.0, TAU), travel_seconds).set_trans(Tween.TRANS_LINEAR)
		else:
			ball.position = destination
			MangaPitch.face_ball(pitch)

## Resting height of the ball's centre on this pitch.
static func _ball_height(pitch: Dictionary) -> float:
	return MangaPitch.ball_radius() if pitch.has("stadium") else 0.65

static func set_scenario_players(pitch: Dictionary, session: SessionData, scenario: Dictionary) -> void:
	var team_players: Array = pitch.get("team_players", [])
	var opponents: Array = pitch.get("opponents", [])
	var scenario_team_size := int(scenario.get("team_size", session.team_size))
	var positions: Array = ScenarioData.positions_for(scenario_team_size)
	var arranged := arrange_players(positions, scenario, String(scenario.get("position_id", session.position_id)))
	if scenario.has("web"):
		# Composed like the web game (ScenarioData.prepared): use it as it is.
		var web: Dictionary = scenario["web"]
		arranged = {"us": web["us"], "them": web["them"], "carrier": web["carrier"], "carrier_team": "us" if web["is_open"] else "them"}
	var us: Array = arranged["us"]
	var them: Array = arranged["them"]
	for index in range(positions.size()):
		if index < team_players.size() and is_instance_valid(team_players[index]):
			(team_players[index] as Node3D).position = field_to_world(us[index], 0.0)
		if index < opponents.size() and is_instance_valid(opponents[index]):
			(opponents[index] as Node3D).position = field_to_world(them[index], 0.0)
	# pitch["carrier"]: the player with the ball at their feet (null if none).
	var carrier_index := int(arranged.get("carrier", -1))
	var carrier_team: Array = team_players if String(arranged.get("carrier_team", "us")) == "us" else opponents
	pitch["carrier"] = carrier_team[carrier_index] if carrier_index >= 0 and carrier_index < carrier_team.size() and is_instance_valid(carrier_team[carrier_index]) else null

## Where every player stands for `scenario` (field coordinates), as
## {"us": Array[Vector2], "them": Array[Vector2]} in the order of `positions`.
## Rules ported from the web game: custom points first (players_us /
## players_them), then each "forced_opponents" point takes the nearest field
## opponent and each "mates" point the nearest free team mate; when the other
## team has the ball and the moment is not "press", the team mate nearest the
## ball (within presser_reach) steps in front of it, kept presser_clearance
## away from the good spot so the child's answer stays open.
static func arrange_players(positions: Array, scenario: Dictionary, me_id: String) -> Dictionary:
	var custom_team: Variant = scenario.get("players_us", [])
	var custom_opponents: Variant = scenario.get("players_them", [])
	var us: Array[Vector2] = []
	var them: Array[Vector2] = []
	var me := -1
	var keeper := -1
	for index in range(positions.size()):
		var position: Dictionary = positions[index]
		var default_point := Vector2(float(position.get("x", 50.0)), float(position.get("y", 67.0)))
		us.append(_custom_player_point(custom_team, index, default_point))
		them.append(_custom_player_point(custom_opponents, index, Vector2(100.0 - default_point.x, 140.0 - default_point.y)))
		if String(position.get("id", "")) == me_id:
			me = index
		if String(position.get("role", "")) == "GK":
			keeper = index
	var fixed_them: Dictionary = {}
	for point: Vector2 in _points(scenario.get("forced_opponents", [])):
		var nearest := _nearest(them, point, func(index: int) -> bool: return index == keeper or fixed_them.has(index))
		if nearest >= 0:
			them[nearest] = point
			fixed_them[nearest] = true
	var fixed_us: Dictionary = {}
	for point: Vector2 in _points(scenario.get("mates", [])):
		var nearest := _nearest(us, point, func(index: int) -> bool: return index == keeper or index == me or fixed_us.has(index))
		if nearest >= 0:
			us[nearest] = point
			fixed_us[nearest] = true
	if String(scenario.get("state", "")) == "close" and not bool(scenario.get("press", false)):
		var ball := _scenario_point(scenario, "ball")
		var presser := _nearest(us, ball, func(index: int) -> bool: return index == keeper or index == me or fixed_us.has(index))
		var settings := ScenarioData.MATCH_SETTINGS
		if presser >= 0 and us[presser].distance_to(ball) < float(settings.get("presser_reach", 42.0)):
			var spot := Vector2(ball.x + (50.0 - ball.x) * 0.06, clampf(ball.y + 9.0, 10.0, 128.0))
			var target := _scenario_point(scenario, "target")
			var clearance := float(settings.get("presser_clearance", 14.0))
			if spot.distance_to(target) < clearance:
				spot.x = clampf(target.x + (clearance if spot.x >= target.x else -clearance), 6.0, 94.0)
			us[presser] = spot
			fixed_us[presser] = true
	# The ball is never alone: a player of the team that has it stands on it.
	var ours := String(scenario.get("state", "")) == "open"
	var ball_point := _scenario_point(scenario, "ball")
	var carrier := _ball_carrier(us if ours else them, ball_point, keeper, me if ours else -1, fixed_us if ours else fixed_them, ours)
	if carrier >= 0:
		var settings_carrier := ScenarioData.MATCH_SETTINGS
		var carrier_points: Array[Vector2] = us if ours else them
		var fixed_carrier: Dictionary = fixed_us if ours else fixed_them
		if not fixed_carrier.has(carrier):
			# Behind the ball as seen from the goal it attacks (us: towards y = 0).
			var behind := float(settings_carrier.get("carrier_behind", 1.5))
			carrier_points[carrier] = ball_point + Vector2(0.0, behind if ours else -behind)
		fixed_carrier[carrier] = true
		# The child never starts inside the carrier: step aside to a body's width.
		if me >= 0 and not (ours and carrier == me):
			var gap := float(settings_carrier.get("min_player_gap", 4.0))
			var away := us[me] - carrier_points[carrier]
			if away.length() < gap:
				var direction := away.normalized() if away.length() > 0.001 else Vector2.RIGHT
				us[me] = carrier_points[carrier] + direction * gap
	# Bodies never overlap: everyone except the child and the players the
	# situation places on purpose steps aside to keep a minimum gap.
	var everyone: Array[Vector2] = []
	everyone.append_array(us)
	everyone.append_array(them)
	var fixed: Array[int] = []
	if me >= 0:
		fixed.append(me)
	for index: int in fixed_us:
		fixed.append(index)
	for index: int in fixed_them:
		fixed.append(us.size() + index)
	var apart := BallPath.separate(everyone, fixed, float(ScenarioData.MATCH_SETTINGS.get("min_player_gap", 4.0)))
	return {"us": apart.slice(0, us.size()), "them": apart.slice(us.size()),
		"carrier": carrier, "carrier_team": "us" if ours else "them"}

## Index of the player who carries the ball at `ball` in `points` (one team),
## or -1. A player the situation placed on purpose (`fixed`) within
## carrier_reach of the ball carries it; otherwise the nearest free player,
## never the child (`me`) and the keeper only near its own goal.
static func _ball_carrier(points: Array[Vector2], ball: Vector2, keeper: int, me: int, fixed: Dictionary, ours: bool) -> int:
	var reach := float(ScenarioData.MATCH_SETTINGS.get("carrier_reach", 3.0))
	for index: int in fixed:
		if index != me and points[index].distance_to(ball) <= reach:
			return index
	var near_own_goal := ball.y >= 118.0 if ours else ball.y <= 22.0
	return _nearest(points, ball, func(index: int) -> bool:
		return index == me or fixed.has(index) or (index == keeper and not near_own_goal))

static func _points(raw: Variant) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if raw is Array:
		for point: Variant in raw:
			if point is Array and point.size() >= 2:
				result.append(Vector2(float(point[0]), float(point[1])))
	return result

static func _nearest(points: Array[Vector2], to: Vector2, skip: Callable) -> int:
	var best := -1
	var best_distance := INF
	for index in range(points.size()):
		if skip.call(index):
			continue
		var distance := points[index].distance_to(to)
		if distance < best_distance:
			best_distance = distance
			best = index
	return best

static func _custom_player_point(points: Variant, index: int, fallback: Vector2) -> Vector2:
	if points is Array and index < points.size():
		var point: Variant = points[index]
		if point is Array and point.size() >= 2:
			return Vector2(float(point[0]), float(point[1]))
	return fallback

static func create_ball(parent: Node3D, location: Vector3) -> Node3D:
	var ball := Node3D.new()
	ball.position = location
	parent.add_child(ball)
	var core := SphereMesh.new()
	core.radius = 0.8
	core.height = 1.6
	ball.add_child(_mesh_instance(core, Color("#fff4d6")))
	var patch_mesh := SphereMesh.new()
	patch_mesh.radius = 0.20
	patch_mesh.height = 0.40
	var patch_positions: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.73), Vector3(0.0, 0.0, -0.73),
		Vector3(0.73, 0.0, 0.0), Vector3(-0.73, 0.0, 0.0),
		Vector3(0.0, 0.73, 0.0), Vector3(0.0, -0.73, 0.0)
	]
	for patch_position in patch_positions:
		var patch := _mesh_instance(patch_mesh, Color("#25364a"))
		patch.scale = Vector3(0.72, 0.72, 0.72)
		patch.position = patch_position
		ball.add_child(patch)
	return ball

## Convert a 100-by-140 tactical coordinate into the shared pitch's world space.
static func field_to_world(point: Vector2, height: float = 0.18) -> Vector3:
	return Vector3((point.x - 50.0) * SCALE_X, height, (point.y - CENTRE_Y) * SCALE_Z)

## The field coordinate of a world position (inverse of field_to_world).
static func world_to_field(world: Vector3) -> Vector2:
	return Vector2(world.x / SCALE_X + 50.0, world.z / SCALE_Z + CENTRE_Y)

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
	var field_point := world_to_field(world_point)
	if field_point.x < 0.0 or field_point.x > 100.0 or field_point.y < 0.0 or field_point.y > 140.0:
		return {"valid": false}
	return {"valid": true, "point": field_point}

## Classify a touch by its distance from the intended and acceptable positions.
## A composed moment (ScenarioData.prepared) is judged by WebRules.judge,
## which also returns the advice for that exact place ("tip": {fr, nl}).
static func evaluate_position(point: Vector2, scenario: Dictionary, team_size: int) -> Dictionary:
	if scenario.has("web"):
		var judged := WebRules.judge(scenario["web"], {"kind": "tap", "point": point})
		var best: Vector2 = judged["best"]
		return {"result": judged["res"], "target": best, "distance": point.distance_to(best), "tip": judged["tip"]}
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
	var decoys: Array = scenario.get("decoys", [])
	var tips: Array = scenario.get("decoy_tips", [])
	for index in range(decoys.size()):
		var decoy: Variant = decoys[index]
		if decoy is Array and decoy.size() >= 2:
			var option := {"point": Vector2(float(decoy[0]), float(decoy[1])), "correct": false}
			if index < tips.size() and tips[index] is Dictionary and not (tips[index] as Dictionary).is_empty():
				option["tip"] = tips[index]
			options.append(option)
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
		# The live match's yellow zone is only roughly around the spot (web view.hint).
		var hint: Variant = scenario.get("hint")
		if hint is Array and (hint as Array).size() >= 3:
			_draw_field_ring(canvas, camera, scale_to_screen, Vector2(float(hint[0]), float(hint[1])), float(hint[2]), Color("#ffdb58"), 5.0)
		else:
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

static func _add_stands(world: Node3D) -> void:
	var stand_colors: Array[Color] = [Color("#273651"), Color("#354563"), Color("#435272")]
	for tier in range(stand_colors.size()):
		var height := float(tier) * 2.2
		for side: int in [-1, 1]:
			_add_box(world, Vector3(float(side) * (34.0 + float(tier) * 1.5), 1.0 + height, 0.0), Vector3(4.0, 2.0, 88.0), stand_colors[tier])
		for end: int in [-1, 1]:
			_add_box(world, Vector3(0.0, 1.0 + height, float(end) * (48.0 + float(tier) * 1.5)), Vector3(66.0, 2.0, 4.0), stand_colors[tier])
		if tier == stand_colors.size() - 1:
			for side: int in [-1, 1]:
				_add_box(world, Vector3(float(side) * 39.5, 9.2, 0.0), Vector3(1.0, 0.6, 96.0), Color("#77869e"))
			_add_box(world, Vector3(0.0, 9.2, -54.0), Vector3(80.0, 0.6, 1.0), Color("#77869e"))
	_add_crowd(world)
	_add_box(world, Vector3(-31.0, 0.82, 0.0), Vector3(0.65, 1.45, 86.0), Color("#0f987b"))
	_add_box(world, Vector3(31.0, 0.82, 0.0), Vector3(0.65, 1.45, 86.0), Color("#e18a28"))
	_add_box(world, Vector3(0.0, 13.0, -53.1), Vector3(24.0, 7.0, 0.9), Color("#10253b"))
	var scoreboard := Label3D.new()
	scoreboard.name = "StadiumScoreboard"
	scoreboard.text = "FIND THE SPACE"
	scoreboard.position = Vector3(0.0, 13.2, -52.55)
	scoreboard.font_size = 82
	scoreboard.pixel_size = 0.012
	scoreboard.modulate = Color("#ffd66b")
	scoreboard.outline_size = 12
	scoreboard.outline_modulate = Color("#10253b")
	world.add_child(scoreboard)

static func _add_crowd(world: Node3D) -> void:
	var crowd_positions: Array[Vector3] = []
	for tier in range(3):
		var tier_height := 2.4 + float(tier) * 2.2
		for side: int in [-1, 1]:
			for seat in range(20):
				var z_position := -40.0 + float(seat) * 4.2
				crowd_positions.append(Vector3(float(side) * (34.0 + float(tier) * 1.5), tier_height, z_position))
			for seat in range(13):
				var x_position := -29.0 + float(seat) * 4.8
				for end: int in [-1, 1]:
					crowd_positions.append(Vector3(x_position, tier_height, float(end) * (48.0 + float(tier) * 1.5)))
	var crowd_mesh := CapsuleMesh.new()
	crowd_mesh.radius = 0.20
	crowd_mesh.height = 0.92
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = crowd_mesh
	multimesh.instance_count = crowd_positions.size()
	var palette: Array[Color] = [Color("#f4c65e"), Color("#e9edf4"), Color("#e77b68"), Color("#6bb8e8"), Color("#63c892"), Color("#b69bea"), Color("#ed9fca")]
	var random := RandomNumberGenerator.new()
	random.seed = 941
	for index in range(crowd_positions.size()):
		var lean := deg_to_rad(random.randf_range(-5.0, 5.0))
		var transform := Transform3D(Basis(Vector3.UP, lean), crowd_positions[index])
		multimesh.set_instance_transform(index, transform)
		multimesh.set_instance_color(index, palette[random.randi_range(0, palette.size() - 1)])
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	var crowd := MultiMeshInstance3D.new()
	crowd.name = "StadiumCrowd"
	crowd.multimesh = multimesh
	crowd.material_override = material
	world.add_child(crowd)

static func _add_players(world: Node3D, session: SessionData, scenario: Dictionary) -> Dictionary:
	var controlled_player: Node3D
	var team_players: Array[Node3D] = []
	var opponents: Array[Node3D] = []
	var positions: Array = ScenarioData.positions_for(int(scenario.get("team_size", session.team_size)))
	var custom_team: Variant = scenario.get("players_us", [])
	var custom_opponents: Variant = scenario.get("players_them", [])
	for index in range(positions.size()):
		var position: Dictionary = positions[index]
		var default_point := Vector2(float(position.get("x", 50.0)), float(position.get("y", 67.0)))
		var team_point := _custom_player_point(custom_team, index, default_point)
		var opponent_point := _custom_player_point(custom_opponents, index, Vector2(100.0 - default_point.x, 140.0 - default_point.y))
		var team_location := field_to_world(team_point, 0.0)
		var opponent_location := field_to_world(opponent_point, 0.0)
		var selected_position := String(scenario.get("position_id", session.position_id))
		var selected := String(position.get("id", "")) == selected_position
		var team_player := create_player(world, team_location, Color("#d75236"), selected, session)
		team_players.append(team_player)
		if selected:
			controlled_player = team_player
		opponents.append(create_player(world, opponent_location, Color("#366eb8"), false, session))
	return {"controlled": controlled_player, "team": team_players, "opponents": opponents}

static func create_player(world: Node3D, location: Vector3, shirt_color: Color, selected: bool, session: SessionData) -> Node3D:
	var player := Node3D.new()
	player.position = location
	world.add_child(player)
	var skin_colors: Array[Color] = [Color("#f1c8a4"), Color("#d9a078"), Color("#aa704e"), Color("#714733")]
	var kit_colors: Array[Color] = [Color("#d75236"), Color("#3687bd"), Color("#8053b8"), Color("#26977a")]
	var hair_colors: Array[Color] = [Color("#30243a"), Color("#563629"), Color("#b88248")]
	var skin := skin_colors[clampi(session.skin_tone, 0, skin_colors.size() - 1)] if selected else Color("#d9a078")
	if selected:
		shirt_color = kit_colors[clampi(session.kit_style, 0, kit_colors.size() - 1)]
	if selected:
		var marker_mesh := CylinderMesh.new()
		marker_mesh.top_radius = 1.0
		marker_mesh.bottom_radius = 1.0
		marker_mesh.height = 0.08
		var marker := _mesh_instance(marker_mesh, Color("#ffd66b"))
		marker.position.y = 0.09
		player.add_child(marker)
	var legs := CapsuleMesh.new()
	legs.radius = 0.23
	legs.height = 1.35
	var leg_pivots: Array[Node3D] = []
	for side: int in [-1, 1]:
		var pivot := Node3D.new()
		pivot.position = Vector3(float(side) * 0.28, 1.12, 0.0)
		player.add_child(pivot)
		var leg := _mesh_instance(legs, Color("#202d45"))
		leg.position.y = -0.52
		pivot.add_child(leg)
		leg_pivots.append(pivot)
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.58
	body_mesh.height = 1.72
	var body := _mesh_instance(body_mesh, shirt_color)
	body.position.y = 1.48
	player.add_child(body)
	_add_box(player, Vector3(0.0, 1.48, 0.565), Vector3(0.13, 1.12, 0.07), Color("#ffe5a0"))
	var arms := CapsuleMesh.new()
	arms.radius = 0.19
	arms.height = 1.16
	var arm_pivots: Array[Node3D] = []
	for side: int in [-1, 1]:
		var pivot := Node3D.new()
		pivot.position = Vector3(float(side) * 0.48, 1.92, 0.0)
		player.add_child(pivot)
		var arm := _mesh_instance(arms, skin)
		arm.position = Vector3(float(side) * 0.13, -0.48, 0.0)
		pivot.add_child(arm)
		arm_pivots.append(pivot)
	player.set_meta("run_arms", arm_pivots)
	player.set_meta("run_legs", leg_pivots)
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.47
	head_mesh.height = 0.94
	var head := _mesh_instance(head_mesh, skin)
	head.position = Vector3(0.0, 2.53, 0.0)
	player.add_child(head)
	var hair_mesh := SphereMesh.new()
	hair_mesh.radius = 0.49
	hair_mesh.height = 0.6
	var hair := _mesh_instance(hair_mesh, hair_colors[clampi(session.hair_style, 0, hair_colors.size() - 1)] if selected else hair_colors[0])
	hair.scale = Vector3(1.0, 0.56, 0.9)
	if selected and session.hair_style == 1:
		hair.scale = Vector3(1.03, 0.82, 0.95)
	elif selected and session.hair_style == 2:
		hair.scale = Vector3(1.0, 0.48, 0.86)
	hair.position = Vector3(0.0, 2.81, -0.05)
	player.add_child(hair)
	if selected and session.hair_style == 1:
		for curl_x in [-0.28, 0.0, 0.28]:
			var curl_mesh := SphereMesh.new()
			curl_mesh.radius = 0.18
			curl_mesh.height = 0.28
			var curl := _mesh_instance(curl_mesh, hair_colors[1])
			curl.position = Vector3(curl_x, 2.98, 0.0)
			player.add_child(curl)
	elif selected and session.hair_style == 2:
		var spike_mesh := CylinderMesh.new()
		spike_mesh.top_radius = 0.015
		spike_mesh.bottom_radius = 0.16
		spike_mesh.height = 0.42
		for spike_x in [-0.24, 0.0, 0.24]:
			var spike := _mesh_instance(spike_mesh, hair_colors[2])
			spike.position = Vector3(spike_x, 3.03, 0.0)
			player.add_child(spike)
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.055
	eye_mesh.height = 0.11
	for side: int in [-1, 1]:
		var eye := _mesh_instance(eye_mesh, Color("#18263c"))
		eye.position = Vector3(float(side) * 0.16, 2.55, 0.42)
		player.add_child(eye)
	var idle := player.create_tween().set_loops()
	idle.tween_property(player, "position:y", location.y + 0.10, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	idle.tween_property(player, "position:y", location.y, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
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
	if ScenarioData.web_tuning().has("good_radius_5"):
		var web := WebRules.radius(team_size)
		return web.x if radius_key == "good_radius" else web.y
	var radii: Dictionary = ScenarioData.MATCH_SETTINGS.get(radius_key, {})
	return float(radii.get(team_size, radii.get(5, 15.0)))
