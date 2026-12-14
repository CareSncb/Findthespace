extends Control
class_name MatchHub
## The main menu: who plays, where (format and position, chosen right here
## on a small pitch), the five ways to play, progress, parents and sound.

const HERO_ART: Texture2D = preload("res://assets/find_the_space/hero_match_anime.png")

signal mode_selected(mode: String)
signal profile_requested
signal progress_requested
signal parent_requested

## The ways to play, in menu order: [mode, title key, subtitle key, colour].
const MODES: Array = [
	["open_close", "mode_open_close", "match_instructions", "#b03a2e"],
	["choose_place", "mode_choose_place", "mode_choose_place_sub", "#1f7a4a"],
	["true_match", "mode_true_match", "mode_true_match_sub", "#23568b"],
	["live", "mode_live", "mode_live_sub", "#c0532a"],
	["training", "mode_training", "mode_training_sub", "#674a93"],
]

var _session: SessionData
var _scroll: ScrollContainer
var _summary: Label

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
	shade.color = Color(0.02, 0.05, 0.10, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	_scroll = ScrollContainer.new()
	_scroll.name = "HubScroll"
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 28)
	_scroll.add_child(margin)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 16)
	margin.add_child(content)

	content.add_child(_player_card())
	content.add_child(_shortcuts())
	content.add_child(_team_card())
	content.add_child(_section_title("hub_play"))
	if not _session.can_start_session():
		var limit_note := Label.new()
		limit_note.text = Localization.text("daily_limit_reached", _session.language) % [_session.daily_match_limit]
		limit_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		limit_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		limit_note.add_theme_color_override("font_color", MangaUi.GOLD)
		content.add_child(limit_note)
	var can_play := _session.can_start_session()
	for entry: Array in MODES:
		content.add_child(_mode_card(String(entry[0]), String(entry[1]), String(entry[2]), Color(String(entry[3])), not can_play))
	content.add_child(_sound_card())

## Name, stars and matches, with the button to change player.
func _player_card() -> Control:
	var card := _card(Color("#10243a"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	var name_label := Label.new()
	name_label.text = _session.player_name
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	MangaUi.style_title(name_label, 30)
	texts.add_child(name_label)
	_summary = Label.new()
	# Wraps instead of widening the card past the screen edge.
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.add_theme_font_size_override("font_size", 15)
	_summary.add_theme_color_override("font_color", Color("#cfe0f5"))
	texts.add_child(_summary)
	_refresh_summary()
	var change := Button.new()
	change.name = "ChangePlayer"
	change.text = Localization.text("hub_change", _session.language)
	change.custom_minimum_size = Vector2(108.0, 48.0)
	change.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MangaUi.style_button(change, Color("#2b4a6b"), 16)
	change.pressed.connect(func() -> void: profile_requested.emit())
	row.add_child(change)
	return card

## Progress and parents, side by side.
func _shortcuts() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var progress := Button.new()
	progress.name = "Progress"
	progress.text = "★ " + Localization.text("hub_progress", _session.language)
	var parents := Button.new()
	parents.name = "Parents"
	parents.text = Localization.text("hub_parents", _session.language)
	for button: Button in [progress, parents]:
		button.custom_minimum_size.y = 50.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MangaUi.style_button(button, Color("#17334b"), 18)
		row.add_child(button)
	progress.pressed.connect(func() -> void: progress_requested.emit())
	parents.pressed.connect(func() -> void: parent_requested.emit())
	return row

## Format chips and the position pitch: the child picks where to play.
func _team_card() -> Control:
	var card := _card(Color("#0d2033"))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	box.add_child(_section_title("format_label"))
	var formats := ChoiceChips.new()
	formats.name = "FormatChips"
	var options: Array = []
	for team_size: int in [5, 8, 11]:
		options.append([str(team_size), Localization.text("team_format", _session.language) % [team_size, team_size]])
	formats.setup(options, str(_session.team_size), 3, 17, 50.0)
	box.add_child(formats)
	box.add_child(_section_title("position_label"))
	var pitch := PositionPitch.new()
	pitch.name = "PositionPitch"
	pitch.setup(_session.team_size, _session.position_id, _session.language)
	box.add_child(pitch)
	formats.chosen.connect(func(id: String) -> void:
		var team_size := int(id)
		_session.position_id = ScenarioData.remap_position(_session.position_id, _session.team_size, team_size)
		_session.team_size = team_size
		_session.save_profile()
		pitch.setup(team_size, _session.position_id, _session.language)
		_refresh_summary())
	pitch.chosen.connect(func(id: String) -> void:
		_session.position_id = id
		_session.save_profile()
		_refresh_summary())
	return card

## One way to play: a coloured card, a title and one line about it.
func _mode_card(mode: String, title_key: String, subtitle_key: String, color: Color, unavailable: bool) -> Button:
	var button := Button.new()
	button.name = "Mode_" + mode
	button.custom_minimum_size = Vector2(0.0, 92.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MangaUi.style_button(button, color.darkened(0.35) if unavailable else color)
	button.disabled = unavailable
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 12)
	button.add_child(margin)
	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", 2)
	margin.add_child(texts)
	var title := Label.new()
	title.text = Localization.text(title_key, _session.language)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_override("font", MangaUi.HEADLINE_FONT)
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_outline_color", MangaUi.INK)
	title.add_theme_constant_override("outline_size", 6)
	texts.add_child(title)
	var subtitle := Label.new()
	subtitle.text = Localization.text(subtitle_key, _session.language)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.92))
	texts.add_child(subtitle)
	if not unavailable:
		button.pressed.connect(func() -> void: mode_selected.emit(mode))
	return button

## Music and effects volumes.
func _sound_card() -> Control:
	var card := _card(Color("#0d2033"))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	box.add_child(_section_title("hub_sound"))
	box.add_child(_audio_control("audio_music", MatchAudio.music_volume, MatchAudio.set_music_volume))
	box.add_child(_audio_control("audio_effects", MatchAudio.effects_volume, MatchAudio.set_effects_volume))
	return card

func _audio_control(label_key: String, initial_value: float, setter: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.text = Localization.text(label_key, _session.language)
	label.custom_minimum_size.x = 100.0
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

func _section_title(key: String) -> Label:
	var label := Label.new()
	label.text = Localization.text(key, _session.language).to_upper()
	label.add_theme_font_override("font", MangaUi.HEADLINE_FONT)
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", MangaUi.GOLD)
	label.add_theme_color_override("font_outline_color", MangaUi.INK)
	label.add_theme_constant_override("outline_size", 5)
	return label

func _card(color: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := MangaUi.panel_style(color, 14, 3)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 14.0
	card.add_theme_stylebox_override("panel", style)
	return card

func _refresh_summary() -> void:
	if _summary == null:
		return
	var position := ScenarioData.position_for(_session.team_size, _session.position_id)
	_summary.text = "%s\n%s  ·  ★ %d" % [
		String(position.get(_session.language, position.get("fr", ""))),
		Localization.text("team_format", _session.language) % [_session.team_size, _session.team_size],
		_session.stars_earned
	]
