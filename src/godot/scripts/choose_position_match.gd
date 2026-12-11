extends Control
class_name ChoosePositionMatch

signal match_finished(report: Dictionary)

var _session: SessionData
var _rounds: Array[Dictionary] = []
var _options: Array[Dictionary] = []
var _round_index := 0
var _correct := 0
var _errors := 0
var _scenario_events: Array[Dictionary] = []
var _decision_started_ms := 0
var _seconds := 0.0
var _answered := false
var _pitch: Dictionary = {}
var _hud: VBoxContainer
var _prompt: Label
var _timer: ProgressBar
var _feedback: Label
var _continue: Button
var _markers: Control

func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session == null:
		return
	_build_pitch()
	_build_ui()
	_rounds = TacticalRules.create_tactical_rounds(_session.team_size, _session.position_id)
	_show_round()
	set_process(true)

func _build_pitch() -> void:
	var viewport := MangaPitch.create_view(self)
	_pitch = TacticalRules.build_pitch(viewport, _session, {})
	_markers = _MarkerOverlay.new()
	_markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_markers)

func _build_ui() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.06, 0.10, 0.16)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		safe.add_theme_constant_override("margin_" + edge, 20)
	add_child(safe)
	_hud = VBoxContainer.new()
	_hud.add_theme_constant_override("separation", 12)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(_hud)
	var position: Dictionary = ScenarioData.position_for(_session.team_size, _session.position_id)
	var position_name := String(position.get(_session.language, position.get("fr", "")))
	_hud.add_child(MatchAudio.create_match_header(
		Localization.text("mode_choose_place", _session.language),
		"%s  ·  %s  ·  %d" % [_session.player_name, position_name, _session.team_size]
	))
	var count := Label.new()
	count.name = "RoundCount"
	count.add_theme_font_size_override("font_size", 17)
	_hud.add_child(count)
	_prompt = Label.new()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.add_theme_font_size_override("font_size", 20)
	_prompt.add_theme_color_override("font_color", Color.WHITE)
	_hud.add_child(_prompt)
	_timer = ProgressBar.new()
	_timer.custom_minimum_size.y = 18
	_timer.show_percentage = false
	_hud.add_child(_timer)
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	_hud.add_child(footer)
	var touch_label := Label.new()
	touch_label.text = Localization.text("choose_a_ring", _session.language)
	touch_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	touch_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	touch_label.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(touch_label)
	_feedback = Label.new()
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.add_theme_font_size_override("font_size", 19)
	_hud.add_child(_feedback)
	_continue = Button.new()
	_continue.text = Localization.text("continue", _session.language)
	_continue.custom_minimum_size = Vector2(0, 58)
	_continue.pressed.connect(_advance)
	_continue.visible = false
	_hud.add_child(_continue)

func _process(delta: float) -> void:
	if _answered or _rounds.is_empty():
		return
	_seconds = maxf(0.0, _seconds - delta)
	_timer.value = _seconds
	if _seconds <= 0.0:
		_submit(-1)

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
	if not pressed or MatchAudio.is_over_header(self, point):
		return
	for index in range(_options.size()):
		var screen_point := _screen_for(_options[index]["point"])
		if screen_point.distance_to(point) < 44.0:
			_submit(index)
			get_viewport().set_input_as_handled()
			return

func _screen_for(field_point: Vector2) -> Vector2:
	var camera: Camera3D = _pitch.get("camera")
	var viewport: SubViewport = _pitch.get("viewport")
	if camera == null or viewport == null:
		return Vector2(-1000, -1000)
	return camera.unproject_position(TacticalRules.field_to_world(field_point, 0.35)) * (size / Vector2(viewport.size))

func _show_round() -> void:
	if _round_index >= _rounds.size():
		_finish()
		return
	_answered = false
	var scenario := _rounds[_round_index]
	_options = TacticalRules.ring_options(scenario)
	TacticalRules.set_scenario_ball(_pitch, scenario)
	_pitch["scenario"] = scenario
	_pitch["options"] = _options
	_pitch["hint_visible"] = false
	_pitch["show_target"] = false
	_seconds = TacticalRules.time_for_level(2, _round_index, _rounds.size())
	_decision_started_ms = Time.get_ticks_msec()
	_timer.max_value = _seconds
	_timer.value = _seconds
	_hud.get_node("RoundCount").text = Localization.text("situation_count", _session.language) % [_round_index + 1, _rounds.size()]
	_prompt.text = Localization.text("your_team_has_ball" if scenario.get("state") == "open" else "other_team_has_ball", _session.language)
	_feedback.text = ""
	_continue.visible = false
	_markers.queue_redraw()

func _submit(index: int) -> void:
	if _answered:
		return
	_answered = true
	var scenario: Dictionary = _rounds[_round_index]
	var correct := index >= 0 and bool(_options[index].get("correct", false))
	_scenario_events.append({"id": String(scenario.get("id", "")), "state": String(scenario.get("state", "")), "correct": correct, "response_ms": maxi(0, Time.get_ticks_msec() - _decision_started_ms) if index >= 0 else -1})
	if correct:
		MatchAudio.play_correct()
		_correct += 1
		_errors = 0
		_feedback.text = Localization.text("correct", _session.language) + "\n" + String(scenario.get("tip", {}).get(_session.language, ""))
		_feedback.add_theme_color_override("font_color", Color("#9bf0b1"))
	else:
		MatchAudio.play_miss()
		_errors += 1
		_pitch["show_target"] = true
		_pitch["hint_visible"] = true
		var hint_key := "almost" if index >= 0 else "too_late"
		# The web game explains each wrong ring with its own advice.
		var wrong_tip: Dictionary = _options[index].get("tip", scenario.get("tip", {})) if index >= 0 else scenario.get("tip", {})
		_feedback.text = Localization.text(hint_key, _session.language) + "\n" + String(wrong_tip.get(_session.language, ""))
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
	match_finished.emit({"correct": _correct, "total": _rounds.size(), "accuracy": accuracy, "stars": 3 if accuracy >= float(ScenarioData.MATCH_SETTINGS["three_star_accuracy"]) else 0, "scenario_events": _scenario_events})

class _MarkerOverlay extends Control:
	func _draw() -> void:
		if not is_instance_valid(get_parent()):
			return
		var mode := get_parent() as ChoosePositionMatch
		if mode == null or mode._round_index >= mode._rounds.size():
			return
		TacticalRules.draw_markers(self, mode._pitch, size, mode._rounds[mode._round_index], mode._options, bool(mode._pitch.get("hint_visible", false)), bool(mode._pitch.get("show_target", false)), mode._session.team_size)
