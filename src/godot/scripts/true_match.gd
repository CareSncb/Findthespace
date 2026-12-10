extends Control
class_name TrueMatch

signal match_finished(report: Dictionary)

var _session: SessionData
var _rounds: Array[Dictionary] = []
var _round_index := 0
var _correct := 0
var _errors := 0
var _scenario_events: Array[Dictionary] = []
var _seconds := 0.0
var _answered := false
var _pitch: Dictionary = {}
var _hud: VBoxContainer
var _timer: ProgressBar
var _feedback: Label
var _continue: Button
var _markers: Control

func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session == null:
		return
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
	shade.color = Color(0.02, 0.06, 0.10, 0.16)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_markers = _MarkerOverlay.new()
	_markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_markers)
	_build_ui()
	_rounds = TacticalRules.create_tactical_rounds(_session.team_size, _session.position_id)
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
	var head := HBoxContainer.new()
	_hud.add_child(head)
	var title := Label.new()
	title.text = Localization.text("mode_true_match", _session.language)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	head.add_child(title)
	var player := Label.new()
	player.text = _session.player_name
	head.add_child(player)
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
	if pressed and point.y > 105.0 and point.y < size.y - 115.0:
		_submit(point, true)
		get_viewport().set_input_as_handled()

func _show_round() -> void:
	if _round_index >= _rounds.size():
		_finish()
		return
	_answered = false
	var scenario: Dictionary = _rounds[_round_index]
	TacticalRules.set_scenario_ball(_pitch, scenario)
	_pitch["scenario"] = scenario
	_pitch["hint_visible"] = false
	_pitch["show_target"] = false
	_seconds = TacticalRules.time_for_level(3, _round_index, _rounds.size())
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
			evaluation = TacticalRules.evaluate_position(field_position["point"], _rounds[_round_index], _session.team_size)
	var result := String(evaluation.get("result", "wrong"))
	var scenario: Dictionary = _rounds[_round_index]
	var tip := String(scenario.get("tip", {}).get(_session.language, ""))
	_scenario_events.append({"id": String(scenario.get("id", "")), "correct": result == "good"})
	if result == "good":
		_correct += 1
		_errors = 0
		_feedback.text = Localization.text("correct", _session.language) + "\n" + tip
		_feedback.add_theme_color_override("font_color", Color("#9bf0b1"))
	else:
		_errors += 1
		_pitch["show_target"] = true
		_pitch["hint_visible"] = true
		var message_key := "almost" if result == "close" else "too_late" if not touched else "try_again"
		_feedback.text = Localization.text(message_key, _session.language) + "\n" + tip
		if _errors >= int(ScenarioData.MATCH_SETTINGS["hint_after_errors"]):
			_feedback.text += "\n" + Localization.text("move_toward_space", _session.language)
		_feedback.add_theme_color_override("font_color", Color("#ffd66b"))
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
		var mode := get_parent() as TrueMatch
		if mode == null or mode._round_index >= mode._rounds.size():
			return
		TacticalRules.draw_markers(self, mode._pitch, size, mode._rounds[mode._round_index], [], bool(mode._pitch.get("hint_visible", false)), bool(mode._pitch.get("show_target", false)), mode._session.team_size)
