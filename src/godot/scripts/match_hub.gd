extends Control
class_name MatchHub

const HERO_ART: Texture2D = preload("res://assets/find_the_space/hero_match_anime.png")

signal mode_selected(mode: String)
signal profile_requested
signal progress_requested
signal parent_requested

var _session: SessionData

## Receive the active player profile before this screen is added to the tree.
func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session == null:
		return
	_build_screen()

func _build_screen() -> void:
	var background := TextureRect.new()
	background.texture = HERO_ART
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var shade := ColorRect.new()
	shade.color = Color(0.027, 0.075, 0.13, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	scroll.add_child(margin)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	margin.add_child(content)

	var title := Label.new()
	title.text = Localization.text("hub_title", _session.language)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	content.add_child(title)

	var subtitle := Label.new()
	subtitle.text = Localization.text("hub_subtitle", _session.language)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 19)
	content.add_child(subtitle)

	var player := Button.new()
	player.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	player.text = "%s  ·  %d  ·  %s" % [
		_session.player_name,
		_session.team_size,
		String(ScenarioData.position_for(_session.team_size, _session.position_id).get(_session.language, ""))
	]
	player.custom_minimum_size.y = 54
	player.add_theme_font_size_override("font_size", 18)
	player.add_theme_color_override("font_color", Color("#e9f2ff"))
	player.pressed.connect(func() -> void: profile_requested.emit())
	content.add_child(player)
	var progress := Button.new()
	progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progress.text = "%s  ·  ★ %d  ·  %d %s" % [
		Localization.text("progress_open", _session.language),
		_session.stars_earned,
		_session.matches_played,
		Localization.text("matches_count", _session.language)
	]
	progress.custom_minimum_size.y = 56
	progress.add_theme_font_size_override("font_size", 18)
	progress.pressed.connect(func() -> void: progress_requested.emit())
	content.add_child(progress)
	var parent := Button.new()
	parent.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.text = Localization.text("parent_area", _session.language)
	parent.custom_minimum_size.y = 52
	parent.add_theme_font_size_override("font_size", 17)
	parent.pressed.connect(func() -> void: parent_requested.emit())
	content.add_child(parent)
	if not _session.can_start_session():
		var limit_note := Label.new()
		limit_note.text = Localization.text("daily_limit_reached", _session.language) % [_session.daily_match_limit]
		limit_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		limit_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		limit_note.add_theme_color_override("font_color", Color("#ffd66b"))
		content.add_child(limit_note)

	var can_play := _session.can_start_session()
	content.add_child(_mode_button("mode_open_close", "match_instructions", "open_close", Color("#b94b34"), not can_play))
	content.add_child(_mode_button("mode_choose_place", "mode_choose_place_sub", "choose_place", Color("#245b48"), not can_play))
	content.add_child(_mode_button("mode_true_match", "mode_true_match_sub", "true_match", Color("#23568b"), not can_play))
	content.add_child(_mode_button("mode_live", "mode_live_sub", "live", Color("#a34d25"), not can_play))
	content.add_child(_mode_button("mode_training", "mode_training_sub", "training", Color("#674a93"), not can_play))
	content.add_child(_audio_control("audio_music", MatchAudio.music_volume, MatchAudio.set_music_volume))
	content.add_child(_audio_control("audio_effects", MatchAudio.effects_volume, MatchAudio.set_effects_volume))

func _audio_control(label_key: String, initial_value: float, setter: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.text = Localization.text(label_key, _session.language)
	label.custom_minimum_size.x = 112.0
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = initial_value
	slider.custom_minimum_size = Vector2(150.0, 40.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(setter)
	row.add_child(slider)
	return row

func _mode_button(title_key: String, subtitle_key: String, mode: String, color: Color, unavailable: bool = false) -> Button:
	var button := Button.new()
	button.text = "%s\n%s" % [Localization.text(title_key, _session.language), Localization.text(subtitle_key, _session.language)]
	button.custom_minimum_size = Vector2(0, 104)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", Color("#d5dbea") if unavailable else Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(color))
	button.add_theme_stylebox_override("hover", _button_style(color.lightened(0.13)))
	button.disabled = unavailable
	if not unavailable:
		button.pressed.connect(func() -> void:
			mode_selected.emit(mode)
		)
	return button

func _button_style(color: Color) -> StyleBoxFlat:
	var style := MangaUi.button_style(color)
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style

