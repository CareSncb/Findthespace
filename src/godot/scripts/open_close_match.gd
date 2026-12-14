extends Control
class_name OpenCloseMatch

signal match_finished(report: Dictionary)

var _session: SessionData
var _rounds: Array[Dictionary] = []
var _round_index: int = 0
var _correct_count: int = 0
var _scenario_events: Array[Dictionary] = []
var _decision_started_ms := 0
var _remaining_seconds: float = 0.0
var _answered: bool = false
var _question_label: Label
var _progress_label: Label
var _timer_label: Label
var _timer_bar: ProgressBar
var _answer_row: HBoxContainer
var _feedback_panel: PanelContainer
var _feedback_title: Label
var _feedback_text: Label
var _continue_button: Button
var _ball_marker: Node3D

## Receive the shared player session before this screen enters the scene tree.
func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session == null:
		return
	_build_pitch()
	_build_interface()
	_rounds = ScenarioData.create_open_close_rounds()
	_show_round()
	set_process(true)

func _process(delta: float) -> void:
	if _answered or _rounds.is_empty():
		return
	_remaining_seconds = maxf(0.0, _remaining_seconds - delta)
	_timer_bar.value = _remaining_seconds
	_timer_label.text = "%.1f s" % _remaining_seconds
	if _remaining_seconds <= 0.0:
		_answer("")

func _build_pitch() -> void:
	var viewport := MangaPitch.create_view(self)

	# Manga stadium and named teams (the child's avatar at its position).
	var pitch := MangaPitch.build(viewport, _session, {})
	_ball_marker = pitch["ball"]
	_ball_marker.position = Vector3(0.0, MangaPitch.ball_radius(), 0.0)

func _build_interface() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margin.add_child(layout)

	var position: Dictionary = ScenarioData.position_for(_session.team_size, _session.position_id)
	var position_name := String(position.get(_session.language, position.get("fr", "")))
	layout.add_child(MatchAudio.create_match_header(
		Localization.text("match_title", _session.language),
		"%s  ·  %s  ·  %d" % [_session.player_name, position_name, _session.team_size]
	))

	var instruction := Label.new()
	instruction.text = Localization.text("match_instructions", _session.language)
	instruction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.add_theme_font_size_override("font_size", 18)
	layout.add_child(instruction)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 12)
	layout.add_child(status_row)
	_progress_label = Label.new()
	_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_label.add_theme_font_size_override("font_size", 18)
	status_row.add_child(_progress_label)
	_timer_bar = ProgressBar.new()
	_timer_bar.custom_minimum_size = Vector2(100, 24)
	_timer_bar.show_percentage = false
	_timer_bar.max_value = float(ScenarioData.MATCH_SETTINGS["decision_time_seconds"])
	status_row.add_child(_timer_bar)
	_timer_label = Label.new()
	_timer_label.custom_minimum_size.x = 64
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_timer_label.add_theme_font_size_override("font_size", 18)
	status_row.add_child(_timer_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)

	_question_label = Label.new()
	_question_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_question_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_question_label.add_theme_font_size_override("font_size", question_font_size_for_height(get_viewport_rect().size.y))
	_question_label.add_theme_color_override("font_color", Color.WHITE)
	layout.add_child(_question_label)

	_answer_row = HBoxContainer.new()
	_answer_row.add_theme_constant_override("separation", 16)
	_answer_row.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(_answer_row)
	var open_button := _action_button(Localization.text("open_action", _session.language), Color("#b94b34"))
	open_button.pressed.connect(func() -> void: _answer("open"))
	_answer_row.add_child(open_button)
	var close_button := _action_button(Localization.text("close_action", _session.language), Color("#23568b"))
	close_button.pressed.connect(func() -> void: _answer("close"))
	_answer_row.add_child(close_button)

	_feedback_panel = PanelContainer.new()
	_feedback_panel.visible = false
	_feedback_panel.add_theme_stylebox_override("panel", _feedback_style())
	layout.add_child(_feedback_panel)
	var feedback_content := VBoxContainer.new()
	feedback_content.add_theme_constant_override("separation", 10)
	_feedback_panel.add_child(feedback_content)
	_feedback_title = Label.new()
	_feedback_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_title.add_theme_font_size_override("font_size", 24)
	feedback_content.add_child(_feedback_title)
	_feedback_text = Label.new()
	_feedback_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_text.add_theme_font_size_override("font_size", 20)
	feedback_content.add_child(_feedback_text)
	_continue_button = _action_button(Localization.text("continue", _session.language), Color("#17334b"))
	_continue_button.pressed.connect(_advance_round)
	feedback_content.add_child(_continue_button)

func _action_button(caption: String, color: Color) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 68)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MangaUi.style_button(button, color, 26)
	return button

func _feedback_style() -> StyleBoxFlat:
	var style := MangaUi.panel_style(Color("#0b1c2ef0"), 16, 4)
	style.content_margin_left = 18.0
	style.content_margin_top = 14.0
	style.content_margin_right = 18.0
	style.content_margin_bottom = 14.0
	return style

func _show_round() -> void:
	if _round_index >= _rounds.size():
		_finish_match()
		return
	_answered = false
	_remaining_seconds = float(ScenarioData.MATCH_SETTINGS["decision_time_seconds"])
	_decision_started_ms = Time.get_ticks_msec()
	_timer_bar.max_value = _remaining_seconds
	_timer_bar.value = _remaining_seconds
	_timer_label.text = "%.1f s" % _remaining_seconds
	_progress_label.text = Localization.text("situation_count", _session.language) % [_round_index + 1, _rounds.size()]
	var team_has_ball := bool(_rounds[_round_index].get("team_has_ball", false))
	_question_label.text = Localization.text("your_team_has_ball" if team_has_ball else "other_team_has_ball", _session.language)
	_answer_row.visible = true
	_feedback_panel.visible = false
	var ball_target := Vector3(-12.0 if team_has_ball else 12.0, MangaPitch.ball_radius(), -2.0 if team_has_ball else 2.0)
	if _round_index > 0:
		MatchAudio.play_ball()
		var pass_tween := _ball_marker.create_tween().set_parallel(true)
		pass_tween.tween_property(_ball_marker, "position", ball_target, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		pass_tween.tween_property(_ball_marker, "rotation", _ball_marker.rotation + Vector3(TAU, 0.0, TAU), 0.36).set_trans(Tween.TRANS_LINEAR)
	else:
		_ball_marker.position = ball_target

func _answer(action: String) -> void:
	if _answered:
		return
	_answered = true
	var team_has_ball := bool(_rounds[_round_index].get("team_has_ball", false))
	var expected_action := "open" if team_has_ball else "close"
	var correct := action == expected_action
	_scenario_events.append({"id": "", "state": "open" if team_has_ball else "close", "correct": correct, "response_ms": maxi(0, Time.get_ticks_msec() - _decision_started_ms) if not action.is_empty() else -1})
	if correct:
		MatchAudio.play_correct()
		_correct_count += 1
		_feedback_title.text = Localization.text("correct", _session.language)
		_feedback_title.add_theme_color_override("font_color", Color("#9bf0b1"))
	else:
		MatchAudio.play_miss()
		_feedback_title.text = Localization.text("too_late" if action.is_empty() else "try_again", _session.language)
		_feedback_title.add_theme_color_override("font_color", Color("#ffd66b"))
	var role_tip := ScenarioData.feedback_for(_session.position_id, _session.team_size, _session.language, team_has_ball)
	if correct:
		_feedback_text.text = role_tip
	else:
		var expected_label_key := "open_action" if expected_action == "open" else "close_action"
		var correction := Localization.text("correct_choice", _session.language) % Localization.text(expected_label_key, _session.language)
		_feedback_text.text = correction + "\n" + role_tip
	_answer_row.visible = false
	_feedback_panel.visible = true
	MatchAudio.speak(_feedback_title.text + ". " + _feedback_text.text, _session.language)
	_continue_button.grab_focus()

func _advance_round() -> void:
	_round_index += 1
	_show_round()

func _finish_match() -> void:
	var total := _rounds.size()
	var accuracy := float(_correct_count) / maxf(float(total), 1.0)
	var stars := 3 if accuracy >= float(ScenarioData.MATCH_SETTINGS["three_star_accuracy"]) else 0
	match_finished.emit({"correct": _correct_count, "total": total, "accuracy": accuracy, "stars": stars, "scenario_events": _scenario_events})

static func question_font_size_for_height(viewport_height: float) -> int:
	return roundi(clampf(viewport_height * 0.034, 24.0, 30.0))
