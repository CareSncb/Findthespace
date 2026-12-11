extends Control
class_name ProfileSetup

## Stars and trophies needed for each profile shirt (index = kit_style).
## The last two (black, gold) come from the web game, unlocked by trophies.
const KIT_UNLOCK_STARS: Array[int] = [0, 3, 10, 25, 0, 0]
const KIT_UNLOCK_TROPHIES: Array[int] = [0, 0, 0, 0, 10, 15]

static func is_kit_unlocked(index: int, stars: int, trophies: int = 0) -> bool:
	return index >= 0 and index < KIT_UNLOCK_STARS.size() and stars >= KIT_UNLOCK_STARS[index] and trophies >= KIT_UNLOCK_TROPHIES[index]

signal profile_ready
signal profile_cancelled

var _session: SessionData
var _is_new_profile: bool = false
var _name_edit: LineEdit
var _language_label: Label
var _format_label: Label
var _position_label: Label
var _position_picker: OptionButton
var _skin_picker: OptionButton
var _hair_picker: OptionButton
var _kit_picker: OptionButton
var _error_label: Label
var _format_picker: OptionButton
var _fr_button: Button
var _nl_button: Button
var _title_label: Label
var _intro_label: Label
var _name_label: Label
var _start_button: Button

## Receive the shared session before this screen is added to the scene tree.
func configure(session_data: SessionData, is_new_profile: bool = false) -> void:
	_session = session_data
	_is_new_profile = is_new_profile

func _ready() -> void:
	if _session == null:
		return
	_build_screen()

func _build_screen() -> void:
	var background := MangaUi.backdrop(Color("#d8642c"))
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

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _card_style())
	margin.add_child(card)

	var content_margin := MarginContainer.new()
	content_margin.add_theme_constant_override("margin_left", 24)
	content_margin.add_theme_constant_override("margin_top", 24)
	content_margin.add_theme_constant_override("margin_right", 24)
	content_margin.add_theme_constant_override("margin_bottom", 24)
	card.add_child(content_margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	content_margin.add_child(content)

	_title_label = Label.new()
	_title_label.text = Localization.text("new_profile_title" if _is_new_profile else "profile_title", _session.language)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 36)
	_title_label.add_theme_color_override("font_color", Color("#ffd66b"))
	content.add_child(_title_label)

	_intro_label = Label.new()
	_intro_label.text = Localization.text("profile_intro", _session.language)
	_intro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_label.add_theme_font_size_override("font_size", 20)
	content.add_child(_intro_label)
	if _session.has_profiles():
		var back_button := _choice_button(Localization.text("back_to_players", _session.language), false)
		back_button.pressed.connect(func() -> void: profile_cancelled.emit())
		content.add_child(back_button)

	_name_edit = LineEdit.new()
	_name_edit.text = _session.player_name
	_name_edit.placeholder_text = Localization.text("name_placeholder", _session.language)
	_name_edit.max_length = 18
	_name_edit.custom_minimum_size.y = 58
	_name_edit.add_theme_font_size_override("font_size", 24)
	_name_label = Label.new()
	_name_label.text = Localization.text("name_label", _session.language)
	var name_block := VBoxContainer.new()
	name_block.add_theme_constant_override("separation", 6)
	name_block.add_child(_name_label)
	name_block.add_child(_name_edit)
	content.add_child(name_block)

	_language_label = Label.new()
	_language_label.text = Localization.text("language_label", _session.language)
	content.add_child(_language_label)
	var language_row := HBoxContainer.new()
	language_row.add_theme_constant_override("separation", 12)
	content.add_child(language_row)
	_fr_button = _choice_button("Français", _session.language == "fr")
	_nl_button = _choice_button("Nederlands", _session.language == "nl")
	_fr_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nl_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fr_button.pressed.connect(func() -> void: _change_language("fr"))
	_nl_button.pressed.connect(func() -> void: _change_language("nl"))
	language_row.add_child(_fr_button)
	language_row.add_child(_nl_button)

	_format_label = Label.new()
	_format_label.text = Localization.text("format_label", _session.language)
	content.add_child(_format_label)
	_format_picker = OptionButton.new()
	_format_picker.custom_minimum_size.y = 56
	_format_picker.add_theme_font_size_override("font_size", 21)
	_format_picker.add_item("5 contre 5" if _session.language == "fr" else "5 tegen 5", 5)
	_format_picker.add_item("8 contre 8" if _session.language == "fr" else "8 tegen 8", 8)
	_format_picker.add_item("11 contre 11" if _session.language == "fr" else "11 tegen 11", 11)
	_format_picker.select(_format_index(_session.team_size))
	_format_picker.item_selected.connect(_on_format_selected)
	content.add_child(_format_picker)

	_position_label = Label.new()
	_position_label.text = Localization.text("position_label", _session.language)
	content.add_child(_position_label)
	_position_picker = OptionButton.new()
	_position_picker.custom_minimum_size.y = 56
	_position_picker.add_theme_font_size_override("font_size", 21)
	content.add_child(_position_picker)
	_update_positions()
	_add_appearance_controls(content)

	_error_label = Label.new()
	_error_label.add_theme_color_override("font_color", Color("#ffb2a5"))
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_error_label)

	_start_button = _choice_button(Localization.text("start_match", _session.language), true)
	_start_button.custom_minimum_size.y = 68
	_start_button.add_theme_font_size_override("font_size", 26)
	_start_button.pressed.connect(_on_start_pressed)
	content.add_child(_start_button)

func _choice_button(caption: String, highlighted: bool) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 56
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(Color("#b94b34") if highlighted else Color("#17334b")))
	button.add_theme_stylebox_override("hover", _button_style(Color("#d45a3d") if highlighted else Color("#24516e")))
	button.add_theme_stylebox_override("pressed", _button_style(Color("#833326") if highlighted else Color("#10283b")))
	return button

func _add_appearance_controls(content: VBoxContainer) -> void:
	var title := Label.new()
	title.text = Localization.text("appearance_label", _session.language)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	title.add_theme_font_size_override("font_size", 20)
	content.add_child(title)
	_skin_picker = _appearance_picker()
	_hair_picker = _appearance_picker()
	_kit_picker = _appearance_picker()
	for index in range(4):
		_skin_picker.add_item(str(index))
	var trophies := _session.won_trophies().size()
	for index in range(KIT_UNLOCK_STARS.size()):
		var kit_label := ("Maillot %d" if _session.language == "fr" else "Shirt %d") % (index + 1)
		_kit_picker.add_item(kit_label)
		_kit_picker.set_item_disabled(index, not is_kit_unlocked(index, _session.stars_earned, trophies))
	for index in range(3):
		_hair_picker.add_item(str(index))
	content.add_child(_appearance_row("skin_label", _skin_picker))
	content.add_child(_appearance_row("hair_label", _hair_picker))
	content.add_child(_appearance_row("kit_label", _kit_picker))
	_skin_picker.item_selected.connect(func(index: int) -> void: _session.skin_tone = index)
	_hair_picker.item_selected.connect(func(index: int) -> void: _session.hair_style = index)
	_kit_picker.item_selected.connect(func(index: int) -> void:
		if is_kit_unlocked(index, _session.stars_earned, _session.won_trophies().size()):
			_session.kit_style = index
	)
	_refresh_appearance_text()
	_skin_picker.select(clampi(_session.skin_tone, 0, 3))
	_hair_picker.select(clampi(_session.hair_style, 0, 2))
	if not is_kit_unlocked(_session.kit_style, _session.stars_earned, trophies):
		_session.kit_style = 0
	_kit_picker.select(clampi(_session.kit_style, 0, KIT_UNLOCK_STARS.size() - 1))

func _appearance_picker() -> OptionButton:
	var picker := OptionButton.new()
	picker.custom_minimum_size.y = 52.0
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.add_theme_font_size_override("font_size", 18)
	return picker

func _appearance_row(label_key: String, picker: OptionButton) -> Control:
	var row := VBoxContainer.new()
	var label := Label.new()
	label.name = label_key
	label.text = Localization.text(label_key, _session.language)
	row.add_child(label)
	row.add_child(picker)
	return row

func _refresh_appearance_text() -> void:
	if _skin_picker == null:
		return
	var french := _session.language == "fr"
	var skin_names = ["Clair", "Moyen", "Brun", "Foncé"] if french else ["Licht", "Medium", "Bruin", "Donker"]
	var hair_names = ["Court", "Bouclé", "Ébouriffé"] if french else ["Kort", "Krullen", "Stekelig"]
	var kit_names = ["Corail", "Bleu", "Violet", "Émeraude", "Noir", "Or"] if french else ["Koraal", "Blauw", "Paars", "Smaragd", "Zwart", "Goud"]
	for index in range(skin_names.size()):
		_skin_picker.set_item_text(index, skin_names[index])
	for index in range(hair_names.size()):
		_hair_picker.set_item_text(index, hair_names[index])
	var trophies := _session.won_trophies().size()
	for index in range(kit_names.size()):
		var kit_text: String = kit_names[index]
		if not is_kit_unlocked(index, _session.stars_earned, trophies):
			kit_text += " · %d ★" % KIT_UNLOCK_STARS[index] if KIT_UNLOCK_TROPHIES[index] == 0 else " · %d 🏆" % KIT_UNLOCK_TROPHIES[index]
		_kit_picker.set_item_text(index, kit_text)
	_skin_picker.get_parent().get_node("skin_label").text = Localization.text("skin_label", _session.language)
	_hair_picker.get_parent().get_node("hair_label").text = Localization.text("hair_label", _session.language)
	_kit_picker.get_parent().get_node("kit_label").text = Localization.text("kit_label", _session.language)

func _card_style() -> StyleBoxFlat:
	var style := MangaUi.panel_style(Color("#0d2033"), 16, 4)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style

func _button_style(color: Color) -> StyleBoxFlat:
	var style := MangaUi.button_style(color)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _format_index(team_size: int) -> int:
	match team_size:
		8:
			return 1
		11:
			return 2
		_:
			return 0

func _update_positions() -> void:
	if _position_picker == null:
		return
	var selected_id := _session.position_id
	_position_picker.clear()
	var entries := ScenarioData.positions_for(_session.team_size)
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		_position_picker.add_item(String(entry.get(_session.language, entry.get("fr", ""))))
		_position_picker.set_item_metadata(index, String(entry.get("id", "")))
		if String(entry.get("id", "")) == selected_id:
			_position_picker.select(index)
	if _position_picker.selected < 0:
		_position_picker.select(0)
	_session.position_id = String(_position_picker.get_item_metadata(_position_picker.selected))

func _change_language(language_code: String) -> void:
	_session.language = language_code
	_title_label.text = Localization.text("new_profile_title" if _is_new_profile else "profile_title", _session.language)
	_intro_label.text = Localization.text("profile_intro", _session.language)
	_name_label.text = Localization.text("name_label", _session.language)
	_name_edit.placeholder_text = Localization.text("name_placeholder", _session.language)
	_language_label.text = Localization.text("language_label", _session.language)
	_format_label.text = Localization.text("format_label", _session.language)
	_position_label.text = Localization.text("position_label", _session.language)
	_format_picker.set_item_text(0, "5 contre 5" if language_code == "fr" else "5 tegen 5")
	_format_picker.set_item_text(1, "8 contre 8" if language_code == "fr" else "8 tegen 8")
	_format_picker.set_item_text(2, "11 contre 11" if language_code == "fr" else "11 tegen 11")
	_start_button.text = Localization.text("start_match", _session.language)
	_error_label.text = ""
	_fr_button.add_theme_stylebox_override("normal", _button_style(Color("#b94b34") if language_code == "fr" else Color("#17334b")))
	_nl_button.add_theme_stylebox_override("normal", _button_style(Color("#b94b34") if language_code == "nl" else Color("#17334b")))
	_update_positions()
	_refresh_appearance_text()

func _on_format_selected(index: int) -> void:
	_session.team_size = int(_format_picker.get_item_id(index))
	_update_positions()

func _on_start_pressed() -> void:
	var entered_name := _name_edit.text.strip_edges()
	if entered_name.is_empty():
		_error_label.text = Localization.text("name_required", _session.language)
		_name_edit.grab_focus()
		return
	_session.player_name = entered_name
	if _session.profile_name_exists(entered_name, _session.active_profile_id):
		_error_label.text = Localization.text("name_already_exists", _session.language)
		_name_edit.grab_focus()
		return
	_session.position_id = String(_position_picker.get_item_metadata(_position_picker.selected))
	profile_ready.emit()
