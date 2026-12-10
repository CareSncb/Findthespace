extends Control
class_name MatchHub

signal mode_selected(mode: String)
signal profile_requested

var _session: SessionData

## Receive the active player profile before this screen is added to the tree.
func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session == null:
		return
	_build_screen()

func _build_screen() -> void:
	var background := ColorRect.new()
	background.color = Color("#071321")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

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
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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

	content.add_child(_mode_button("mode_open_close", "match_instructions", "open_close", Color("#b94b34")))
	content.add_child(_mode_button("mode_choose_place", "mode_choose_place_sub", "choose_place", Color("#245b48")))
	content.add_child(_mode_button("mode_true_match", "mode_true_match_sub", "true_match", Color("#23568b")))
	content.add_child(_mode_button("mode_live", "mode_live_sub", "live", Color("#a34d25")))
	content.add_child(_mode_button("mode_training", "mode_training_sub", "training", Color("#674a93")))

func _mode_button(title_key: String, subtitle_key: String, mode: String, color: Color, unavailable: bool = false) -> Button:
	var button := Button.new()
	button.text = "%s\n%s" % [Localization.text(title_key, _session.language), Localization.text(subtitle_key, _session.language)]
	button.custom_minimum_size = Vector2(0, 76)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", Color("#d5dbea") if unavailable else Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(color))
	button.add_theme_stylebox_override("hover", _button_style(color.lightened(0.13)))
	button.disabled = unavailable
	if not unavailable:
		button.pressed.connect(func() -> void: mode_selected.emit(mode))
	return button

func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(14)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style
