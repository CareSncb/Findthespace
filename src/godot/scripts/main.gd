extends Control

const PROFILE_SCENE: PackedScene = preload("res://src/godot/scenes/profile_setup.tscn")
const PLAYER_SELECT_SCENE: PackedScene = preload("res://src/godot/scenes/player_select.tscn")
const MATCH_SCENE: PackedScene = preload("res://src/godot/scenes/open_close_match.tscn")
const HUB_SCENE: PackedScene = preload("res://src/godot/scenes/match_hub.tscn")
const CHOOSE_SCENE: PackedScene = preload("res://src/godot/scenes/choose_position_match.tscn")
const TRUE_MATCH_SCENE: PackedScene = preload("res://src/godot/scenes/true_match.tscn")
const LIVE_MATCH_SCENE: PackedScene = preload("res://src/godot/scenes/live_match.tscn")
const TRAINING_HUB_SCENE: PackedScene = preload("res://src/godot/scenes/training_hub.tscn")
const THEME_MATCH_SCENE: PackedScene = preload("res://src/godot/scenes/theme_match.tscn")

var _session: SessionData = SessionData.new()
var _current_screen: Control
var _last_mode: String = "open_close"

func _ready() -> void:
	_session.load_profile()
	if _session.has_profiles():
		_show_player_select()
	else:
		_create_profile()

func _clear_screen() -> void:
	if _current_screen != null:
		_current_screen.queue_free()
		_current_screen = null

func _show_player_select() -> void:
	_clear_screen()
	var screen := PLAYER_SELECT_SCENE.instantiate() as PlayerSelect
	screen.configure(_session)
	screen.profile_selected.connect(_on_profile_selected)
	screen.new_profile_requested.connect(_create_profile)
	screen.edit_profile_requested.connect(_edit_profile)
	_current_screen = screen
	add_child(screen)

func _create_profile() -> void:
	_session.prepare_new_profile()
	_show_profile(true)

func _edit_profile(profile_id: String) -> void:
	if _session.select_profile(profile_id):
		_show_profile(false)

func _on_profile_selected(profile_id: String) -> void:
	if _session.select_profile(profile_id):
		_show_hub()

func _show_profile(is_new_profile: bool = false) -> void:
	_clear_screen()
	var screen := PROFILE_SCENE.instantiate() as ProfileSetup
	screen.configure(_session, is_new_profile)
	screen.profile_ready.connect(_on_profile_ready)
	screen.profile_cancelled.connect(_show_player_select)
	_current_screen = screen
	add_child(screen)

func _show_match() -> void:
	_start_mode(_last_mode)

func _show_training_hub() -> void:
	_clear_screen()
	var screen := TRAINING_HUB_SCENE.instantiate() as TrainingHub
	screen.configure(_session)
	screen.theme_selected.connect(_start_training_theme)
	screen.back_requested.connect(_show_hub)
	_current_screen = screen
	add_child(screen)

func _start_training_theme(theme_id: String) -> void:
	_start_mode("theme:" + theme_id)

func _show_hub() -> void:
	_clear_screen()
	var screen := HUB_SCENE.instantiate() as MatchHub
	screen.configure(_session)
	screen.mode_selected.connect(_start_mode)
	screen.profile_requested.connect(_show_player_select)
	_current_screen = screen
	add_child(screen)

func _start_mode(mode: String) -> void:
	_last_mode = mode
	_clear_screen()
	if mode == "training":
		_show_training_hub()
		return
	if mode.begins_with("theme:"):
		var training_match := THEME_MATCH_SCENE.instantiate() as ThemeMatch
		training_match.configure(_session, mode.trim_prefix("theme:"))
		training_match.match_finished.connect(_on_match_finished)
		_current_screen = training_match
		add_child(training_match)
		return
	var screen: Control
	match mode:
		"live":
			screen = LIVE_MATCH_SCENE.instantiate() as LiveMatch
		"choose_place":
			screen = CHOOSE_SCENE.instantiate() as ChoosePositionMatch
		"true_match":
			screen = TRUE_MATCH_SCENE.instantiate() as TrueMatch
		_:
			screen = MATCH_SCENE.instantiate() as OpenCloseMatch
	screen.configure(_session)
	screen.match_finished.connect(_on_match_finished)
	_current_screen = screen
	add_child(screen)

func _on_profile_ready() -> void:
	_session.save_profile()
	_show_hub()

func _on_match_finished(report: Dictionary) -> void:
	for event: Dictionary in report.get("scenario_events", []):
		_session.record_scenario_result(String(event.get("id", "")), bool(event.get("correct", false)))
	if report.has("training_id"):
		_session.record_training(String(report["training_id"]), report)
	_session.record_match(report)
	_session.save_profile()
	_show_result(report)

func _show_result(report: Dictionary) -> void:
	_clear_screen()
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color("#071321")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(background)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	screen.add_child(scroll)
	var outer_margin := MarginContainer.new()
	outer_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_margin.add_theme_constant_override("margin_left", 22)
	outer_margin.add_theme_constant_override("margin_top", 22)
	outer_margin.add_theme_constant_override("margin_right", 22)
	outer_margin.add_theme_constant_override("margin_bottom", 22)
	scroll.add_child(outer_margin)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _result_panel_style())
	outer_margin.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 20)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(content)

	var language := _session.language
	var correct := int(report.get("correct", 0))
	var total := int(report.get("total", ScenarioData.MATCH_SETTINGS["situation_count"]))
	var accuracy := float(correct) / maxf(float(total), 1.0)
	var title := Label.new()
	title.text = Localization.text("result_title", language) % _session.player_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	content.add_child(title)

	var score := Label.new()
	score.text = Localization.text("result_score", language) % [correct, total]
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_theme_font_size_override("font_size", 24)
	content.add_child(score)
	if report.has("team_goals"):
		var live_score := Label.new()
		live_score.text = Localization.text("live_result_score", language) % [int(report["team_goals"]), int(report["opponent_goals"])]
		live_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		live_score.add_theme_font_size_override("font_size", 26)
		live_score.add_theme_color_override("font_color", Color("#9bf0b1"))
		content.add_child(live_score)

	var lesson := Label.new()
	lesson.text = Localization.text("three_stars", language) if accuracy >= float(ScenarioData.MATCH_SETTINGS["three_star_accuracy"]) else Localization.text("keep_practicing", language)
	lesson.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lesson.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lesson.add_theme_font_size_override("font_size", 22)
	content.add_child(lesson)

	var replay := _result_button(Localization.text("play_again", language), Color("#b94b34"))
	replay.pressed.connect(_show_match)
	content.add_child(replay)
	var back_key := "back_to_training" if report.has("training_id") else "back_to_modes"
	var back := _result_button(Localization.text(back_key, language), Color("#245b48"))
	if report.has("training_id"):
		back.pressed.connect(_show_training_hub)
	else:
		back.pressed.connect(_show_hub)
	content.add_child(back)
	var change_player := _result_button(Localization.text("change_player", language), Color("#17334b"))
	change_player.pressed.connect(_show_player_select)
	content.add_child(change_player)
	_current_screen = screen
	add_child(screen)

func _result_button(caption: String, color: Color) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 64
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", Color.WHITE)
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(12)
	button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = color.lightened(0.13)
	button.add_theme_stylebox_override("hover", hover)
	return button

func _result_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0d2033")
	style.border_color = Color("#f4bd4f")
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	return style
