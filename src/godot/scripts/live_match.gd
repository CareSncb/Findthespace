extends Control
class_name LiveMatch

signal match_finished(report: Dictionary)

var _session: SessionData
var _rounds: Array[Dictionary] = []
var _round_index := 0
var _correct := 0
var _scenario_events: Array[Dictionary] = []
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
var _progress: ProgressBar
var _round_label: Label
var _score_label: Label
var _prompt: Label
var _feedback_panel: PanelContainer
var _feedback: Label

func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session == null:
		return
	_build_pitch()
	_build_interface()
	_rounds = _create_live_rounds()
	_show_phase()
	set_process(true)

func _build_pitch() -> void:
	var container := SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(900, 600)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)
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
	var top := HBoxContainer.new()
	header.add_child(top)
	var title := Label.new()
	title.text = Localization.text("mode_live", _session.language)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	top.add_child(title)
	var player_name := Label.new()
	player_name.text = _session.player_name
	player_name.add_theme_font_size_override("font_size", 18)
	top.add_child(player_name)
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

	_feedback_panel = PanelContainer.new()
	_feedback_panel.anchor_left = 0.04
	_feedback_panel.anchor_top = 1.0
	_feedback_panel.anchor_right = 0.96
	_feedback_panel.anchor_bottom = 1.0
	_feedback_panel.offset_top = -76.0
	_feedback_panel.offset_bottom = -18.0
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.04, 0.09, 0.15, 0.84)
	panel_style.border_color = Color("#f4bd4f")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(14)
	_feedback_panel.add_theme_stylebox_override("panel", panel_style)
	_feedback_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feedback_panel)
	_feedback = Label.new()
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.add_theme_font_size_override("font_size", 17)
	_feedback.add_theme_color_override("font_color", Color.WHITE)
	_feedback_panel.add_child(_feedback)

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
	if _finished:
		return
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
	var player: Node3D = _pitch.get("player")
	if is_instance_valid(player):
		var current := _player_field_position(player)
		var next := current.move_toward(_move_target, float(ScenarioData.MATCH_SETTINGS["live_player_speed"]) * delta)
		player.position = TacticalRules.field_to_world(next, 0.0)
	if _remaining <= 0.0:
		_resolve_phase()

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
	if not pressed or point.y < 265.0 or point.y > size.y - 90.0:
		return
	var field_position := TacticalRules.touch_to_field(point, size, _pitch)
	if bool(field_position.get("valid", false)):
		_move_target = field_position["point"]
		get_viewport().set_input_as_handled()

func _show_phase() -> void:
	if _round_index >= _rounds.size():
		_finish_match()
		return
	var half_size := floori(float(ScenarioData.MATCH_SETTINGS["live_phase_count"]) / 2.0)
	if _round_index == half_size and not _half_time_shown:
		_half_time_shown = true
		_answered = true
		_halftime_remaining = float(ScenarioData.MATCH_SETTINGS["live_half_time_seconds"])
		_prompt.text = Localization.text("live_half_time", _session.language)
		_feedback.text = Localization.text("live_half_time", _session.language)
		_feedback.add_theme_color_override("font_color", Color("#ffd66b"))
		return
	_begin_phase()

func _begin_phase() -> void:
	_answered = false
	var scenario: Dictionary = _rounds[_round_index]
	_pitch["scenario"] = scenario
	_pitch["hint_visible"] = _consecutive_errors >= int(ScenarioData.MATCH_SETTINGS["hint_after_errors"])
	_pitch["show_target"] = false
	var phase_count := _rounds.size()
	var blend := float(_round_index) / maxf(float(phase_count - 1), 1.0)
	_phase_duration = lerpf(float(ScenarioData.MATCH_SETTINGS["live_time_start"]), float(ScenarioData.MATCH_SETTINGS["live_time_end"]), blend)
	TacticalRules.set_scenario_ball(_pitch, scenario, minf(_phase_duration * 0.65, 0.9))
	_remaining = _phase_duration
	_progress.max_value = _phase_duration
	_progress.value = _remaining
	var half_size := floori(float(ScenarioData.MATCH_SETTINGS["live_phase_count"]) / 2.0)
	var phase_in_half := _round_index + 1 if _round_index < half_size else _round_index - half_size + 1
	var minute := 1 + roundi(float(phase_in_half - 1) * 45.0 / maxf(float(half_size - 1), 1.0))
	if _round_index >= half_size:
		minute += 45
	_round_label.text = "%d'  ·  %d / %d" % [minute, phase_in_half, half_size]
	_score_label.text = Localization.text("live_score", _session.language) % [_team_goals, _opponent_goals]
	_prompt.text = Localization.text("your_team_has_ball" if scenario.get("state") == "open" else "other_team_has_ball", _session.language)
	_feedback.text = ""
	_feedback.add_theme_color_override("font_color", Color.WHITE)
	_markers.queue_redraw()

func _resolve_phase() -> void:
	_answered = true
	var scenario: Dictionary = _rounds[_round_index]
	var player: Node3D = _pitch.get("player")
	var field_point := _player_field_position(player) if is_instance_valid(player) else Vector2(50.0, 70.0)
	var evaluation := TacticalRules.evaluate_position(field_point, scenario, _session.team_size)
	var result := String(evaluation.get("result", "wrong"))
	var state := String(scenario.get("state", "close"))
	var tip := String(scenario.get("tip", {}).get(_session.language, ""))
	_scenario_events.append({"id": String(scenario.get("id", "")), "correct": result == "good"})
	var feedback_key := "live_good" if result == "good" else "live_close" if result == "close" else "live_wrong"
	if result == "good":
		_correct += 1
		_consecutive_errors = 0
		if state == "open" and float(scenario.get("target", [50.0, 70.0])[1]) <= 36.0:
			_team_goals += 1
			feedback_key = "live_goal"
	elif result == "wrong":
		_consecutive_errors += 1
		if state == "close" and float(scenario.get("ball", [50.0, 70.0])[1]) >= 125.0:
			_opponent_goals += 1
			feedback_key = "live_conceded"
	_pitch["show_target"] = result != "good"
	_pitch["hint_visible"] = _consecutive_errors >= int(ScenarioData.MATCH_SETTINGS["hint_after_errors"])
	_feedback.text = Localization.text(feedback_key, _session.language)
	if not tip.is_empty():
		_feedback.text += "\n" + tip
	_feedback.add_theme_color_override("font_color", Color("#9bf0b1") if result == "good" else Color("#ffd66b"))
	_score_label.text = Localization.text("live_score", _session.language) % [_team_goals, _opponent_goals]
	_markers.queue_redraw()
	_feedback_remaining = float(ScenarioData.MATCH_SETTINGS["live_feedback_seconds"])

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
		"scenario_events": _scenario_events
	})

class _MarkerOverlay extends Control:
	func _draw() -> void:
		if not is_instance_valid(get_parent()):
			return
		var mode := get_parent() as LiveMatch
		if mode == null or mode._round_index >= mode._rounds.size():
			return
		TacticalRules.draw_markers(self, mode._pitch, size, mode._rounds[mode._round_index], [], bool(mode._pitch.get("hint_visible", false)), bool(mode._pitch.get("show_target", false)), mode._session.team_size)
