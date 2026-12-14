extends Control
class_name TrainingHub

signal theme_selected(theme_id: String)
signal back_requested

var _session: SessionData

const THEMES: Array[Dictionary] = [
	{"id": "weak", "title": "theme_weak", "subtitle": "theme_weak_sub", "color": "#ad5739"},
	{"id": "press2", "title": "theme_press2", "subtitle": "theme_press2_sub", "color": "#245b48"},
	{"id": "one2", "title": "theme_one2", "subtitle": "theme_one2_sub", "color": "#23568b"},
	{"id": "back", "title": "theme_back", "subtitle": "theme_back_sub", "color": "#944a35"},
	{"id": "set", "title": "theme_set", "subtitle": "theme_set_sub", "color": "#6e4a8f"},
	{"id": "daily", "title": "theme_daily", "subtitle": "theme_daily_sub", "color": "#a36b1e"}
]
const TRAINING_BANNER: Texture2D = preload("res://assets/find_the_space/training_run_banner.png")

func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session != null:
		_build_screen()

func _build_screen() -> void:
	var background := MangaUi.backdrop(Color("#3fae6a"))
	add_child(background)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 20)
	scroll.add_child(margin)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	margin.add_child(content)
	var title := Label.new()
	title.text = Localization.text("training_title", _session.language)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	content.add_child(title)
	var subtitle := Label.new()
	subtitle.text = Localization.text("training_subtitle", _session.language)
	subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 18)
	content.add_child(subtitle)
	var banner := TextureRect.new()
	banner.texture = TRAINING_BANNER
	banner.custom_minimum_size = Vector2(0.0, 164.0)
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	banner.name = "TrainingRunBanner"
	content.add_child(banner)
	var profile := Label.new()
	profile.text = "%s  ·  %d  ·  %s" % [
		_session.player_name,
		_session.team_size,
		String(ScenarioData.position_for(_session.team_size, _session.position_id).get(_session.language, ""))
	]
	profile.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(profile)
	for theme: Dictionary in THEMES:
		content.add_child(_theme_button(theme))
	var back := Button.new()
	back.text = Localization.text("back_to_modes", _session.language)
	back.custom_minimum_size.y = 58
	back.add_theme_font_size_override("font_size", 17)
	back.pressed.connect(func() -> void: back_requested.emit())
	content.add_child(back)

func _theme_button(theme: Dictionary) -> Button:
	var theme_id := String(theme["id"])
	var button := Button.new()
	button.custom_minimum_size.y = 112
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", Color.WHITE)
	var available := false
	var subtitle := Localization.text(String(theme["subtitle"]), _session.language)
	if theme_id == "daily":
		available = true
	elif theme_id == "weak":
		var weak_situations := ScenarioData.weak_scenarios_for(_session.team_size, _session.position_id, _session.scenario_misses_for_active_player())
		available = not weak_situations.is_empty()
		subtitle = Localization.text("theme_weak_count", _session.language) % weak_situations.size()
	else:
		available = not ScenarioData.thematic_scenarios_for(_session.team_size, _session.position_id, theme_id).is_empty()
	var progress_key := "%s:%d:%s" % [theme_id, _session.team_size, _session.position_id]
	var best := int(_session.training_best.get(progress_key, 0))
	var best_label := Localization.text("theme_best", _session.language) % [best, int(ScenarioData.MATCH_SETTINGS["theme_situation_count"])]
	var caption := "%s\n%s\n%s" % [Localization.text(String(theme["title"]), _session.language), subtitle if available else Localization.text("theme_unavailable", _session.language), best_label]
	button.text = caption
	button.disabled = not available
	button.add_theme_stylebox_override("normal", _button_style(Color(String(theme["color"]))))
	button.add_theme_stylebox_override("hover", _button_style(Color(String(theme["color"])).lightened(0.13)))
	button.pressed.connect(func() -> void: theme_selected.emit(theme_id))
	return button

func _button_style(color: Color) -> StyleBoxFlat:
	var style := MangaUi.button_style(color)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style

