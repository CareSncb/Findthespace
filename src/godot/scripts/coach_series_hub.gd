extends Control
class_name CoachSeriesHub

signal back_requested
signal play_requested(series: Dictionary)

var _session: SessionData
var _draft: Dictionary = {}
var _editing_id := ""
var _team_side := 0
var _selected_player := 0
var _placing_target := false
var _series_list: VBoxContainer
var _title_edit: LineEdit
var _fr_tip: LineEdit
var _nl_tip: LineEdit
var _code_edit: LineEdit
var _status: Label
var _field: Control

func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session == null:
		return
	_draft = CoachSeriesData.default_question(_session.team_size)
	var background := MangaUi.backdrop(Color("#8a5cd6"))
	add_child(background)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 16)
	scroll.add_child(margin)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	margin.add_child(content)
	var title := Label.new()
	title.text = "Atelier tactique" if _session.language == "fr" else "Tactisch atelier"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	content.add_child(title)
	_series_list = VBoxContainer.new()
	_series_list.add_theme_constant_override("separation", 6)
	content.add_child(_series_list)
	var series_title := Label.new()
	series_title.text = "Nom de la série" if _session.language == "fr" else "Naam van de reeks"
	content.add_child(series_title)
	_title_edit = LineEdit.new()
	_title_edit.placeholder_text = "Ex. Trouver un appui" if _session.language == "fr" else "Bijv. Een steun vinden"
	_title_edit.custom_minimum_size.y = 48
	content.add_child(_title_edit)
	_field = _FieldEditor.new()
	_field.custom_minimum_size = Vector2(280, 300)
	_field.size_flags_horizontal = SIZE_EXPAND_FILL
	_field.set("draft", _draft)
	content.add_child(_field)
	var placement := HBoxContainer.new()
	var team_button := _button("Déplacer mon joueur" if _session.language == "fr" else "Mijn speler verplaatsen")
	team_button.pressed.connect(func() -> void: _placing_target = false; _refresh_field())
	placement.add_child(team_button)
	var target_button := _button("Placer la zone" if _session.language == "fr" else "Zone plaatsen")
	target_button.pressed.connect(func() -> void: _placing_target = true; _refresh_field())
	placement.add_child(target_button)
	content.add_child(placement)
	var select_row := HBoxContainer.new()
	var player_picker := OptionButton.new()
	player_picker.custom_minimum_size.y = 48
	for index in range(_draft["u"].size()):
		player_picker.add_item(("Joueur %d" if _session.language == "fr" else "Speler %d") % (index + 1), index)
	player_picker.item_selected.connect(func(index: int) -> void: _selected_player = index; _refresh_field())
	select_row.add_child(player_picker)
	var side_button := _button("Équipe : nous" if _session.language == "fr" else "Team: wij")
	side_button.pressed.connect(func() -> void:
		_team_side = 1 - _team_side
		side_button.text = ("Équipe : nous" if _session.language == "fr" else "Team: wij") if _team_side == 0 else ("Équipe : adverse" if _session.language == "fr" else "Team: tegenstander")
		_refresh_field()
	)
	select_row.add_child(side_button)
	var possession := _button("Possession : nous" if _session.language == "fr" else "Balbezit: wij")
	possession.pressed.connect(func() -> void:
		var current: Array = _draft["b"]
		current[0] = 1 - int(current[0])
		possession.text = ("Possession : nous" if _session.language == "fr" else "Balbezit: wij") if int(current[0]) == 0 else ("Possession : adverse" if _session.language == "fr" else "Balbezit: tegenstander")
		_refresh_field()
	)
	select_row.add_child(possession)
	content.add_child(select_row)
	var carrier_row := HBoxContainer.new()
	var carrier_label := Label.new()
	carrier_label.text = "Porteur du ballon" if _session.language == "fr" else "Balbezitter"
	carrier_row.add_child(carrier_label)
	var carrier_picker := OptionButton.new()
	carrier_picker.size_flags_horizontal = SIZE_EXPAND_FILL
	carrier_picker.custom_minimum_size.y = 48
	for index in range(_draft["u"].size()):
		carrier_picker.add_item(("Joueur %d" if _session.language == "fr" else "Speler %d") % (index + 1), index)
	carrier_picker.select(int(_draft["b"][1]))
	carrier_picker.item_selected.connect(func(index: int) -> void: _draft["b"][1] = index; _refresh_field())
	carrier_row.add_child(carrier_picker)
	content.add_child(carrier_row)
	var hint := Label.new()
	hint.text = "Choisis le joueur à déplacer, puis touche le terrain. Fais glisser pour ajuster." if _session.language == "fr" else "Kies de speler en raak het veld aan. Sleep om te verplaatsen."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(hint)
	_fr_tip = LineEdit.new()
	_fr_tip.placeholder_text = "Conseil pédagogique en français"
	_fr_tip.custom_minimum_size.y = 48
	content.add_child(_fr_tip)
	_nl_tip = LineEdit.new()
	_nl_tip.placeholder_text = "Leertip in het Nederlands"
	_nl_tip.custom_minimum_size.y = 48
	content.add_child(_nl_tip)
	var actions := HBoxContainer.new()
	var add_question := _button("Ajouter la situation" if _session.language == "fr" else "Situatie toevoegen")
	add_question.pressed.connect(_add_question)
	actions.add_child(add_question)
	var save := _button("Enregistrer la série" if _session.language == "fr" else "Reeks opslaan")
	save.pressed.connect(_save_series)
	actions.add_child(save)
	content.add_child(actions)
	_code_edit = LineEdit.new()
	_code_edit.placeholder_text = "Coller un lien ou code coach=..." if _session.language == "fr" else "Plak een coach=... link of code"
	_code_edit.custom_minimum_size.y = 48
	content.add_child(_code_edit)
	var transfer := HBoxContainer.new()
	var import_button := _button("Importer" if _session.language == "fr" else "Importeren")
	import_button.pressed.connect(_import_series)
	transfer.add_child(import_button)
	var export_button := _button("Copier le code" if _session.language == "fr" else "Code kopiëren")
	export_button.pressed.connect(_export_series)
	transfer.add_child(export_button)
	content.add_child(transfer)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_status)
	var back := _button("Retour" if _session.language == "fr" else "Terug")
	back.pressed.connect(func() -> void: _session.save_profile(); back_requested.emit())
	content.add_child(back)
	_refresh_series()

func _reset_draft() -> void:
	_draft = CoachSeriesData.default_question(_session.team_size)
	_field.set("draft", _draft)
	_refresh_field()

func _refresh_field() -> void:
	if is_instance_valid(_field):
		_field.set("draft", _draft)
		_field.set("team_side", _team_side)
		_field.set("selected_player", _selected_player)
		_field.set("placing_target", _placing_target)
		_field.queue_redraw()

func _add_question() -> void:
	if _editing_id.is_empty() and _session.coach_series.size() >= CoachSeriesData.MAX_SERIES:
		_status.text = "Maximum : 20 séries." if _session.language == "fr" else "Maximum: 20 reeksen."
		return
	var series := _current_series()
	if series["questions"].size() >= CoachSeriesData.MAX_QUESTIONS:
		_status.text = "Maximum : 12 situations." if _session.language == "fr" else "Maximum: 12 situaties."
		return
	var question: Dictionary = _draft.duplicate(true)
	if int(question["b"][0]) == 0 and int(question["b"][1]) == _position_index(int(series["team_size"]), String(series["position_id"])):
		_status.text = "Le joueur sélectionné ne peut pas porter le ballon dans cet exercice." if _session.language == "fr" else "De gekozen speler mag in deze oefening niet de balbezitter zijn."
		return
	question["mf"] = _fr_tip.text.strip_edges()
	question["mn"] = _nl_tip.text.strip_edges()
	question["m"] = question["mf"] if not question["mf"].is_empty() else question["mn"]
	series["questions"].append(question)
	_upsert_series(series)
	_session.save_profile()
	_status.text = ("Situation ajoutée (%d/12)." if _session.language == "fr" else "Situatie toegevoegd (%d/12).") % series["questions"].size()
	_fr_tip.clear()
	_nl_tip.clear()
	_reset_draft()

func _save_series() -> void:
	var series := _current_series()
	if series["questions"].is_empty():
		_add_question()
		series = _current_series()
	if series["questions"].is_empty():
		return
	series["title"] = _title_edit.text.strip_edges().left(60)
	if String(series["title"]).is_empty():
		series["title"] = "Série de %s" % _session.player_name if _session.language == "fr" else "Reeks van %s" % _session.player_name
	_upsert_series(series)
	_editing_id = String(series["id"])
	_status.text = "Série enregistrée." if _session.language == "fr" else "Reeks opgeslagen."
	_session.save_profile()
	_refresh_series()

func _current_series() -> Dictionary:
	var series: Dictionary
	if not _editing_id.is_empty():
		for candidate: Dictionary in _session.coach_series:
			if String(candidate.get("id", "")) == _editing_id:
				series = candidate.duplicate(true)
				break
	if series.is_empty():
		series = CoachSeriesData.create_series(_title_edit.text, _session.team_size, _session.position_id)
		_editing_id = String(series["id"])
	return series

func _upsert_series(series: Dictionary) -> void:
	for index in range(_session.coach_series.size()):
		if String(_session.coach_series[index].get("id", "")) == String(series.get("id", "")):
			_session.coach_series[index] = series.duplicate(true)
			return
	if _session.coach_series.size() < CoachSeriesData.MAX_SERIES:
		_session.coach_series.append(series.duplicate(true))
	else:
		_status.text = "Maximum : 20 séries." if _session.language == "fr" else "Maximum: 20 reeksen."

func _import_series() -> void:
	var series := CoachSeriesData.import_code(_code_edit.text)
	if series.is_empty():
		_status.text = "Code invalide ou scénario incompatible." if _session.language == "fr" else "Ongeldige code of onverenigbare situatie."
		return
	if _session.coach_series.size() >= CoachSeriesData.MAX_SERIES:
		_status.text = "Maximum : 20 séries." if _session.language == "fr" else "Maximum: 20 reeksen."
		return
	_session.coach_series.append(series)
	_session.save_profile()
	_editing_id = String(series["id"])
	_title_edit.text = String(series["title"])
	_status.text = "Import réussi : %d situations." % series["questions"].size() if _session.language == "fr" else "Import geslaagd: %d situaties." % series["questions"].size()
	_refresh_series()

func _export_series() -> void:
	var series := _current_series()
	if series["questions"].is_empty():
		_status.text = "Ajoute une situation avant l'export." if _session.language == "fr" else "Voeg eerst een situatie toe."
		return
	DisplayServer.clipboard_set(CoachSeriesData.export_code(series))
	_status.text = "Code coach copié." if _session.language == "fr" else "Coachcode gekopieerd."

func _refresh_series() -> void:
	for child in _series_list.get_children():
		child.queue_free()
	for series: Dictionary in _session.coach_series:
		var row := HBoxContainer.new()
		var choose := _button("%s · %d" % [String(series.get("title", "Coach")), series.get("questions", []).size()])
		choose.size_flags_horizontal = SIZE_EXPAND_FILL
		choose.pressed.connect(_select_series.bind(series))
		row.add_child(choose)
		var play := _button("▶")
		play.pressed.connect(func() -> void: _session.save_profile(); play_requested.emit(series.duplicate(true)))
		row.add_child(play)
		var remove := _button("×")
		remove.pressed.connect(_delete_series.bind(String(series.get("id", ""))))
		row.add_child(remove)
		_series_list.add_child(row)

func _select_series(series: Dictionary) -> void:
	_editing_id = String(series.get("id", ""))
	_title_edit.text = String(series.get("title", ""))
	if not series.get("questions", []).is_empty():
		_draft = series["questions"][-1].duplicate(true)
		_fr_tip.text = String(_draft.get("mf", ""))
		_nl_tip.text = String(_draft.get("mn", ""))
		_field.set("draft", _draft)
		_refresh_field()

func _delete_series(series_id: String) -> void:
	for index in range(_session.coach_series.size() - 1, -1, -1):
		if String(_session.coach_series[index].get("id", "")) == series_id:
			_session.coach_series.remove_at(index)
	if _editing_id == series_id:
		_editing_id = ""
	_session.save_profile()
	_refresh_series()

func _position_index(team_size: int, position_id: String) -> int:
	var positions := ScenarioData.positions_for(team_size)
	for index in range(positions.size()):
		if String(positions[index].get("id", "")) == position_id:
			return index
	return 0

func _button(caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(48, 48)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 16)
	return button

class _FieldEditor extends Control:
	var draft: Dictionary = {}
	var team_side := 0
	var selected_player := 0
	var placing_target := false
	var _dragging := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var field_rect := Rect2(Vector2(12, 12), size - Vector2(24, 24))
		draw_rect(field_rect, Color("#236844"), true)
		draw_rect(field_rect, Color("#e9f2df"), false, 2.0)
		draw_line(Vector2(field_rect.position.x, field_rect.get_center().y), Vector2(field_rect.end.x, field_rect.get_center().y), Color("#e9f2df"), 2.0)
		draw_arc(field_rect.get_center(), field_rect.size.x * 0.13, 0, TAU, 48, Color("#e9f2df"), 2.0)
		_draw_spots(draft.get("u", []), Color("#44b9ff"), team_side == 0)
		_draw_spots(draft.get("h", []), Color("#ff715f"), team_side == 1)
		var target: Array = draft.get("k", [[50, 50]])[0]
		var marker := _map_point(Vector2(float(target[0]), float(target[1])), field_rect)
		draw_arc(marker, 13, 0, TAU, 32, Color("#ffdb58"), 4.0)
		draw_line(marker - Vector2(8, 0), marker + Vector2(8, 0), Color("#ffdb58"), 2.0)
		draw_line(marker - Vector2(0, 8), marker + Vector2(0, 8), Color("#ffdb58"), 2.0)

	func _draw_spots(points: Array, color: Color, own: bool) -> void:
		var field_rect := Rect2(Vector2(12, 12), size - Vector2(24, 24))
		for index in range(points.size()):
			var p: Array = points[index]
			var center := _map_point(Vector2(float(p[0]), float(p[1])), field_rect)
			draw_circle(center, 10, color)
			if own and index == selected_player:
				draw_arc(center, 14, 0, TAU, 32, Color.WHITE, 2.0)

	func _map_point(point: Vector2, field_rect: Rect2) -> Vector2:
		return Vector2(field_rect.position.x + point.x / 100.0 * field_rect.size.x, field_rect.position.y + point.y / 140.0 * field_rect.size.y)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			_dragging = event.pressed
			if event.pressed:
				_apply_touch(event.position)
		elif event is InputEventScreenDrag and _dragging:
			_apply_touch(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			if event.pressed:
				_apply_touch(event.position)
		elif event is InputEventMouseMotion and _dragging:
			_apply_touch(event.position)

	func _apply_touch(point: Vector2) -> void:
		var field_rect := Rect2(Vector2(12, 12), size - Vector2(24, 24))
		if not field_rect.has_point(point):
			return
		var normalized := Vector2(clampf((point.x - field_rect.position.x) / field_rect.size.x * 100.0, 0, 100), clampf((point.y - field_rect.position.y) / field_rect.size.y * 140.0, 0, 140))
		if placing_target:
			draft["k"] = [[roundf(normalized.x), roundf(normalized.y)]]
		else:
			var key := "u" if team_side == 0 else "h"
			var points: Array = draft[key]
			if selected_player < points.size():
				points[selected_player] = [roundf(normalized.x), roundf(normalized.y)]
		queue_redraw()
