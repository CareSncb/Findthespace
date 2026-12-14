extends Control
class_name ParentDashboard

signal back_requested
signal coach_requested
signal profile_deleted

const PARENT_PIN := "0000"
const LIMIT_OPTIONS: Array[int] = [0, 3, 5, 8, 12]
const MODE_LABELS: Dictionary = {
	"open_close": {"fr": "Ouvrir ou fermer", "nl": "Openen of sluiten"},
	"choose_place": {"fr": "Choisis ta place", "nl": "Kies je plek"},
	"true_match": {"fr": "Vrai match", "nl": "Echte match"},
	"live": {"fr": "Match en direct", "nl": "Live match"},
	"training": {"fr": "Entraînement ciblé", "nl": "Gericht trainen"},
}

var _session: SessionData
var _pin := ""
var _gate: Control
var _pin_feedback: Label
var _backup_edit: TextEdit
var _backup_status: Label
var _restore_armed := false
var _reset_armed := false
var _delete_armed := false
var _dashboard_scroll: ScrollContainer

func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session == null:
		return
	var background := MangaUi.backdrop(Color("#3a9e8f"))
	add_child(background)
	_show_gate()

func _show_gate() -> void:
	_gate = CenterContainer.new()
	_gate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_gate)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 280.0
	panel.add_theme_stylebox_override("panel", _card_style("#10253a"))
	_gate.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	var title := Label.new()
	title.text = Localization.text("parent_pin_title", _session.language)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	content.add_child(title)
	var prompt := Label.new()
	prompt.text = Localization.text("parent_pin_prompt", _session.language)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(prompt)
	var dots := Label.new()
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dots.add_theme_font_size_override("font_size", 30)
	dots.add_theme_color_override("font_color", Color("#ffd66b"))
	dots.name = "PinDots"
	content.add_child(dots)
	_pin_feedback = Label.new()
	_pin_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pin_feedback.add_theme_color_override("font_color", Color("#ff8b86"))
	content.add_child(_pin_feedback)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	content.add_child(grid)
	for key: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "⌫", "0", "✓"]:
		var button := Button.new()
		button.text = key
		button.custom_minimum_size = Vector2(68.0, 58.0)
		button.add_theme_font_size_override("font_size", 23)
		button.pressed.connect(_on_pin_key.bind(key, dots))
		grid.add_child(button)
	var back := Button.new()
	back.text = Localization.text("back_to_modes", _session.language)
	back.custom_minimum_size.y = 56
	back.pressed.connect(func() -> void: back_requested.emit())
	content.add_child(back)

func _on_pin_key(key: String, dots: Label) -> void:
	if key == "⌫":
		_pin = _pin.substr(0, maxi(0, _pin.length() - 1))
	elif key == "✓":
		if _pin == PARENT_PIN:
			_gate.queue_free()
			_build_dashboard.call_deferred()
			return
		_pin = ""
		_pin_feedback.text = Localization.text("parent_pin_error", _session.language)
	else:
		if _pin.length() < 4:
			_pin += key
			_pin_feedback.text = ""
	if _pin.length() == 4 and key != "⌫":
		if _pin == PARENT_PIN:
			_gate.queue_free()
			_build_dashboard.call_deferred()
			return
		_pin_feedback.text = Localization.text("parent_pin_error", _session.language)
		_pin = ""
	dots.text = "●  ".repeat(_pin.length()) + "○  ".repeat(4 - _pin.length())

func _build_dashboard() -> void:
	var scroll := ScrollContainer.new()
	_dashboard_scroll = scroll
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
	content.add_theme_constant_override("separation", 14)
	margin.add_child(content)
	var title := Label.new()
	title.text = Localization.text("parent_title", _session.language)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 29)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	content.add_child(title)
	var summary := Label.new()
	summary.text = Localization.text("parent_summary", _session.language) % [
		_session.matches_played,
		_session.decisions_correct,
		_session.decisions_total,
		_session.stars_earned
	]
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.add_theme_font_size_override("font_size", 17)
	content.add_child(summary)
	_add_limit_settings(content)
	var coach := Button.new()
	coach.text = "Atelier de scénarios" if _session.language == "fr" else "Scenarioatelier"
	coach.custom_minimum_size.y = 58
	coach.add_theme_font_size_override("font_size", 18)
	coach.pressed.connect(func() -> void: _session.save_profile(); coach_requested.emit())
	content.add_child(coach)
	_add_backup_tools(content)
	_add_history(content)
	_add_focus(content)
	_add_report_button(content)
	_add_reset_tools(content)
	var privacy := Label.new()
	privacy.text = Localization.text("parent_privacy", _session.language)
	privacy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	privacy.add_theme_font_size_override("font_size", 15)
	privacy.add_theme_color_override("font_color", Color("#bccbdd"))
	content.add_child(privacy)
	var back := Button.new()
	back.text = Localization.text("back_to_modes", _session.language)
	back.custom_minimum_size.y = 60
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(func() -> void: back_requested.emit())
	content.add_child(back)

func _add_limit_settings(parent: VBoxContainer) -> void:
	var card := _card(parent, Localization.text("parent_daily_limit", _session.language))
	var summary := Label.new()
	var todays_count := _session.matches_played_today()
	summary.text = "%d / %s" % [todays_count, Localization.text("parent_no_limit", _session.language) if _session.daily_match_limit == 0 else str(_session.daily_match_limit)]
	card.add_child(summary)
	var options := OptionButton.new()
	options.custom_minimum_size.y = 54
	for value: int in LIMIT_OPTIONS:
		options.add_item(Localization.text("parent_no_limit", _session.language) if value == 0 else Localization.text("parent_set_limit", _session.language) % value, value)
	options.select(LIMIT_OPTIONS.find(_session.daily_match_limit))
	options.item_selected.connect(func(index: int) -> void:
		_session.daily_match_limit = LIMIT_OPTIONS[index]
		_session.save_profile()
		summary.text = "%d / %s" % [
			_session.matches_played_today(),
			Localization.text("parent_no_limit", _session.language) if _session.daily_match_limit == 0 else str(_session.daily_match_limit)
		]
	)
	card.add_child(options)
	var explanation := Label.new()
	explanation.text = Localization.text("parent_limit_info", _session.language)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation.add_theme_font_size_override("font_size", 15)
	card.add_child(explanation)

func _add_history(parent: VBoxContainer) -> void:
	var card := _card(parent, Localization.text("parent_history", _session.language))
	if _session.match_history.is_empty():
		var empty := Label.new()
		empty.text = Localization.text("parent_no_history", _session.language)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(empty)
		return
	for index in range(_session.match_history.size() - 1, maxi(-1, _session.match_history.size() - 11), -1):
		var entry: Dictionary = _session.match_history[index]
		var row := Label.new()
		var mode := String(entry.get("mode", "open_close"))
		var team_size := int(entry.get("team_size", 5))
		var position := ScenarioData.position_for(team_size, String(entry.get("position_id", "gk")))
		var position_name := String(position.get(_session.language, position.get("fr", "")))
		if mode.begins_with("theme:"):
			mode = "training"
		var mode_name := ("Série coach" if _session.language == "fr" else "Coachreeks") if mode.begins_with("coach:") else String(MODE_LABELS.get(mode, MODE_LABELS["open_close"]).get(_session.language, ""))
		row.text = "%s  ·  %d v %d  ·  %s  ·  %s  ·  %d/%d  ·  ★%d" % [
			String(entry.get("date", "")),
			team_size,
			team_size,
			mode_name,
			position_name,
			int(entry.get("correct", 0)),
			int(entry.get("total", 0)),
			int(entry.get("stars", 0))
		]
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_theme_font_size_override("font_size", 15)
		card.add_child(row)

func _add_report_button(parent: VBoxContainer) -> void:
	var button := Button.new()
	button.text = Localization.text("parent_report", _session.language)
	button.custom_minimum_size.y = 62
	button.add_theme_font_size_override("font_size", 17)
	button.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_build_coach_report())
		button.text = Localization.text("parent_report_copied", _session.language)
	)
	parent.add_child(button)

func _build_coach_report() -> String:
	var accuracy := 100.0 * float(_session.decisions_correct) / maxf(float(_session.decisions_total), 1.0)
	var report_lines: Array[String] = [
		Localization.text("app_title", _session.language),
		_session.player_name,
		Localization.text("progress_matches", _session.language) + ": %d" % _session.matches_played,
		Localization.text("progress_decisions", _session.language) + ": %d%%" % roundi(accuracy),
		Localization.text("progress_stars", _session.language) + ": %d" % _session.stars_earned
	]
	if _session.reaction_count > 0:
		report_lines.append(Localization.text("parent_report_reaction", _session.language) % [float(_session.reaction_ms_total) / float(_session.reaction_count) / 1000.0])
	var positions := ProgressDashboard.summarize_positions(_session.match_history)
	if not positions.is_empty():
		report_lines.append(Localization.text("parent_report_positions", _session.language))
		for summary: Dictionary in positions.slice(0, mini(positions.size(), 6)):
			var team_size := int(summary.get("team_size", 5))
			var position := ScenarioData.position_for(team_size, String(summary.get("position_id", "gk")))
			var position_name := String(position.get(_session.language, position.get("fr", "")))
			var correct := int(summary.get("correct", 0))
			var total := int(summary.get("total", 0))
			report_lines.append(Localization.text("parent_report_position_line", _session.language) % [team_size, team_size, position_name, roundi(100.0 * float(correct) / maxf(float(total), 1.0)), correct, total])
	for focus_item: String in _focus_items():
		report_lines.append("• " + focus_item)
	return "\n".join(report_lines)

func _add_reset_tools(parent: VBoxContainer) -> void:
	var card := _card(parent, "Réinitialisation du profil" if _session.language == "fr" else "Profiel opnieuw instellen")
	var reset := Button.new()
	reset.text = "Effacer la progression" if _session.language == "fr" else "Voortgang wissen"
	reset.custom_minimum_size.y = 56
	reset.pressed.connect(func() -> void:
		if not _reset_armed:
			_reset_armed = true
			_backup_status.text = "Touchez encore pour effacer scores, trophées et historique." if _session.language == "fr" else "Tik opnieuw om scores, trofeeën en geschiedenis te wissen."
			return
		_reset_armed = false
		_session.reset_progress()
		_session.save_profile()
		if is_instance_valid(_dashboard_scroll):
			_dashboard_scroll.queue_free()
		call_deferred("_build_dashboard")
	)
	card.add_child(reset)
	var delete := Button.new()
	delete.text = "Supprimer ce profil" if _session.language == "fr" else "Dit profiel verwijderen"
	delete.custom_minimum_size.y = 56
	delete.add_theme_color_override("font_color", Color("#ffb4a8"))
	delete.pressed.connect(func() -> void:
		if not _delete_armed:
			_delete_armed = true
			_backup_status.text = "Touchez encore pour supprimer définitivement ce joueur et son profil." if _session.language == "fr" else "Tik opnieuw om deze speler en dit profiel definitief te verwijderen."
			return
		if _session.delete_active_profile():
			profile_deleted.emit()
	)
	card.add_child(delete)

func _add_backup_tools(parent: VBoxContainer) -> void:
	var card := _card(parent, "Sauvegarde du profil" if _session.language == "fr" else "Profielback-up")
	var explanation := Label.new()
	explanation.text = "Le code conserve ce profil sur un autre appareil. La restauration remplace les données de ce joueur." if _session.language == "fr" else "Met deze code bewaar je dit profiel op een ander toestel. Herstellen vervangt de gegevens van deze speler."
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(explanation)
	_backup_edit = TextEdit.new()
	_backup_edit.custom_minimum_size = Vector2(0, 100)
	_backup_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_backup_edit.placeholder_text = "Code de sauvegarde" if _session.language == "fr" else "Back-upcode"
	card.add_child(_backup_edit)
	var actions := HBoxContainer.new()
	var copy := Button.new()
	copy.text = "Créer et copier" if _session.language == "fr" else "Maken en kopiëren"
	copy.custom_minimum_size.y = 54
	copy.pressed.connect(func() -> void:
		_backup_edit.text = _session.create_backup_code()
		DisplayServer.clipboard_set(_backup_edit.text)
		_backup_status.text = "Code copié." if _session.language == "fr" else "Code gekopieerd."
	)
	actions.add_child(copy)
	var restore := Button.new()
	restore.text = "Restaurer" if _session.language == "fr" else "Herstellen"
	restore.custom_minimum_size.y = 54
	restore.pressed.connect(func() -> void:
		if not _restore_armed:
			_restore_armed = true
			_backup_status.text = "Touchez encore pour remplacer ce profil." if _session.language == "fr" else "Tik opnieuw om dit profiel te vervangen."
			return
		_restore_armed = false
		if _session.restore_backup_code(_backup_edit.text):
			_session.save_profile()
			_backup_status.text = "Profil restauré." if _session.language == "fr" else "Profiel hersteld."
		else:
			_backup_status.text = "Code invalide ou profil différent." if _session.language == "fr" else "Ongeldige code of ander profiel."
	)
	actions.add_child(restore)
	card.add_child(actions)
	_backup_status = Label.new()
	_backup_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(_backup_status)

func _add_focus(parent: VBoxContainer) -> void:
	var card := _card(parent, Localization.text("parent_focus", _session.language))
	var items := _focus_items()
	if items.is_empty():
		var empty := Label.new()
		empty.text = Localization.text("parent_no_focus", _session.language)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(empty)
		return
	for item: String in items:
		var label := Label.new()
		label.text = "• " + item
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 16)
		card.add_child(label)

func _focus_items() -> Array[String]:
	var misses := _session.scenario_misses_for_active_player()
	var scenario_lookup: Dictionary = {}
	for scenario: Dictionary in ScenarioData.tactical_scenarios_for(_session.team_size, _session.position_id):
		scenario_lookup[String(scenario.get("id", ""))] = scenario
	var ids: Array = misses.keys()
	ids.sort_custom(func(a: Variant, b: Variant) -> bool: return int(misses[a]) > int(misses[b]))
	var result: Array[String] = []
	for scenario_id: Variant in ids.slice(0, 3):
		var scenario: Dictionary = scenario_lookup.get(String(scenario_id), {})
		if scenario.is_empty():
			continue
		var tip: Variant = scenario.get("tip", {})
		var guidance := String(tip.get(_session.language, tip.get("fr", ""))) if tip is Dictionary else ""
		if not guidance.is_empty():
			result.append("%d× %s" % [int(misses[scenario_id]), guidance])
	return result

func _card(parent: VBoxContainer, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _card_style("#10253a"))
	parent.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 19)
	heading.add_theme_color_override("font_color", Color("#ffd66b"))
	content.add_child(heading)
	return content

func _card_style(color: String) -> StyleBoxFlat:
	return MangaUi.panel_style(Color(color), 14)

