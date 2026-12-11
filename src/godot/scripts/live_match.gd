extends Control
class_name LiveMatch

signal match_finished(report: Dictionary)

var _session: SessionData
var _rounds: Array[Dictionary] = []
var _round_index := 0
var _correct := 0
var _scenario_events: Array[Dictionary] = []
var _decision_started_ms := 0
var _first_move_ms := -1
var _consecutive_errors := 0
var _team_goals := 0
var _opponent_goals := 0
var _remaining := 0.0
var _phase_duration := 0.0
var _feedback_remaining := 0.0
var _halftime_remaining := 0.0
var _half_time_shown := false
var _answered := false
var _finished := false
var _pitch: Dictionary = {}
var _move_target := Vector2(50.0, 100.0)
var _markers: Control
var _screen_fx: Control
var _progress: ProgressBar
var _round_label: Label
var _score_label: Label
var _prompt: Label
var _feedback_panel: PanelContainer
## Bottom of the screen: Spirit gauge above the feedback bubble; grows upward
## so a long tip never runs off the screen.
var _bottom_stack: VBoxContainer
var _feedback: Label
## The Spirit gauge: good placements fill it; a good placement with a full
## gauge becomes a special technique (MatchTechniqueStage).
var _spirit: SpiritGauge
var _stage: MatchTechniqueStage
var _spirit_bar: ProgressBar
var _spirit_label: Label
var _effects_overlay: Control
var _header: Control
var _technique_banner: Label
## Dribbles done this match (reported for the skill trophies).
var _skills_done: Array[String] = []
## Seconds left of the quick camera return after a technique cinematic.
var _camera_return := 0.0

func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session == null:
		return
	_build_pitch()
	_build_interface()
	_build_spirit()
	_rounds = _create_live_rounds()
	_show_phase()
	set_process(true)

func _build_pitch() -> void:
	var viewport := MangaPitch.create_view(self)
	_pitch = TacticalRules.build_pitch(viewport, _session, {})
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.06, 0.10, 0.10)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_markers = _MarkerOverlay.new()
	_markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_markers)
	_screen_fx = _ScreenFx.new()
	_screen_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_screen_fx)

func _build_interface() -> void:
	var header := VBoxContainer.new()
	header.anchor_left = 0.0
	header.anchor_top = 0.0
	header.anchor_right = 1.0
	header.anchor_bottom = 0.0
	header.offset_left = 20.0
	header.offset_top = 38.0
	header.offset_right = -20.0
	header.offset_bottom = 255.0
	header.add_theme_constant_override("separation", 7)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header)
	_header = header
	var position: Dictionary = ScenarioData.position_for(_session.team_size, _session.position_id)
	var position_name := String(position.get(_session.language, position.get("fr", "")))
	header.add_child(MatchAudio.create_match_header(
		Localization.text("mode_live", _session.language),
		"%s  ·  %s  ·  %d" % [_session.player_name, position_name, _session.team_size]
	))
	_round_label = Label.new()
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_label.add_theme_font_size_override("font_size", 17)
	header.add_child(_round_label)
	_score_label = Label.new()
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", 19)
	_score_label.add_theme_color_override("font_color", Color("#ffffff"))
	header.add_child(_score_label)
	_prompt = Label.new()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.add_theme_font_size_override("font_size", 16)
	header.add_child(_prompt)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size.y = 16
	_progress.show_percentage = false
	header.add_child(_progress)
	var instruction := Label.new()
	instruction.text = Localization.text("live_instruction", _session.language)
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.add_theme_font_size_override("font_size", 14)
	instruction.add_theme_color_override("font_color", Color("#e9f2ff"))
	header.add_child(instruction)

	_bottom_stack = VBoxContainer.new()
	_bottom_stack.anchor_left = 0.04
	_bottom_stack.anchor_top = 1.0
	_bottom_stack.anchor_right = 0.96
	_bottom_stack.anchor_bottom = 1.0
	_bottom_stack.offset_top = -76.0
	_bottom_stack.offset_bottom = -18.0
	_bottom_stack.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_stack.alignment = BoxContainer.ALIGNMENT_END
	_bottom_stack.add_theme_constant_override("separation", 10)
	_bottom_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom_stack)
	# Manga speech bubble: paper, ink outline, hard shadow.
	_feedback_panel = PanelContainer.new()
	_feedback_panel.custom_minimum_size.y = 58.0
	var panel_style := MangaUi.panel_style(Color(MangaUi.PAPER, 0.96), 18, 3)
	panel_style.content_margin_top = 8.0
	panel_style.content_margin_bottom = 8.0
	_feedback_panel.add_theme_stylebox_override("panel", panel_style)
	_feedback_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_stack.add_child(_feedback_panel)
	_feedback = Label.new()
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.add_theme_font_override("font", MangaUi.BODY_BOLD_FONT)
	_feedback.add_theme_font_size_override("font_size", 17)
	_feedback.add_theme_color_override("font_color", MangaUi.INK)
	_feedback_panel.add_child(_feedback)

func _build_spirit() -> void:
	_spirit = SpiritGauge.new(MangaPitch.catalog().tuning.get("spirit", {}))
	_effects_overlay = Control.new()
	_effects_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_effects_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_effects_overlay)
	_stage = MatchTechniqueStage.new()
	_stage.name = "TechniqueStage"
	add_child(_stage)
	_stage.setup(_pitch, _effects_overlay, _session.language)
	_stage.finished.connect(_on_technique_finished)
	# Name of the technique, shown where the HUD was while it plays.
	_technique_banner = Label.new()
	_technique_banner.anchor_right = 1.0
	_technique_banner.offset_top = 46.0
	_technique_banner.offset_bottom = 110.0
	_technique_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_technique_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_technique_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	MangaUi.style_title(_technique_banner, 34)
	_technique_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_technique_banner.modulate.a = 0.0
	add_child(_technique_banner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_stack.add_child(row)
	_bottom_stack.move_child(row, 0)
	_spirit_label = Label.new()
	MangaUi.style_title(_spirit_label, 18)
	row.add_child(_spirit_label)
	_spirit_bar = ProgressBar.new()
	_spirit_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spirit_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spirit_bar.show_percentage = false
	_spirit_bar.max_value = 1.0
	_spirit_bar.custom_minimum_size.y = 18
	var back := MangaUi.panel_style(Color(0.04, 0.09, 0.15, 0.9), 8, 3)
	back.shadow_offset = Vector2(2.0, 3.0)
	back.content_margin_left = 3.0
	back.content_margin_right = 3.0
	back.content_margin_top = 3.0
	back.content_margin_bottom = 3.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#ff8a1f")
	fill.set_corner_radius_all(7)
	_spirit_bar.add_theme_stylebox_override("background", back)
	_spirit_bar.add_theme_stylebox_override("fill", fill)
	row.add_child(_spirit_bar)
	_spirit.changed.connect(func(_value: int) -> void: _refresh_spirit())
	_refresh_spirit()

## The rival's name for the score line ("LES VOLCANS").
func _rival_name() -> String:
	var away := _pitch.get("away") as TeamData
	return away.display_name(_session.language).to_upper() if away != null else "?"

func _refresh_spirit() -> void:
	if _spirit_bar == null:
		return
	var full := _spirit.is_full()
	_spirit_label.text = Localization.text("spirit_full" if full else "spirit", _session.language)
	var bar := create_tween()
	bar.tween_property(_spirit_bar, "value", _spirit.ratio(), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var fill := _spirit_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		fill.bg_color = Color("#ffd23f") if full else Color("#ff8a1f")

func _create_live_rounds() -> Array[Dictionary]:
	var pool := ScenarioData.tactical_scenarios_for(_session.team_size, _session.position_id)
	var open_pool: Array[Dictionary] = []
	var close_pool: Array[Dictionary] = []
	for scenario: Dictionary in pool:
		if String(scenario.get("state", "")) == "open":
			open_pool.append(scenario)
		else:
			close_pool.append(scenario)
	open_pool.shuffle()
	close_pool.shuffle()
	var rounds: Array[Dictionary] = []
	var open_index := 0
	var close_index := 0
	var starts_open := randi_range(0, 1) == 0
	var count := int(ScenarioData.MATCH_SETTINGS["live_phase_count"])
	for phase in range(count):
		var is_open := (phase % 2 == 0) == starts_open
		var selected: Dictionary
		if is_open:
			selected = open_pool[open_index % open_pool.size()]
			open_index += 1
		else:
			selected = close_pool[close_index % close_pool.size()]
			close_index += 1
		rounds.append(selected)
	return rounds

func _process(delta: float) -> void:
	if is_instance_valid(_screen_fx):
		_screen_fx.set("moving", false)
	if _finished:
		return
	var staging := _stage != null and _stage.is_playing()
	# During a technique the cinematic has the screen: HUD and rings step aside.
	if _header != null:
		_header.modulate.a = move_toward(_header.modulate.a, 0.0 if staging else 1.0, delta * 5.0)
	if _markers != null:
		_markers.visible = not staging
	if _technique_banner != null:
		_technique_banner.modulate.a = move_toward(_technique_banner.modulate.a, 1.0 if staging else 0.0, delta * 5.0)
	if staging:
		# The technique owns the camera and the ball until it is over.
		_camera_return = 0.8
		return
	_camera_return = maxf(0.0, _camera_return - delta)
	_update_camera(delta)
	if _halftime_remaining > 0.0:
		_halftime_remaining = maxf(0.0, _halftime_remaining - delta)
		if _halftime_remaining <= 0.0:
			_begin_phase()
		return
	if _answered:
		_feedback_remaining = maxf(0.0, _feedback_remaining - delta)
		if _feedback_remaining <= 0.0:
			_round_index += 1
			_show_phase()
		return
	if _rounds.is_empty() or _round_index >= _rounds.size():
		return
	_remaining = maxf(0.0, _remaining - delta)
	_progress.value = _remaining
	# Until the answer, the ball stays at the feet of the player carrying it.
	var carrier := _carrier()
	if carrier != null and not _answered:
		_keep_ball_at_feet(0.0, _pitch.get("ball"), carrier)
	var player: Node3D = _pitch.get("player")
	if is_instance_valid(player):
		var current := _player_field_position(player)
		var next := current.move_toward(_move_target, float(ScenarioData.MATCH_SETTINGS["live_player_speed"]) * delta)
		# The child's player slides around the others instead of walking through them.
		next = BallPath.push_out(next, _other_field_positions(player), float(ScenarioData.MATCH_SETTINGS.get("min_player_gap", 4.0)))
		var movement := next - current
		var running := movement.length() > 0.05 and not _answered
		if is_instance_valid(_screen_fx):
			_screen_fx.set("moving", running)
		# The manga player runs, turns and stops from its own motion (track_motion).
		player.position = TacticalRules.field_to_world(next, 0.0)
	if _remaining <= 0.0:
		_resolve_phase()

## The tactical camera drifts a little with the child's player; after a
## technique cinematic it flies back quickly.
func _update_camera(delta: float) -> void:
	var camera: Camera3D = _pitch.get("camera")
	var player: Node3D = _pitch.get("player")
	if not is_instance_valid(camera) or not is_instance_valid(player):
		return
	var follow_target := Vector3(player.position.x * 0.10, 0.0, player.position.z * 0.10)
	var camera_home := Vector3(0.0, 62.0, 82.0) + follow_target
	var return_speed := 7.0 if _camera_return > 0.0 else 1.8
	camera.position = camera.position.lerp(camera_home, minf(delta * return_speed, 1.0))
	camera.look_at(follow_target, Vector3.UP)

func _input(event: InputEvent) -> void:
	if _answered or _halftime_remaining > 0.0 or _round_index >= _rounds.size():
		return
	var point := Vector2.ZERO
	var pressed := false
	if event is InputEventScreenTouch and event.pressed:
		point = event.position
		pressed = true
	elif event is InputEventScreenDrag:
		point = event.position
		pressed = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		point = event.position
		pressed = true
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		point = event.position
		pressed = true
	if not pressed or point.y < 265.0 or point.y > size.y - 90.0 or MatchAudio.is_over_header(self, point):
		return
	var field_position := TacticalRules.touch_to_field(point, size, _pitch)
	if bool(field_position.get("valid", false)):
		if _first_move_ms < 0:
			_first_move_ms = Time.get_ticks_msec()
		_move_target = field_position["point"]
		get_viewport().set_input_as_handled()

func _show_phase() -> void:
	if _round_index >= _rounds.size():
		_finish_match()
		return
	var half_size := floori(float(ScenarioData.MATCH_SETTINGS["live_phase_count"]) / 2.0)
	if _round_index == half_size and not _half_time_shown:
		MatchAudio.play_whistle()
		_half_time_shown = true
		_answered = true
		_halftime_remaining = float(ScenarioData.MATCH_SETTINGS["live_half_time_seconds"])
		_prompt.text = Localization.text("live_half_time", _session.language)
		_feedback.text = Localization.text("live_half_time", _session.language)
		_feedback.add_theme_color_override("font_color", Color("#9a4a00"))
		return
	_begin_phase()

func _begin_phase() -> void:
	_answered = false
	var scenario: Dictionary = _rounds[_round_index]
	_pitch["scenario"] = scenario
	TacticalRules.set_scenario_players(_pitch, _session, scenario)
	var controlled_player: Node3D = _pitch.get("player")
	if is_instance_valid(controlled_player):
		_move_target = _player_field_position(controlled_player)
	_animate_off_ball_runs(scenario)
	_pitch["hint_visible"] = _consecutive_errors >= int(ScenarioData.MATCH_SETTINGS["hint_after_errors"])
	_pitch["show_target"] = false
	var phase_count := _rounds.size()
	var blend := float(_round_index) / maxf(float(phase_count - 1), 1.0)
	_phase_duration = lerpf(float(ScenarioData.MATCH_SETTINGS["live_time_start"]), float(ScenarioData.MATCH_SETTINGS["live_time_end"]), blend)
	# The ball starts at the carrier's feet; without a carrier it rolls to its spot.
	TacticalRules.set_scenario_ball(_pitch, scenario, 0.0 if _carrier() != null else minf(_phase_duration * 0.65, 0.9))
	_remaining = _phase_duration
	_decision_started_ms = Time.get_ticks_msec()
	_first_move_ms = -1
	_progress.max_value = _phase_duration
	_progress.value = _remaining
	var half_size := floori(float(ScenarioData.MATCH_SETTINGS["live_phase_count"]) / 2.0)
	var phase_in_half := _round_index + 1 if _round_index < half_size else _round_index - half_size + 1
	var minute := 1 + roundi(float(phase_in_half - 1) * 45.0 / maxf(float(half_size - 1), 1.0))
	if _round_index >= half_size:
		minute += 45
	_round_label.text = "%d'  ·  %d / %d" % [minute, phase_in_half, half_size]
	_score_label.text = Localization.text("live_score", _session.language) % [_team_goals, _rival_name(), _opponent_goals]
	_prompt.text = Localization.text("your_team_has_ball" if scenario.get("state") == "open" else "other_team_has_ball", _session.language)
	_feedback.text = Localization.text("live_support_call", _session.language)
	_feedback.add_theme_color_override("font_color", MangaUi.INK)
	MatchAudio.play_call()
	_markers.queue_redraw()

func _animate_off_ball_runs(scenario: Dictionary) -> void:
	var opening := String(scenario.get("state", "close")) == "open"
	var raw_ball: Array = scenario.get("ball", [50.0, 70.0])
	var ball_point := Vector2(float(raw_ball[0]), float(raw_ball[1]))
	var carrier := _carrier()
	var gap := float(ScenarioData.MATCH_SETTINGS.get("min_player_gap", 4.0))
	if carrier != null:
		# The carrier walks the ball forward, looking for a pass.
		var advance := float(ScenarioData.MATCH_SETTINGS.get("carrier_advance", 4.0))
		var carried := _player_field_position(carrier) + Vector2(0.0, -advance if opening else advance)
		carried.y = clampf(carried.y, 5.0, 135.0)
		var walk := carrier.create_tween()
		walk.tween_property(carrier, "position", TacticalRules.field_to_world(carried, 0.0), _phase_duration * 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for team_key in ["team_players", "opponents"]:
		var players: Array = _pitch.get(team_key, [])
		var our_team: bool = String(team_key) == "team_players"
		for index in range(players.size()):
			var player := players[index] as Node3D
			if not is_instance_valid(player) or (our_team and player == _pitch.get("player")) or player == carrier:
				continue
			var current := _player_field_position(player)
			var desired := current
			if our_team and opening:
				var outward := -1.0 if current.x < 50.0 else 1.0
				desired += Vector2(outward * (5.0 + float(index % 3) * 2.0), -8.0 - float(index % 2) * 3.0)
			elif our_team:
				desired += Vector2((50.0 - current.x) * 0.08, 7.0)
			elif opening:
				# Opponents close in on the ball, but stop a body's width from the carrier.
				desired = current.move_toward(ball_point, minf(5.0 + float(index % 2) * 2.0, maxf(current.distance_to(ball_point) - gap * 1.5, 0.0)))
			else:
				desired += Vector2(0.0, -6.0)
			desired.x = clampf(desired.x, 5.0, 95.0)
			desired.y = clampf(desired.y, 5.0, 135.0)
			var destination := TacticalRules.field_to_world(desired, 0.0)
			# The players run there with their own legs (PlayerCharacter.track_motion).
			var run := player.create_tween()
			run.tween_property(player, "position", destination, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _resolve_phase() -> void:
	_answered = true
	var scenario: Dictionary = _rounds[_round_index]
	var player: Node3D = _pitch.get("player")
	var field_point := _player_field_position(player) if is_instance_valid(player) else Vector2(50.0, 70.0)
	var evaluation := TacticalRules.evaluate_position(field_point, scenario, _session.team_size)
	var result := String(evaluation.get("result", "wrong"))
	var state := String(scenario.get("state", "close"))
	var scored_goal := false
	var tip := String(scenario.get("tip", {}).get(_session.language, ""))
	var reaction_ms := maxi(0, _first_move_ms - _decision_started_ms) if _first_move_ms >= 0 else -1
	_scenario_events.append({"id": String(scenario.get("id", "")), "state": state, "correct": result == "good", "response_ms": reaction_ms})
	# A full gauge turns a good placement into a special technique; "close"
	# answers neither fill nor drain the gauge.
	var technique: TechniqueData = null
	if result == "good" and _spirit.is_full() and is_instance_valid(player) and not _stage.is_playing():
		technique = MatchTechniqueStage.choose(MangaPitch.catalog(), (player as PlayerCharacter).data, String(scenario.get("role", "")), _session.stars_earned, state)
	if result != "close":
		_spirit.register_decision(result == "good", reaction_ms)
	var feedback_key := "live_good" if result == "good" else "live_close" if result == "close" else "live_wrong"
	if result == "good":
		MatchAudio.play_correct()
		_correct += 1
		_consecutive_errors = 0
		if technique != null and MatchTechniqueStage.scores(technique):
			_team_goals += 1
			scored_goal = true
			feedback_key = "live_goal"
		elif state == "open" and float(scenario.get("target", [50.0, 70.0])[1]) <= 36.0:
			_team_goals += 1
			scored_goal = true
			feedback_key = "live_goal"
			MatchAudio.play_goal()
	elif result == "wrong":
		MatchAudio.play_miss()
		_consecutive_errors += 1
		if state == "close" and float(scenario.get("ball", [50.0, 70.0])[1]) >= 125.0:
			_opponent_goals += 1
			scored_goal = true
			feedback_key = "live_conceded"
			MatchAudio.play_goal()
	_pitch["show_target"] = result != "good"
	_pitch["hint_visible"] = _consecutive_errors >= int(ScenarioData.MATCH_SETTINGS["hint_after_errors"])
	_feedback.text = Localization.text(feedback_key, _session.language)
	var sequence := 0.0
	if technique != null and _stage.play(technique, player as PlayerCharacter):
		_spirit.consume()
		_technique_banner.text = "" if MatchTechniqueStage.shouts_its_name(technique) else "⚡ " + technique.display_name(_session.language).to_upper()
	else:
		sequence = _animate_phase_action(result, state, scenario, scored_goal, player, reaction_ms)
		if feedback_key == "live_goal" or feedback_key == "live_conceded":
			_animate_team_reactions(feedback_key == "live_goal", player)
	if not tip.is_empty():
		_feedback.text += "\n" + tip
	MatchAudio.speak(_feedback.text, _session.language)
	_feedback.add_theme_color_override("font_color", Color("#11683a") if result == "good" else Color("#9a4a00"))
	_score_label.text = Localization.text("live_score", _session.language) % [_team_goals, _rival_name(), _opponent_goals]
	if feedback_key == "live_goal" or feedback_key == "live_conceded":
		_score_label.pivot_offset = _score_label.size * 0.5
		_score_label.scale = Vector2.ONE * 0.82
		var celebration := create_tween()
		celebration.tween_property(_score_label, "scale", Vector2.ONE * 1.12, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		celebration.tween_property(_score_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_markers.queue_redraw()
	_feedback_remaining = float(ScenarioData.MATCH_SETTINGS["live_feedback_seconds"])
	if technique == null:
		_feedback_remaining = maxf(_feedback_remaining, sequence)

func _on_technique_finished(_technique_id: String, goal: bool) -> void:
	var player := _pitch.get("player") as PlayerCharacter
	if goal:
		_animate_team_reactions(true, player)
		if is_instance_valid(player):
			player.perform(PlayerCharacter.State.CELEBRATE, 0.0, "joy")
	elif is_instance_valid(player):
		player.perform(PlayerCharacter.State.CELEBRATE, 1.2, "joy")
	_feedback_remaining = maxf(_feedback_remaining, 1.6)

func _animate_team_reactions(our_team_scored: bool, controlled_player: Node3D) -> int:
	var celebrating: Array = _pitch.get("team_players" if our_team_scored else "opponents", [])
	var reacting: Array = _pitch.get("opponents" if our_team_scored else "team_players", [])
	var animated := 0
	for index in range(celebrating.size()):
		var player := celebrating[index] as Node3D
		if not is_instance_valid(player) or player == controlled_player:
			continue
		if MangaPitch.react(player, PlayerCharacter.State.CELEBRATE) > 0.0:
			animated += 1
	for index in range(reacting.size()):
		var player := reacting[index] as Node3D
		if not is_instance_valid(player) or player == controlled_player:
			continue
		if MangaPitch.react(player, PlayerCharacter.State.DEJECTED) > 0.0:
			animated += 1
	return animated

## Ball and player animation for the answer. Returns how long it lasts.
## A goal is a pass to the child, a dribble, then the shot (as in the web
## game); a ball won fast is followed by a dribble too.
func _animate_phase_action(result: String, state: String, scenario: Dictionary, scored_goal: bool, player: Node3D, reaction_ms: int = -1) -> float:
	if is_instance_valid(_screen_fx):
		_screen_fx.call("trigger_impact", scored_goal)
	var ball: Node3D = _pitch.get("ball")
	if not is_instance_valid(ball):
		return 0.0
	var ball_height := MangaPitch.ball_radius()
	var stadium := _pitch.get("stadium") as MangaStadium
	var character := player as PlayerCharacter
	var role := String(scenario.get("role", ""))
	var fast := reaction_ms >= 0 and reaction_ms <= TrophyBook.load_default().fast_ms
	var pass_time := 0.34
	var skill_time := float(MangaPitch.settings().get("skill_seconds", 1.3))
	var flight := ball.create_tween()
	var opening := state == "open"
	var carrier := _carrier()
	if scored_goal and result == "good" and is_instance_valid(character):
		# The team mate passes to the child, who dribbles, then shoots.
		var feet := character.rig.anchor_position("ball_carry")
		var goal_mouth := stadium.goal_center if stadium != null else Vector3(0.0, 0.0, -42.0)
		var target := goal_mouth + Vector3(0.0, ball_height + 1.0, -1.2)
		var kick := _play_ball_from_carrier(flight, carrier, feet, PlayerCharacter.State.PASS)
		character.face_towards(ball.global_position)
		_fly_ball(flight, ball, Vector3.INF, feet, pass_time)
		flight.tween_callback(_start_skill.bind(character, role, true))
		flight.tween_method(_keep_ball_at_feet.bind(ball, character), 0.0, 1.0, skill_time)
		flight.tween_callback(func() -> void:
			character.face_towards(target)
			character.perform(PlayerCharacter.State.SHOT, 0.0, "fierce"))
		flight.tween_interval(0.2)
		flight.tween_callback(MatchAudio.play_ball)
		_fly_ball(flight, ball, Vector3.INF, target, 0.48)
		flight.tween_callback(func() -> void: character.perform(PlayerCharacter.State.CELEBRATE, 0.0, "joy"))
		return kick + pass_time + skill_time + 0.2 + 0.48 + 0.6
	# Where the ball goes, and who plays it:
	# - our ball, child well placed (or nearly): the carrier passes to the child;
	# - our ball, child badly placed: no pass is on, an opponent steals the ball;
	# - their ball, child well placed: their pass is intercepted by the child;
	# - their ball, otherwise: the pass goes through the space the child left
	#   open (to the opponent nearest the good spot), or into our goal.
	var destination: Vector3
	var receiver: PlayerCharacter = null
	var kick_state := PlayerCharacter.State.PASS
	var reaches_child := is_instance_valid(character) and (result == "good" or (opening and result == "close"))
	if scored_goal:
		var conceded_mouth := stadium.far_goal_center if stadium != null else Vector3(0.0, 0.0, 42.0)
		destination = conceded_mouth + Vector3(0.0, ball_height + 1.0, 1.2)
		kick_state = PlayerCharacter.State.SHOT
	elif reaches_child:
		destination = character.rig.anchor_position("ball_carry")
	else:
		var from := _player_field_position(carrier) if carrier != null else TacticalRules._scenario_point(scenario, "ball")
		var aim := from if opening else TacticalRules._scenario_point(scenario, "target")
		receiver = _nearest_character("opponents", aim, carrier)
		if receiver != null:
			destination = receiver.rig.anchor_position("ball_carry")
		else:
			destination = TacticalRules.field_to_world(aim, ball_height)
	var travel_time := 0.48 if scored_goal else pass_time
	if opening and not reaches_child and receiver != null:
		# Nobody to pass to: the opponent comes in and takes it.
		receiver.face_towards(ball.global_position)
		receiver.perform(PlayerCharacter.State.TACKLE, 0.0, "fierce")
		var steal := ball.create_tween()
		steal.tween_interval(0.18)
		_fly_ball(steal, ball, Vector3.INF, destination, travel_time)
		flight.kill()
		if is_instance_valid(character):
			character.perform(PlayerCharacter.State.DEJECTED, 0.0, "sad")
		return 0.18 + travel_time
	var kick := _play_ball_from_carrier(flight, carrier, destination, kick_state)
	_fly_ball(flight, ball, Vector3.INF, destination, travel_time)
	if receiver != null:
		receiver.face_towards(ball.global_position)
		flight.tween_callback(func() -> void:
			if is_instance_valid(receiver):
				receiver.perform(PlayerCharacter.State.CONTROL, 0.0, "focused"))
	travel_time += kick
	if not is_instance_valid(character):
		return travel_time
	if result == "good" or reaches_child:
		# Right place: the ball arrives and the player controls it; a ball won
		# fast (other team's ball) ends in a dribble, except for keepers.
		character.face_towards(ball.global_position)
		character.perform(PlayerCharacter.State.CONTROL, 0.0, "focused")
		if state == "close" and fast and role != "GK":
			flight.tween_callback(_start_skill.bind(character, role, true))
			flight.tween_method(_keep_ball_at_feet.bind(ball, character), 0.0, 1.0, skill_time)
			return travel_time + skill_time
		return travel_time
	character.perform(PlayerCharacter.State.DEJECTED, 0.0, "sad")
	return travel_time

## The player carrying the ball (pitch["carrier"]), or null.
func _carrier() -> PlayerCharacter:
	var carrier: Variant = _pitch.get("carrier")
	return carrier as PlayerCharacter if carrier is PlayerCharacter and is_instance_valid(carrier) else null

## The carrier turns to `target` and kicks (`state`: PASS or SHOT); the ball
## leaves its foot a moment later. Adds the wind-up to `tween` and returns
## its length (0 without a carrier).
func _play_ball_from_carrier(tween: Tween, carrier: PlayerCharacter, target: Vector3, state: PlayerCharacter.State) -> float:
	if carrier == null:
		MatchAudio.play_ball()
		return 0.0
	carrier.face_towards(target)
	carrier.perform(state, 0.0, "focused")
	var wind_up := 0.16
	tween.tween_interval(wind_up)
	tween.tween_callback(MatchAudio.play_ball)
	return wind_up

## Nearest character of `team_key` ("team_players" or "opponents") to a field
## point, other than `skip`.
func _nearest_character(team_key: String, point: Vector2, skip: Node3D) -> PlayerCharacter:
	var best: PlayerCharacter = null
	var best_distance := INF
	for node: Variant in _pitch.get(team_key, []):
		var character := node as PlayerCharacter
		if not is_instance_valid(character) or character == skip or not character.visible:
			continue
		var distance := _player_field_position(character).distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best = character
	return best

func _fly_ball(tween: Tween, ball: Node3D, from: Vector3, to: Vector3, seconds: float) -> void:
	var flight := {"start": from, "peak": 0.0}
	# Decided when this step of the tween begins: where the ball is (Vector3.INF
	# = wherever it is then) and how high it must go over the players in the way.
	tween.tween_callback(func() -> void:
		if flight["start"] == Vector3.INF:
			flight["start"] = ball.position
		flight["peak"] = _pass_height(flight["start"], to))
	tween.tween_method(func(progress: float) -> void: _apply_ball_flight(progress, ball, flight["start"], to, flight["peak"]), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(ball, "rotation", ball.rotation + Vector3(TAU * 1.6, 0.0, TAU * 1.2), seconds)

func _start_skill(character: PlayerCharacter, role: String, fast: bool) -> void:
	if not is_instance_valid(character):
		return
	var skill_id := MatchTechniqueStage.pick_skill(role, fast, _skills_done)
	_skills_done.append(skill_id)
	var technique := MangaPitch.catalog().technique(skill_id)
	var seconds := float(MangaPitch.settings().get("skill_seconds", 1.3))
	character.perform(PlayerCharacter.State.TECHNIQUE, seconds, "focused", technique.animation if technique != null else "skill_" + skill_id)
	if _stage != null and technique != null:
		_stage.vfx.play("dust", {"target": character})
		_feedback.text = "⚡ %s\n%s" % [technique.display_name(_session.language), _feedback.text.get_slice("\n", 0)]

func _keep_ball_at_feet(_progress: float, ball: Node3D, character: PlayerCharacter) -> void:
	if is_instance_valid(ball) and is_instance_valid(character):
		ball.global_position = character.rig.anchor_position("ball_carry")

## Peak of a pass from `origin` to `destination`: a low arc, a high one for
## shots, and over the head of anyone standing on the line (BallPath).
func _pass_height(origin: Vector3, destination: Vector3) -> float:
	var base := 4.0 if destination.z < -35.0 or destination.z > 35.0 else 1.8
	var tuning := MangaPitch.settings()
	return BallPath.peak_height(origin, destination, _body_positions(), base,
		float(tuning.get("ball_clearance", 1.4)), float(tuning.get("body_height", 4.2)), float(tuning.get("max_ball_height", 9.0)))

## Feet of every visible player on the pitch, in world units.
func _body_positions() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for key in ["team_players", "opponents"]:
		for node: Variant in _pitch.get(key, []):
			if node is Node3D and is_instance_valid(node) and (node as Node3D).visible:
				result.append((node as Node3D).position)
	return result

func _apply_ball_flight(progress: float, ball: Node3D, origin: Vector3, destination: Vector3, peak: float = 1.8) -> void:
	if not is_instance_valid(ball):
		return
	var position := origin.lerp(destination, progress)
	position.y += sin(progress * PI) * peak
	position.y = maxf(position.y, MangaPitch.ball_radius())
	ball.position = position

## Field positions of every player except `me`.
func _other_field_positions(me: Node3D) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for body in _body_positions():
		if not body.is_equal_approx(me.position):
			result.append(Vector2(body.x / TacticalRules.WORLD_SCALE + 50.0, body.z / TacticalRules.WORLD_SCALE + 67.0))
	return result

func _player_field_position(player: Node3D) -> Vector2:
	return Vector2(player.position.x / TacticalRules.WORLD_SCALE + 50.0, player.position.z / TacticalRules.WORLD_SCALE + 67.0)

func _finish_match() -> void:
	if _finished:
		return
	_finished = true
	var accuracy := float(_correct) / maxf(float(_rounds.size()), 1.0)
	_prompt.text = Localization.text("live_full_time", _session.language)
	_feedback.text = Localization.text("live_result_score", _session.language) % [_team_goals, _opponent_goals]
	match_finished.emit({
		"correct": _correct,
		"total": _rounds.size(),
		"accuracy": accuracy,
		"stars": 3 if accuracy >= float(ScenarioData.MATCH_SETTINGS["three_star_accuracy"]) else 0,
		"team_goals": _team_goals,
		"opponent_goals": _opponent_goals,
		"scenario_events": _scenario_events,
		"techniques": _stage.played.duplicate() if _stage != null else [],
		"skills": _skills_done.duplicate()
	})

class _ScreenFx extends Control:
	var moving := false
	var flash_alpha := 0.0

	func _process(delta: float) -> void:
		if flash_alpha > 0.0:
			flash_alpha = maxf(0.0, flash_alpha - delta * 2.8)
			queue_redraw()
		elif moving:
			queue_redraw()

	func trigger_impact(goal: bool) -> void:
		flash_alpha = 0.42 if goal else 0.15
		queue_redraw()

	func _draw() -> void:
		if flash_alpha > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.84, 0.47, flash_alpha * 0.34), true)
		if not moving:
			return
		var tick := float(Time.get_ticks_msec()) * 0.42
		for index in range(9):
			var y := fposmod(tick + float(index) * 103.0, maxf(size.y, 1.0))
			var alpha := 0.08 + float(index % 3) * 0.025
			draw_line(Vector2(0.0, y), Vector2(30.0 + float(index % 4) * 7.0, y - 22.0), Color(0.90, 0.96, 1.0, alpha), 2.0, true)
			draw_line(Vector2(size.x, y + 34.0), Vector2(size.x - 26.0 - float(index % 4) * 7.0, y + 7.0), Color(0.90, 0.96, 1.0, alpha), 2.0, true)

class _MarkerOverlay extends Control:
	func _draw() -> void:
		if not is_instance_valid(get_parent()):
			return
		var mode := get_parent() as LiveMatch
		if mode == null or mode._round_index >= mode._rounds.size():
			return
		TacticalRules.draw_markers(self, mode._pitch, size, mode._rounds[mode._round_index], [], bool(mode._pitch.get("hint_visible", false)), bool(mode._pitch.get("show_target", false)), mode._session.team_size)
