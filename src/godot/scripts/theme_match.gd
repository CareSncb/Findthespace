extends Control
class_name ThemeMatch

signal match_finished(report: Dictionary)

var _session: SessionData
var _theme_id := ""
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

func configure(session_data: SessionData, theme_id: String) -> void:
	_session = session_data
	_theme_id = theme_id

func _ready() -> void:
	if _session == null:
		return
	_build_pitch()
	_build_ui()
	_rounds = _build_rounds()
	_show_round()
	set_process(true)

func _build_pitch() -> void:
	var viewport := MangaPitch.create_view(self)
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

func _build_ui() -> void:
	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		safe.add_theme_constant_override("margin_" + edge, 20)
	add_child(safe)
	_hud = VBoxContainer.new()
	_hud.add_theme_constant_override("separation", 11)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(_hud)
	var position: Dictionary = ScenarioData.position_for(_session.team_size, _session.position_id)
	var position_name := String(position.get(_session.language, position.get("fr", "")))
	_hud.add_child(MatchAudio.create_match_header(
		_theme_title(),
		"%s  ·  %s  ·  %d" % [_session.player_name, position_name, _session.team_size]
	))
	var count := Label.new()
	count.name = "RoundCount"
	count.add_theme_font_size_override("font_size", 17)
	_hud.add_child(count)
	_prompt = Label.new()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.add_theme_font_size_override("font_size", 19)
	_prompt.add_theme_color_override("font_color", Color.WHITE)
	_hud.add_child(_prompt)
	_timer = ProgressBar.new()
	_timer.custom_minimum_size.y = 17
	_timer.show_percentage = false
	_hud.add_child(_timer)
	var instruction := Label.new()
	instruction.text = Localization.text("choose_a_ring", _session.language)
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.add_theme_font_size_override("font_size", 17)
	_hud.add_child(instruction)
	_feedback = Label.new()
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.add_theme_font_size_override("font_size", 18)
	_hud.add_child(_feedback)
	_continue = Button.new()
	_continue.text = Localization.text("continue", _session.language)
	_continue.custom_minimum_size.y = 58
	_continue.pressed.connect(_advance_round)
	_continue.visible = false
	_hud.add_child(_continue)

func _theme_title() -> String:
	var key := "theme_daily" if _theme_id == "daily" else "theme_" + _theme_id
	return Localization.text(key, _session.language)

func _build_rounds() -> Array[Dictionary]:
	if _theme_id == "weak":
		var weak_pool := ScenarioData.weak_scenarios_for(_session.team_size, _session.position_id, _session.scenario_misses_for_active_player())
		var weak_rounds: Array[Dictionary] = []
		if weak_pool.is_empty():
			return weak_rounds
		for index in range(int(ScenarioData.MATCH_SETTINGS["theme_situation_count"])):
			weak_rounds.append(weak_pool[index % weak_pool.size()])
		return weak_rounds
	if _theme_id != "daily":
		var pool := ScenarioData.thematic_scenarios_for(_session.team_size, _session.position_id, _theme_id)
		pool.shuffle()
		var rounds: Array[Dictionary] = []
		for index in range(int(ScenarioData.MATCH_SETTINGS["theme_situation_count"])):
			rounds.append(pool[index % pool.size()])
		return rounds
	return _build_daily_rounds()

func _build_daily_rounds() -> Array[Dictionary]:
	var pool := ScenarioData.tactical_scenarios_for(_session.team_size, _session.position_id)
	var open_pool: Array[Dictionary] = []
	var close_pool: Array[Dictionary] = []
	for scenario: Dictionary in pool:
		if String(scenario.get("state", "")) == "open":
			open_pool.append(scenario)
		else:
			close_pool.append(scenario)
	var date := Time.get_date_dict_from_system()
	var seed_value := int(date.year) * 10000 + int(date.month) * 100 + int(date.day) + _session.team_size * 101
	var role := String(ScenarioData.position_for(_session.team_size, _session.position_id).get("role", "CM"))
	for character in role.to_utf8_buffer():
		seed_value = seed_value * 31 + int(character)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var open_count := floori(float(ScenarioData.MATCH_SETTINGS["theme_situation_count"]) / 2.0)
	var state_order: Array[String] = []
	for index in range(open_count):
		state_order.append("open")
		state_order.append("close")
	if rng.randi_range(0, 1) == 1:
		state_order.reverse()
	var rounds: Array[Dictionary] = []
	for state in state_order:
		var options := open_pool if state == "open" else close_pool
		var source := options if not options.is_empty() else pool
		rounds.append(source[rng.randi_range(0, source.size() - 1)])
	return rounds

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
		_finish_match()
		return
	_answered = false
	var scenario := _rounds[_round_index]
	_options = TacticalRules.ring_options(scenario)
	TacticalRules.set_scenario_ball(_pitch, scenario)
	_pitch["scenario"] = scenario
	_pitch["options"] = _options
	_pitch["hint_visible"] = _errors >= int(ScenarioData.MATCH_SETTINGS["hint_after_errors"])
	_pitch["show_target"] = false
	var count := int(ScenarioData.MATCH_SETTINGS["theme_situation_count"])
	var blend := float(_round_index) / maxf(float(count - 1), 1.0)
	_seconds = lerpf(float(ScenarioData.MATCH_SETTINGS["theme_time_start"]), float(ScenarioData.MATCH_SETTINGS["theme_time_end"]), blend)
	_decision_started_ms = Time.get_ticks_msec()
	_timer.max_value = _seconds
	_timer.value = _seconds
	_hud.get_node("RoundCount").text = Localization.text("situation_count", _session.language) % [_round_index + 1, count]
	_prompt.text = Localization.text("your_team_has_ball" if scenario.get("state") == "open" else "other_team_has_ball", _session.language)
	_feedback.text = ""
	_continue.visible = false
	_markers.queue_redraw()

func _submit(index: int) -> void:
	if _answered:
		return
	_answered = true
	var scenario: Dictionary = _rounds[_round_index]
	var is_correct := index >= 0 and bool(_options[index].get("correct", false))
	var tip := String(scenario.get("tip", {}).get(_session.language, ""))
	_scenario_events.append({"id": String(scenario.get("id", "")), "state": String(scenario.get("state", "")), "correct": is_correct, "response_ms": maxi(0, Time.get_ticks_msec() - _decision_started_ms) if index >= 0 else -1})
	if is_correct:
		MatchAudio.play_correct()
		_correct += 1
		_errors = 0
		_feedback.text = Localization.text("correct", _session.language) + "\n" + tip
		_feedback.add_theme_color_override("font_color", Color("#9bf0b1"))
	else:
		MatchAudio.play_miss()
		_errors += 1
		_pitch["show_target"] = true
		_pitch["hint_visible"] = _errors >= int(ScenarioData.MATCH_SETTINGS["hint_after_errors"])
		if index >= 0 and _options[index].has("tip"):
			tip = String((_options[index]["tip"] as Dictionary).get(_session.language, tip))
		_feedback.text = Localization.text("almost" if index >= 0 else "too_late", _session.language) + "\n" + tip
		if _pitch["hint_visible"]:
			_feedback.text += "\n" + Localization.text("move_toward_space", _session.language)
		_feedback.add_theme_color_override("font_color", Color("#ffd66b"))
	MatchAudio.speak(_feedback.text, _session.language)
	_markers.queue_redraw()
	_continue.visible = true

func _advance_round() -> void:
	_round_index += 1
	_show_round()

func _finish_match() -> void:
	var total := _rounds.size()
	var accuracy := float(_correct) / maxf(float(total), 1.0)
	match_finished.emit({
		"correct": _correct,
		"total": total,
		"accuracy": accuracy,
		"stars": 3 if accuracy >= float(ScenarioData.MATCH_SETTINGS["three_star_accuracy"]) else 0,
		"training_id": "%s:%d:%s" % [_theme_id, _session.team_size, _session.position_id],
		"scenario_events": _scenario_events
	})

class _MarkerOverlay extends Control:
	func _draw() -> void:
		if not is_instance_valid(get_parent()):
			return
		var mode := get_parent() as ThemeMatch
		if mode == null or mode._round_index >= mode._rounds.size():
			return
		TacticalRules.draw_markers(self, mode._pitch, size, mode._rounds[mode._round_index], mode._options, bool(mode._pitch.get("hint_visible", false)), bool(mode._pitch.get("show_target", false)), mode._session.team_size)
