extends Control
class_name PlayerSelect

signal profile_selected(profile_id: String)
signal new_profile_requested
signal edit_profile_requested(profile_id: String)

var _session: SessionData
var _cards: VBoxContainer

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
	title.text = Localization.text("player_select_title", _session.language)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	content.add_child(title)
	var subtitle := Label.new()
	subtitle.text = Localization.text("player_select_subtitle", _session.language)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 19)
	content.add_child(subtitle)

	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override("separation", 12)
	content.add_child(_cards)
	for profile: Dictionary in _session.list_profiles():
		_add_profile_card(profile)

	var add_button := _button(Localization.text("new_player", _session.language), Color("#245b48"))
	add_button.pressed.connect(func() -> void: new_profile_requested.emit())
	content.add_child(add_button)

func _add_profile_card(profile: Dictionary) -> void:
	var profile_id := String(profile.get("id", ""))
	var name := String(profile.get("player_name", ""))
	var format := int(profile.get("team_size", 5))
	var role_id := String(profile.get("position_id", "gk"))
	var language := String(profile.get("language", _session.language))
	var role := String(ScenarioData.position_for(format, role_id).get(language, ""))
	var summary := Localization.text("player_profile_summary", _session.language) % [role, format, format, int(profile.get("matches_played", 0))]

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#0d2033")
	style.border_color = Color("#f4bd4f")
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	card.add_theme_stylebox_override("panel", style)
	_cards.add_child(card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var select := Button.new()
	select.text = "%s\n%s" % [name, summary]
	select.custom_minimum_size = Vector2(0, 76)
	select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	select.add_theme_font_size_override("font_size", 18)
	select.add_theme_color_override("font_color", Color.WHITE)
	select.add_theme_stylebox_override("normal", _transparent_style())
	select.add_theme_stylebox_override("hover", _transparent_style(Color("#17334b")))
	select.alignment = HORIZONTAL_ALIGNMENT_LEFT
	select.pressed.connect(func() -> void: profile_selected.emit(profile_id))
	row.add_child(select)
	var edit := _button(Localization.text("edit_player", _session.language), Color("#17334b"))
	edit.custom_minimum_size.x = 112
	edit.pressed.connect(func() -> void: edit_profile_requested.emit(profile_id))
	row.add_child(edit)

func _button(caption: String, color: Color) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 64
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _transparent_style(color))
	button.add_theme_stylebox_override("hover", _transparent_style(color.lightened(0.13)))
	return button

func _transparent_style(color: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(12)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style
