extends Control
class_name TrueMatch

signal match_finished(report: Dictionary)

var _session: SessionData
var _rounds: Array[Dictionary] = []
var _round_index := 0
var _correct := 0
var _errors := 0
var _scenario_events: Array[Dictionary] = []
var _decision_started_ms := 0
var _seconds := 0.0
var _answered := false
var _pitch: Dictionary = {}
var _hud: VBoxContainer
var _timer: ProgressBar
var _feedback: Label
var _continue: Button
var _markers: Control
var _coach_series: Dictionary = {}

func configure_coach_series(session_data: SessionData, series: Dictionary) -> void:
	_session = session_data
	_coach_series = series.duplicate(true)

func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session == null:
		return
	var viewport := MangaPitch.create_view(self)
	var opening_scenario: Dictionary = {}
	if not _coach_series.is_empty():
		var opening_rounds := CoachSeriesData.to_scenarios(_coach_series)
		if not opening_rounds.is_empty():
			opening_scenario = opening_rounds[0]
	_pitch = TacticalRules.build_pitch(viewport, _session, opening_scenario)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.06, 0.10, 0.16)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_markers = _MarkerOverlay.new()
	_markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_markers)
	_build_ui()
	_rounds = CoachSeriesData.to_scenarios(_coach_series) if not _coach_series.is_empty() else TacticalRules.create_tactical_rounds(_session.team_size, _session.position_id)
	_show_round()
	set_process(true)

func _build_ui() -> void:
	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		safe.add_theme_constant_override("margin_" + edge, 20)
	add_child(safe)
	_hud = VBoxContainer.new()
	_hud.add_theme_constant_override("separation", 10)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(_hud)
	var position: Dictionary = ScenarioData.position_for(_session.team_size, _session.position_id)
	var position_name := String(position.get(_session.language, position.get("fr", "")))
	var match_title := String(_coach_series.get("title", "")) if not _coach_series.is_empty() else Localization.text("mode_true_match", _session.language)
	_hud.add_child(MatchAudio.create_match_header(
		match_title,
		"%s  ·  %s  ·  %d" % [_session.player_name, position_name, _session.team_size]
	))
	var count := Label.new()
	count.name = "RoundCount"
	_hud.add_child(count)
	var instruction := Label.new()
	instruction.text = Localization.text("touch_your_place", _session.language)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.add_theme_font_size_override("font_size", 20)
	_hud.add_child(instruction)
	_timer = ProgressBar.new()
	_timer.custom_minimum_size.y = 18
	_timer.show_percentage = false
	_hud.add_child(_timer)
	_feedback = Label.new()
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.add_theme_font_size_override("font_size", 19)
	_hud.add_child(_feedback)
	_continue = Button.new()
	_continue.text = Localization.text("continue", _session.language)
	_continue.custom_minimum_size.y = 58
	_continue.pressed.connect(_advance)
	_continue.visible = false
	_hud.add_child(_continue)

func _process(delta: float) -> void:
	if _answered or _rounds.is_empty():
		return
	_seconds = maxf(0.0, _seconds - delta)
	_timer.value = _seconds
	if _seconds <= 0.0:
		_submit(Vector2(-1, -1), false)

func _input(event: InputEvent) -> void:
	if _answered or _round_index >= _rounds.size():
		return
	var point := Vector2.ZERO
	var pressed := false
	if event is InputEventScreenTouch and event.pressed:
		point = event.position
		pressed = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		point = event.position
		pressed = true
	if pressed and point.y > 105.0 and point.y < size.y - 115.0 and not MatchAudio.is_over_header(self, point):
		_submit(point, true)
		get_viewport().set_input_as_handled()

func _show_round() -> void:
	if _round_index >= _rounds.size():
		_finish()
		return
	_answered = false
	var scenario: Dictionary = _rounds[_round_index]
	TacticalRules.set_scenario_players(_pitch, _session, scenario)
	TacticalRules.set_scenario_ball(_pitch, scenario)
	_pitch["scenario"] = scenario
	_pitch["hint_visible"] = false
	_pitch["show_target"] = false
	_seconds = TacticalRules.time_for_level(3, _round_index, _rounds.size())
	_decision_started_ms = Time.get_ticks_msec()
	_timer.max_value = _seconds
	_timer.value = _seconds
	_hud.get_node("RoundCount").text = Localization.text("situation_count", _session.language) % [_round_index + 1, _rounds.size()]
	_feedback.text = Localization.text("your_team_has_ball" if scenario.get("state") == "open" else "other_team_has_ball", _session.language)
	_continue.visible = false
	_markers.queue_redraw()

func _submit(screen_point: Vector2, touched: bool) -> void:
	if _answered:
		return
	_answered = true
	var evaluation := {"result": "wrong", "target": Vector2(50, 70)}
	if touched:
		var field_position := TacticalRules.touch_to_field(screen_point, size, _pitch)
		if bool(field_position.get("valid", false)):
			evaluation = TacticalRules.evaluate_position(field_position["point"], _rounds[_round_index], _active_team_size())
	var result := String(evaluation.get("result", "wrong"))
	var scenario: Dictionary = _rounds[_round_index]
	# The advice for this exact place (WebRules.judge), else the moment's own.
	var tip := String((evaluation.get("tip", scenario.get("tip", {})) as Dictionary).get(_session.language, ""))
	_scenario_events.append({"id": String(scenario.get("id", "")), "state": String(scenario.get("state", "")), "correct": result == "good", "response_ms": maxi(0, Time.get_ticks_msec() - _decision_started_ms) if touched else -1})
	if result == "good":
		MatchAudio.play_correct()
		_correct += 1
		_errors = 0
		_feedback.text = Localization.text("correct", _session.language) + "\n" + tip
		_feedback.add_theme_color_override("font_color", Color("#9bf0b1"))
	else:
		MatchAudio.play_miss()
		_errors += 1
		_pitch["show_target"] = true
		_pitch["hint_visible"] = true
		var message_key := "almost" if result == "close" else "too_late" if not touched else "try_again"
		_feedback.text = Localization.text(message_key, _session.language) + "\n" + tip
		if _errors >= int(ScenarioData.MATCH_SETTINGS["hint_after_errors"]):
			_feedback.text += "\n" + Localization.text("move_toward_space", _session.language)
		_feedback.add_theme_color_override("font_color", Color("#ffd66b"))
	MatchAudio.speak(_feedback.text, _session.language)
	_markers.queue_redraw()
	_continue.visible = true

func _advance() -> void:
	_round_index += 1
	_show_round()

func _finish() -> void:
	var accuracy := float(_correct) / maxf(float(_rounds.size()), 1.0)
	var report := {"correct": _correct, "total": _rounds.size(), "accuracy": accuracy, "stars": ScenarioData.stars_for_accuracy(accuracy), "scenario_events": _scenario_events}
	if not _coach_series.is_empty():
		report["coach_series_id"] = String(_coach_series.get("id", ""))
	match_finished.emit(report)

func _active_team_size() -> int:
	return int(_coach_series.get("team_size", _session.team_size)) if not _coach_series.is_empty() else _session.team_size

class _MarkerOverlay extends Control:
	func _draw() -> void:
		if not is_instance_valid(get_parent()):
			return
		var mode := get_parent() as TrueMatch
		if mode == null or mode._round_index >= mode._rounds.size():
			return
		TacticalRules.draw_markers(self, mode._pitch, size, mode._rounds[mode._round_index], [], bool(mode._pitch.get("hint_visible", false)), bool(mode._pitch.get("show_target", false)), mode._session.team_size)
