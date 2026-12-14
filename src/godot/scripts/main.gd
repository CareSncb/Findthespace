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
const PROGRESS_SCENE: PackedScene = preload("res://src/godot/scenes/progress_dashboard.tscn")
const PARENT_SCENE: PackedScene = preload("res://src/godot/scenes/parent_dashboard.tscn")
const COACH_SCENE: PackedScene = preload("res://src/godot/scenes/coach_series_hub.tscn")

var _session: SessionData = SessionData.new()
var _current_screen: Control
var _last_mode: String = "open_close"
var _quit_overlay: Control

func _ready() -> void:
	MangaUi.watch_tree(get_tree())
	add_child(TouchScroll.new())
	MatchAudio.quit_requested.connect(_confirm_quit)
	_session.load_profile()
	if _session.has_profiles():
		_show_player_select()
	else:
		_create_profile()

func _clear_screen() -> void:
	if is_instance_valid(_quit_overlay):
		_quit_overlay.queue_free()
		_quit_overlay = null
	if _current_screen != null:
		_current_screen.queue_free()
		_current_screen = null

func _present_screen(screen: Control) -> void:
	screen.modulate.a = 0.0
	_current_screen = screen
	add_child(screen)
	call_deferred("_apply_safe_area", screen)
	for node in screen.find_children("*", "Button", true, false):
		var button := node as Button
		if button != null:
			button.pressed.connect(MatchAudio.play_tap)
	# Manga page turn: the new screen slides in fast from the right.
	# The tween belongs to the screen, so it stops if the screen is closed early.
	var arrive := screen.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	arrive.tween_property(screen, "modulate:a", 1.0, 0.2)
	arrive.tween_property(screen, "offset_left", 0.0, 0.26).from(48.0)
	arrive.tween_property(screen, "offset_right", 0.0, 0.26).from(48.0)

## The ✕ of a match: the match pauses and a box asks to continue or leave.
## Leaving goes back to the menu; the match is not recorded.
func _confirm_quit() -> void:
	if _current_screen == null or is_instance_valid(_quit_overlay):
		return
	_current_screen.process_mode = Node.PROCESS_MODE_DISABLED
	var time_scale := Engine.time_scale
	Engine.time_scale = 1.0
	DisplayServer.tts_stop()
	var language := _session.language
	_quit_overlay = Control.new()
	_quit_overlay.name = "QuitOverlay"
	_quit_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_quit_overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_quit_overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_quit_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 320.0
	var style := MangaUi.panel_style(MangaUi.PAPER, 16, 4)
	style.content_margin_left = 22.0
	style.content_margin_right = 22.0
	style.content_margin_top = 20.0
	style.content_margin_bottom = 20.0
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var title := Label.new()
	title.text = Localization.text("quit_match_title", language)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", MangaUi.HEADLINE_FONT)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", MangaUi.INK)
	box.add_child(title)
	var note := Label.new()
	note.text = Localization.text("quit_match_note", language)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 17)
	note.add_theme_color_override("font_color", MangaUi.INK)
	box.add_child(note)
	var stay := _result_button(Localization.text("quit_continue", language), Color("#1f7a4a"))
	stay.name = "QuitContinue"
	stay.pressed.connect(func() -> void:
		_quit_overlay.queue_free()
		_quit_overlay = null
		if _current_screen != null:
			_current_screen.process_mode = Node.PROCESS_MODE_INHERIT
		Engine.time_scale = time_scale)
	box.add_child(stay)
	var leave := _result_button(Localization.text("quit_leave", language), Color("#b03a2e"))
	leave.name = "QuitLeave"
	leave.pressed.connect(_show_hub)
	box.add_child(leave)
	for button: Button in [stay, leave]:
		button.pressed.connect(MatchAudio.play_tap)

func _apply_safe_area(screen: Control) -> void:
	ScreenSafeArea.apply_to_screen(screen)

func _show_player_select() -> void:
	MatchAudio.set_match_mode(false)
	_clear_screen()
	var screen := PLAYER_SELECT_SCENE.instantiate() as PlayerSelect
	screen.configure(_session)
	screen.profile_selected.connect(_on_profile_selected)
	screen.new_profile_requested.connect(_create_profile)
	screen.edit_profile_requested.connect(_edit_profile)
	_present_screen(screen)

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
	MatchAudio.set_match_mode(false)
	_clear_screen()
	var screen := PROFILE_SCENE.instantiate() as ProfileSetup
	screen.configure(_session, is_new_profile)
	screen.profile_ready.connect(_on_profile_ready)
	screen.profile_cancelled.connect(_show_player_select)
	_present_screen(screen)

func _show_match() -> void:
	_start_mode(_last_mode)

func _show_training_hub() -> void:
	MatchAudio.set_match_mode(false)
	_clear_screen()
	var screen := TRAINING_HUB_SCENE.instantiate() as TrainingHub
	screen.configure(_session)
	screen.theme_selected.connect(_start_training_theme)
	screen.back_requested.connect(_show_hub)
	_present_screen(screen)

func _start_training_theme(theme_id: String) -> void:
	_start_mode("theme:" + theme_id)

func _show_hub() -> void:
	MatchAudio.set_match_mode(false)
	_clear_screen()
	var screen := HUB_SCENE.instantiate() as MatchHub
	screen.configure(_session)
	screen.mode_selected.connect(_start_mode)
	screen.profile_requested.connect(_show_player_select)
	screen.progress_requested.connect(_show_progress)
	screen.parent_requested.connect(_show_parent_dashboard)
	_present_screen(screen)

func _show_parent_dashboard() -> void:
	MatchAudio.set_match_mode(false)
	_clear_screen()
	var screen := PARENT_SCENE.instantiate() as ParentDashboard
	screen.configure(_session)
	screen.back_requested.connect(_show_hub)
	screen.coach_requested.connect(_show_coach_series)
	screen.profile_deleted.connect(_on_profile_deleted)
	_present_screen(screen)

func _on_profile_deleted() -> void:
	if _session.has_profiles():
		_show_player_select()
	else:
		_create_profile()

func _show_coach_series() -> void:
	MatchAudio.set_match_mode(false)
	_clear_screen()
	var screen := COACH_SCENE.instantiate() as CoachSeriesHub
	screen.configure(_session)
	screen.back_requested.connect(_show_parent_dashboard)
	screen.play_requested.connect(_start_coach_series)
	_present_screen(screen)

func _start_coach_series(series: Dictionary) -> void:
	_start_mode("coach:" + String(series.get("id", "")))

func _show_progress() -> void:
	MatchAudio.set_match_mode(false)
	_clear_screen()
	var screen := PROGRESS_SCENE.instantiate() as ProgressDashboard
	screen.configure(_session)
	screen.back_requested.connect(_show_hub)
	_present_screen(screen)

func _start_mode(mode: String) -> void:
	if not _session.can_start_session():
		_show_hub()
		return
	_last_mode = mode
	_clear_screen()
	if mode == "training":
		MatchAudio.set_match_mode(false)
		_show_training_hub()
		return
	MatchAudio.set_match_mode(true)
	if mode.begins_with("theme:"):
		var training_match := THEME_MATCH_SCENE.instantiate() as ThemeMatch
		training_match.configure(_session, mode.trim_prefix("theme:"))
		training_match.match_finished.connect(_on_match_finished)
		_present_screen(training_match)
		return
	if mode.begins_with("coach:"):
		var series_id := mode.trim_prefix("coach:")
		for series: Dictionary in _session.coach_series:
			if String(series.get("id", "")) == series_id:
				var coach_match := TRUE_MATCH_SCENE.instantiate() as TrueMatch
				coach_match.configure_coach_series(_session, series)
				coach_match.match_finished.connect(_on_match_finished)
				_present_screen(coach_match)
				return
		_show_coach_series()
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
	_present_screen(screen)

func _on_profile_ready() -> void:
	_session.save_profile()
	_show_hub()

func _on_match_finished(report: Dictionary) -> void:
	MatchAudio.set_match_mode(false)
	for event: Dictionary in report.get("scenario_events", []):
		_session.record_scenario_result(String(event.get("id", "")), bool(event.get("correct", false)))
	if report.has("training_id"):
		_session.record_training(String(report["training_id"]), report)
	var recorded_report := report.duplicate(true)
	recorded_report["stars"] = ScenarioData.stars_for_accuracy(float(report.get("accuracy", 0.0)))
	var trophies_before := _session.won_trophies()
	_session.record_match(recorded_report, _last_mode)
	_session.save_profile()
	var new_trophies: Array[String] = []
	for cup_id in _session.won_trophies():
		if not trophies_before.has(cup_id):
			new_trophies.append(cup_id)
	var shown_report := report.duplicate(true)
	shown_report["new_trophies"] = new_trophies
	_show_result(shown_report)

func _show_result(report: Dictionary) -> void:
	_clear_screen()
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := MangaUi.backdrop(Color("#d9a521"))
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
	var rating := Label.new()
	rating.text = Localization.text("result_rating", language) % roundi(accuracy * 10.0)
	rating.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rating.add_theme_font_size_override("font_size", 22)
	rating.add_theme_color_override("font_color", Color("#9bf0b1"))
	content.add_child(rating)
	if report.has("team_goals"):
		var live_score := Label.new()
		live_score.text = Localization.text("live_result_score", language) % [int(report["team_goals"]), int(report["opponent_goals"])]
		live_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		live_score.add_theme_font_size_override("font_size", 26)
		live_score.add_theme_color_override("font_color", Color("#9bf0b1"))
		content.add_child(live_score)
	var book := TrophyBook.load_default()
	for cup_id: Variant in report.get("new_trophies", []):
		var cup_data := book.cup(String(cup_id))
		var won := Label.new()
		won.text = Localization.text("new_trophy", language) % TrophyBook.cup_name(cup_data, language)
		won.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		won.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		won.add_theme_font_size_override("font_size", 22)
		var colors: Array = cup_data.get("colors", ["#ffd23f"])
		won.add_theme_color_override("font_color", Color(String(colors[0])))
		won.add_theme_color_override("font_outline_color", Color("#10203a"))
		won.add_theme_constant_override("outline_size", 6)
		content.add_child(won)

	var lesson := Label.new()
	lesson.text = Localization.text("three_stars", language) if accuracy >= float(ScenarioData.MATCH_SETTINGS["three_star_accuracy"]) else Localization.text("keep_practicing", language)
	lesson.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lesson.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lesson.add_theme_font_size_override("font_size", 22)
	content.add_child(lesson)
	var share_message := "%s · %s · %d/%d · ★ %d/10" % [
		Localization.text("share_prefix", language),
		_session.player_name,
		correct,
		total,
		roundi(accuracy * 10.0)
	]
	var share := _result_button(Localization.text("share_result", language), Color("#245b8b"))
	share.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(share_message)
		share.text = Localization.text("share_copied", language)
		MatchAudio.play_correct()
	)
	content.add_child(share)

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
	MatchAudio.speak(title.text + ". " + score.text + ". " + rating.text + ". " + lesson.text, language)
	_present_screen(screen)

func _result_button(caption: String, color: Color) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 64
	MangaUi.style_button(button, color, 22)
	return button

func _result_panel_style() -> StyleBoxFlat:
	var style := MangaUi.panel_style(Color("#0d2033"), 16, 4)
	style.border_color = MangaUi.INK
	return style

