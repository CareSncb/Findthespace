extends Control
class_name ProgressDashboard

signal back_requested

const AWARDS: Array[Dictionary] = [
	{"stars": 3, "fr": "Premières étoiles", "nl": "Eerste sterren", "mark": "✦"},
	{"stars": 10, "fr": "Chercheur d’espace", "nl": "Ruimtezoeker", "mark": "⚽"},
	{"stars": 25, "fr": "Lecteur du jeu", "nl": "Spellezer", "mark": "◈"},
	{"stars": 50, "fr": "Maître du placement", "nl": "Opstellingsmeester", "mark": "★"}
]
const TRAINING_NAMES: Dictionary = {
	"weak": {"fr": "Mes points à travailler", "nl": "Mijn werkpunten"},
	"press2": {"fr": "Pressing à deux", "nl": "Samen druk zetten"},
	"one2": {"fr": "Le une-deux", "nl": "De een-twee"},
	"back": {"fr": "Le repli", "nl": "Snel terug"},
	"set": {"fr": "Phases arrêtées", "nl": "Stilstaande fases"},
	"daily": {"fr": "Défi du jour", "nl": "Dagelijkse uitdaging"}
}

var _session: SessionData
var _history_mode := "all"
var _history_format := 0
var _history_rows: VBoxContainer
var _history_summary: Label
var _history_chart: _HistoryChart

func configure(session_data: SessionData) -> void:
	_session = session_data

func _ready() -> void:
	if _session != null:
		_build_screen()

func _build_screen() -> void:
	var background := MangaUi.backdrop(Color("#d9a521"))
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
	content.add_theme_constant_override("separation", 14)
	margin.add_child(content)

	var title := Label.new()
	title.text = Localization.text("progress_title", _session.language)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	content.add_child(title)
	var subtitle := Label.new()
	subtitle.text = Localization.text("progress_subtitle", _session.language)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 17)
	content.add_child(subtitle)

	_add_stat(content, Localization.text("progress_matches", _session.language), str(_session.matches_played), "⚽")
	_add_stat(content, Localization.text("progress_decisions", _session.language), str(_session.decisions_correct), "✓")
	var average_reaction := float(_session.reaction_ms_total) / float(_session.reaction_count) / 1000.0 if _session.reaction_count > 0 else -1.0
	_add_stat(content, Localization.text("progress_reaction", _session.language), "%.1f s" % average_reaction if average_reaction >= 0.0 else "—", "◷")
	_add_stat(content, Localization.text("progress_stars", _session.language), "%d  ★" % _session.stars_earned, "✦")
	_add_history(content)
	_add_position_insights(content)
	_add_mode_insights(content)
	_add_awards(content)
	_add_trophy_cabinet(content)
	_add_training(content)
	var back := Button.new()
	back.text = Localization.text("back_to_modes", _session.language)
	back.custom_minimum_size.y = 62
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(func() -> void: back_requested.emit())
	content.add_child(back)

func _add_stat(parent: VBoxContainer, caption: String, value: String, mark: String) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _card_style("#17334b"))
	parent.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var icon := Label.new()
	icon.text = mark
	icon.custom_minimum_size.x = 34
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 25)
	icon.add_theme_color_override("font_color", Color("#ffd66b"))
	row.add_child(icon)
	var label := Label.new()
	label.text = caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 17)
	row.add_child(label)
	var number := Label.new()
	number.text = value
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_font_size_override("font_size", 21)
	number.add_theme_color_override("font_color", Color("#9bf0b1"))
	row.add_child(number)

## Every cup of the web game with the progress of each challenge (TrophyBook).
func _add_trophy_cabinet(parent: VBoxContainer) -> void:
	var book := TrophyBook.load_default()
	var stats := _session.trophy_stats
	var won := book.won_ids(stats)
	var title := Label.new()
	title.name = "TrophyCabinetTitle"
	title.text = Localization.text("trophy_cabinet", _session.language) % [won.size(), book.cups.size()]
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#ffd66b"))
	parent.add_child(title)
	for cup_data: Dictionary in book.cups:
		var earned := won.has(String(cup_data["id"]))
		var colors: Array = cup_data.get("colors", ["#ffd23f", "#8d6a00"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _card_style(String(colors[0]) if earned else "#172332"))
		parent.add_child(card)
		var lines := VBoxContainer.new()
		lines.add_theme_constant_override("separation", 2)
		card.add_child(lines)
		var name_label := Label.new()
		var tier: Dictionary = cup_data.get("tier", {})
		var tier_text := String(tier.get(_session.language, ""))
		var group := String(cup_data.get("group", ""))
		if group.begins_with("position:"):
			# The tier is already in the name; say which place it is for.
			var place: Dictionary = ScenarioData.position_for(5, group.trim_prefix("position:"))
			tier_text = "%s · 5/5" % String(place.get(_session.language, ""))
			if bool(cup_data.get("hard", false)):
				tier_text += " · " + Localization.text("trophy_hard", _session.language)
		name_label.text = "%s %s%s" % ["🏆" if earned else "◇", TrophyBook.cup_name(cup_data, _session.language), "" if tier_text.is_empty() else "\n" + tier_text]
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.add_theme_font_size_override("font_size", 17)
		# Won cups are painted in their own colours: dark ink reads on all of them.
		var ink := Color("#10203a")
		name_label.add_theme_color_override("font_color", ink if earned else Color("#d7e2ee"))
		lines.add_child(name_label)
		for challenge: Dictionary in cup_data.get("challenges", []):
			var done := TrophyBook.challenge_progress(stats, challenge) >= 1.0
			var line := Label.new()
			var texts: Dictionary = challenge.get("text", {})
			var current := mini(TrophyBook.value(stats, String(challenge["stat"]), String(challenge.get("scope", ""))), int(challenge["goal"]))
			line.text = "%s %s%s" % ["✓" if done else "·", String(texts.get(_session.language, texts.get("fr", ""))), "" if done else "  (%d/%d)" % [current, int(challenge["goal"])]]
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.add_theme_font_size_override("font_size", 14)
			line.add_theme_color_override("font_color", ink if earned else (Color("#9bf0b1") if done else Color("#9aabba")))
			lines.add_child(line)

func _add_awards(parent: VBoxContainer) -> void:
	_add_section_title(parent, "progress_awards")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	parent.add_child(grid)
	for award: Dictionary in AWARDS:
		var earned := _session.stars_earned >= int(award["stars"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.y = 82
		card.add_theme_stylebox_override("panel", _card_style("#245b48" if earned else "#172332"))
		grid.add_child(card)
		var label := Label.new()
		label.text = "%s\n%s\n%d ★" % [
			String(award["mark"]) if earned else "◇",
			String(award[_session.language]),
			int(award["stars"])
		]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_color_override("font_color", Color("#ffd66b") if earned else Color("#9aabba"))
		card.add_child(label)
	var next_award: Dictionary = {}
	for award: Dictionary in AWARDS:
		if _session.stars_earned < int(award["stars"]):
			next_award = award
			break
	var nudge := Label.new()
	if next_award.is_empty():
		nudge.text = Localization.text("progress_all_awards", _session.language)
	else:
		nudge.text = Localization.text("progress_next_award", _session.language) % [int(next_award["stars"]), int(next_award["stars"]) - _session.stars_earned]
	nudge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nudge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nudge.add_theme_font_size_override("font_size", 16)
	parent.add_child(nudge)
	if _session.matches_played == 0:
		var empty := Label.new()
		empty.text = Localization.text("progress_empty", _session.language)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(empty)

func _add_history(parent: VBoxContainer) -> void:
	_add_section_title(parent, "progress_history")
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 8)
	var format_picker := OptionButton.new()
	format_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	format_picker.custom_minimum_size.y = 48
	format_picker.add_item(Localization.text("progress_all", _session.language), 0)
	for team_size: int in [5, 8, 11]:
		format_picker.add_item("%d v %d" % [team_size, team_size], team_size)
	format_picker.item_selected.connect(func(index: int) -> void: _history_format = int(format_picker.get_item_id(index)); _refresh_history())
	filters.add_child(format_picker)
	var mode_picker := OptionButton.new()
	mode_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_picker.custom_minimum_size.y = 48
	var modes: Array[Dictionary] = [
		{"id": "all", "fr": "Tous les modes", "nl": "Alle spelvormen"},
		{"id": "open_close", "fr": "Ouvrir ou fermer", "nl": "Openen of sluiten"},
		{"id": "choose_place", "fr": "Choisis ta place", "nl": "Kies je plek"},
		{"id": "true_match", "fr": "Vrai match", "nl": "Echte match"},
		{"id": "live", "fr": "Match en direct", "nl": "Live match"},
		{"id": "training", "fr": "Entraînement", "nl": "Training"},
		{"id": "coach", "fr": "Séries coach", "nl": "Coachreeksen"}
	]
	for index in range(modes.size()):
		mode_picker.add_item(String(modes[index][_session.language]), index)
		mode_picker.set_item_metadata(index, modes[index]["id"])
	mode_picker.item_selected.connect(func(index: int) -> void: _history_mode = String(mode_picker.get_item_metadata(index)); _refresh_history())
	filters.add_child(mode_picker)
	parent.add_child(filters)
	_history_summary = Label.new()
	_history_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(_history_summary)
	var trend_title := Label.new()
	trend_title.text = Localization.text("progress_history_trend", _session.language)
	trend_title.add_theme_font_size_override("font_size", 15)
	trend_title.add_theme_color_override("font_color", Color("#a8c1d5"))
	parent.add_child(trend_title)
	_history_chart = _HistoryChart.new()
	_history_chart.custom_minimum_size = Vector2(0, 84)
	_history_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(_history_chart)
	_history_rows = VBoxContainer.new()
	_history_rows.add_theme_constant_override("separation", 6)
	parent.add_child(_history_rows)
	_refresh_history()

func _refresh_history() -> void:
	if _history_rows == null:
		return
	for child in _history_rows.get_children():
		child.queue_free()
	var filtered: Array[Dictionary] = []
	var correct := 0
	var total := 0
	var reaction_ms := 0
	var reaction_count := 0
	for entry: Dictionary in _session.match_history:
		var format := int(entry.get("team_size", 5))
		var mode := String(entry.get("mode", ""))
		var category := "coach" if mode.begins_with("coach:") else "training" if mode.begins_with("theme:") or mode == "training" else mode
		if _history_format != 0 and format != _history_format:
			continue
		if _history_mode != "all" and category != _history_mode:
			continue
		filtered.append(entry)
		correct += int(entry.get("correct", 0))
		total += int(entry.get("total", 0))
		reaction_ms += int(entry.get("reaction_ms_total", 0))
		reaction_count += int(entry.get("reaction_count", 0))
	_history_summary.text = ("%d séance(s) · %d/%d décisions" if _session.language == "fr" else "%d sessie(s) · %d/%d beslissingen") % [filtered.size(), correct, total]
	if reaction_count > 0:
		_history_summary.text += Localization.text("progress_history_reaction", _session.language) % [float(reaction_ms) / float(reaction_count) / 1000.0]
	_history_chart.set_values(accuracy_series(filtered))
	if filtered.is_empty():
		var empty := Label.new()
		empty.text = Localization.text("progress_empty", _session.language)
		_history_rows.add_child(empty)
		return
	for index in range(filtered.size() - 1, maxi(-1, filtered.size() - 11), -1):
		var entry: Dictionary = filtered[index]
		var row := Label.new()
		var mode := String(entry.get("mode", ""))
		var team_size := int(entry.get("team_size", 5))
		var position := ScenarioData.position_for(team_size, String(entry.get("position_id", "gk")))
		var position_name := String(position.get(_session.language, position.get("fr", "")))
		var name := "Série coach" if mode.begins_with("coach:") else "Entraînement" if mode.begins_with("theme:") or mode == "training" else Localization.text("mode_true_match", _session.language) if mode == "true_match" else Localization.text("mode_live", _session.language) if mode == "live" else Localization.text("mode_choose_place", _session.language) if mode == "choose_place" else Localization.text("mode_open_close", _session.language)
		row.text = "%s  ·  %d v %d  ·  %s  ·  %s  ·  %d/%d  ·  ★%d" % [String(entry.get("date", "")), team_size, team_size, name, position_name, int(entry.get("correct", 0)), int(entry.get("total", 0)), int(entry.get("stars", 0))]
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_theme_font_size_override("font_size", 14)
		_history_rows.add_child(row)

static func accuracy_series(entries: Array[Dictionary]) -> Array[float]:
	var values: Array[float] = []
	var first_index := maxi(0, entries.size() - 8)
	for index in range(first_index, entries.size()):
		var entry: Dictionary = entries[index]
		var total := int(entry.get("total", 0))
		values.append(100.0 * float(entry.get("correct", 0)) / float(total) if total > 0 else 0.0)
	return values

func _add_training(parent: VBoxContainer) -> void:
	_add_section_title(parent, "progress_training")
	_add_training_trends(parent)
	for theme_id: String in ["weak", "press2", "one2", "back", "set", "daily"]:
		var value := training_best_for(_session.training_best, theme_id, _session.team_size, _session.position_id)
		var caption := String(TRAINING_NAMES[theme_id][_session.language])
		var score := Localization.text("progress_not_played", _session.language) if value < 0 else "%d / %d" % [value, ScenarioData.MATCH_SETTINGS["theme_situation_count"]]
		_add_training_row(parent, caption, score)

static func training_best_for(training_best: Dictionary, theme_id: String, team_size: int, position_id: String) -> int:
	var context_key := "%s:%d:%s" % [theme_id, team_size, position_id]
	return int(training_best.get(context_key, training_best.get(theme_id, -1)))

func _add_training_trends(parent: VBoxContainer) -> void:
	var theme_ids: Array[String] = ["weak", "press2", "one2", "back", "set", "daily"]
	var has_history := false
	for theme_id: String in theme_ids:
		if not training_runs_for(_session.training_history, theme_id, _session.team_size, _session.position_id).is_empty():
			has_history = true
			break
	if not has_history:
		return
	var card := PanelContainer.new()
	card.name = "TrainingTrendCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _card_style("#10283a"))
	parent.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	card.add_child(content)
	var heading := Label.new()
	heading.text = Localization.text("progress_training_trends", _session.language)
	heading.add_theme_font_size_override("font_size", 16)
	heading.add_theme_color_override("font_color", Color("#d6e5f1"))
	content.add_child(heading)
	for theme_id: String in theme_ids:
		var runs := training_runs_for(_session.training_history, theme_id, _session.team_size, _session.position_id)
		var summary := summarize_training_runs(runs)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		content.add_child(row)
		var name := Label.new()
		name.text = String(TRAINING_NAMES[theme_id][_session.language])
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.add_theme_font_size_override("font_size", 13)
		row.add_child(name)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(76, 14)
		bar.max_value = 100.0
		bar.value = float(summary.get("last_percent", 0))
		bar.show_percentage = false
		bar.tooltip_text = "%d%%" % int(summary.get("last_percent", 0))
		var bar_background := StyleBoxFlat.new()
		bar_background.bg_color = Color("#24384a")
		bar_background.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("background", bar_background)
		var bar_fill := StyleBoxFlat.new()
		bar_fill.bg_color = Color("#6cdda0") if float(summary.get("last_percent", 0)) >= 70.0 else Color("#f5b858")
		bar_fill.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("fill", bar_fill)
		row.add_child(bar)
		var score := Label.new()
		score.custom_minimum_size.x = 56
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score.add_theme_font_size_override("font_size", 13)
		if runs.is_empty():
			score.text = Localization.text("progress_not_played", _session.language)
			score.add_theme_font_size_override("font_size", 11)
			score.add_theme_color_override("font_color", Color("#9aabba"))
		else:
			var change := int(summary.get("change_points", 0))
			var marker := "↑" if change > 0 else "↓" if change < 0 else "•" if runs.size() > 1 else "—"
			score.text = "%d/%d %s" % [int(summary.get("last_correct", 0)), int(summary.get("last_total", 0)), marker]
			score.add_theme_color_override("font_color", Color("#9bf0b1") if change > 0 else Color("#ffd66b") if change < 0 else Color("#d6e5f1"))
		row.add_child(score)

static func training_runs_for(training_history: Dictionary, theme_id: String, team_size: int, position_id: String) -> Array[Dictionary]:
	var context_key := "%s:%d:%s" % [theme_id, team_size, position_id]
	var value: Variant = training_history.get(context_key, training_history.get(theme_id, []))
	var runs: Array[Dictionary] = []
	if value is Array:
		for entry: Variant in value:
			if entry is Dictionary:
				runs.append(entry)
	return runs

static func summarize_training_runs(runs: Array[Dictionary]) -> Dictionary:
	if runs.is_empty():
		return {"last_correct": 0, "last_total": 0, "last_percent": 0, "change_points": 0}
	var first: Dictionary = runs[0]
	var last: Dictionary = runs[runs.size() - 1]
	var first_total := int(first.get("total", 0))
	var last_total := int(last.get("total", 0))
	var first_percent := 100.0 * float(first.get("correct", 0)) / float(first_total) if first_total > 0 else 0.0
	var last_percent := 100.0 * float(last.get("correct", 0)) / float(last_total) if last_total > 0 else 0.0
	return {
		"last_correct": int(last.get("correct", 0)),
		"last_total": last_total,
		"last_percent": roundi(last_percent),
		"change_points": roundi(last_percent - first_percent)
	}

func _add_position_insights(parent: VBoxContainer) -> void:
	_add_section_title(parent, "progress_position_breakdown")
	var summaries := summarize_positions(_session.match_history)
	if summaries.is_empty():
		var empty := Label.new()
		empty.text = Localization.text("progress_empty", _session.language)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(empty)
		return
	for summary: Dictionary in summaries.slice(0, mini(summaries.size(), 6)):
		var team_size := int(summary.get("team_size", 5))
		var position := ScenarioData.position_for(team_size, String(summary.get("position_id", "gk")))
		var position_name := String(position.get(_session.language, position.get("fr", "")))
		var accuracy := roundi(100.0 * float(summary.get("correct", 0)) / maxf(float(summary.get("total", 0)), 1.0))
		var label := "%d v %d · %s" % [team_size, team_size, position_name]
		var score := "%d%% · %d %s" % [accuracy, int(summary.get("matches", 0)), Localization.text("matches_count", _session.language)]
		_add_training_row(parent, label, score)

func _add_mode_insights(parent: VBoxContainer) -> void:
	_add_section_title(parent, "progress_mode_breakdown")
	(parent.get_child(parent.get_child_count() - 1) as Label).name = "ModeSummaryTitle"
	var summaries := summarize_modes(_session.match_history)
	if summaries.is_empty():
		var empty := Label.new()
		empty.text = Localization.text("progress_empty", _session.language)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(empty)
		return
	for summary: Dictionary in summaries.slice(0, mini(summaries.size(), 8)):
		var team_size := int(summary.get("team_size", 5))
		var position := ScenarioData.position_for(team_size, String(summary.get("position_id", "gk")))
		var position_name := String(position.get(_session.language, position.get("fr", "")))
		var mode := String(summary.get("mode", ""))
		var mode_name := _mode_name(mode)
		var label := "%s · %d v %d · %s" % [mode_name, team_size, team_size, position_name]
		var accuracy := roundi(100.0 * float(summary.get("correct", 0)) / maxf(float(summary.get("total", 0)), 1.0))
		var score := "%d%% · %d %s" % [accuracy, int(summary.get("matches", 0)), Localization.text("matches_count", _session.language)]
		_add_training_row(parent, label, score)
		var open_total := int(summary.get("open_total", 0))
		var close_total := int(summary.get("close_total", 0))
		if open_total + close_total > 0:
			var state_detail := Label.new()
			state_detail.text = Localization.text("progress_mode_open_closed", _session.language) % [int(summary.get("open_correct", 0)), open_total, int(summary.get("close_correct", 0)), close_total]
			state_detail.add_theme_font_size_override("font_size", 13)
			state_detail.add_theme_color_override("font_color", Color("#a8c1d5"))
			parent.add_child(state_detail)
		var results := Label.new()
		results.text = Localization.text("progress_mode_outcomes", _session.language) % [int(summary.get("wins", 0)), int(summary.get("draws", 0)), int(summary.get("losses", 0))]
		results.add_theme_font_size_override("font_size", 13)
		results.add_theme_color_override("font_color", Color("#a8c1d5"))
		parent.add_child(results)

func _mode_name(mode: String) -> String:
	if mode.begins_with("theme:"):
		var theme_id := mode.trim_prefix("theme:")
		if TRAINING_NAMES.has(theme_id):
			return String(TRAINING_NAMES[theme_id][_session.language])
		return Localization.text("mode_training", _session.language)
	if mode == "coach" or mode.begins_with("coach:"):
		return "Série coach" if _session.language == "fr" else "Coachreeks"
	match mode:
		"open_close": return Localization.text("mode_open_close", _session.language)
		"choose_place": return Localization.text("mode_choose_place", _session.language)
		"true_match": return Localization.text("mode_true_match", _session.language)
		"live": return Localization.text("mode_live", _session.language)
		"training": return Localization.text("mode_training", _session.language)
	return Localization.text("mode_true_match", _session.language)

static func summarize_positions(history: Array[Dictionary]) -> Array[Dictionary]:
	var groups: Dictionary = {}
	for entry: Dictionary in history:
		var team_size := int(entry.get("team_size", 5))
		var position_id := String(entry.get("position_id", "gk"))
		var key := "%d:%s" % [team_size, position_id]
		var group: Dictionary = groups.get(key, {"team_size": team_size, "position_id": position_id, "correct": 0, "total": 0, "matches": 0})
		group["correct"] = int(group["correct"]) + int(entry.get("correct", 0))
		group["total"] = int(group["total"]) + int(entry.get("total", 0))
		group["matches"] = int(group["matches"]) + 1
		groups[key] = group
	var summaries: Array[Dictionary] = []
	for key: Variant in groups:
		summaries.append(groups[key])
	summaries.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		if int(first["matches"]) == int(second["matches"]):
			return int(first["total"]) > int(second["total"])
		return int(first["matches"]) > int(second["matches"])
	)
	return summaries

static func summarize_modes(history: Array[Dictionary]) -> Array[Dictionary]:
	var groups: Dictionary = {}
	for entry: Dictionary in history:
		var raw_mode := String(entry.get("mode", ""))
		var mode := "coach" if raw_mode.begins_with("coach:") else raw_mode
		var team_size := int(entry.get("team_size", 5))
		var position_id := String(entry.get("position_id", "gk"))
		var key := "%s:%d:%s" % [mode, team_size, position_id]
		var group: Dictionary = groups.get(key, {"mode": mode, "team_size": team_size, "position_id": position_id, "correct": 0, "total": 0, "matches": 0, "open_correct": 0, "open_total": 0, "close_correct": 0, "close_total": 0, "wins": 0, "draws": 0, "losses": 0})
		group["correct"] = int(group["correct"]) + int(entry.get("correct", 0))
		group["total"] = int(group["total"]) + int(entry.get("total", 0))
		group["matches"] = int(group["matches"]) + 1
		group["open_correct"] = int(group["open_correct"]) + int(entry.get("open_correct", 0))
		group["open_total"] = int(group["open_total"]) + int(entry.get("open_total", 0))
		group["close_correct"] = int(group["close_correct"]) + int(entry.get("close_correct", 0))
		group["close_total"] = int(group["close_total"]) + int(entry.get("close_total", 0))
		if mode == "live":
			var goals := int(entry.get("goals", 0))
			var conceded := int(entry.get("conceded", 0))
			if goals > conceded:
				group["wins"] = int(group["wins"]) + 1
			elif goals == conceded:
				group["draws"] = int(group["draws"]) + 1
			else:
				group["losses"] = int(group["losses"]) + 1
		else:
			var correct := int(entry.get("correct", 0))
			var missed := maxi(0, int(entry.get("total", 0)) - correct)
			if correct > missed:
				group["wins"] = int(group["wins"]) + 1
			elif correct == missed:
				group["draws"] = int(group["draws"]) + 1
			else:
				group["losses"] = int(group["losses"]) + 1
		groups[key] = group
	var summaries: Array[Dictionary] = []
	for key: Variant in groups:
		summaries.append(groups[key])
	summaries.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		if int(first["matches"]) == int(second["matches"]):
			return int(first["total"]) > int(second["total"])
		return int(first["matches"]) > int(second["matches"])
	)
	return summaries

func _add_training_row(parent: VBoxContainer, caption: String, score: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	var value := Label.new()
	value.text = score
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_color_override("font_color", Color("#9bf0b1") if score != Localization.text("progress_not_played", _session.language) else Color("#9aabba"))
	row.add_child(value)
	parent.add_child(row)

func _add_section_title(parent: VBoxContainer, key: String) -> void:
	var label := Label.new()
	label.text = Localization.text(key, _session.language)
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color("#ffd66b"))
	parent.add_child(label)

func _card_style(color: String) -> StyleBoxFlat:
	var style := MangaUi.panel_style(Color(color), 12)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style

class _HistoryChart extends Control:
	var _values: Array[float] = []

	func set_values(values: Array[float]) -> void:
		_values.clear()
		for value: float in values:
			_values.append(clampf(value, 0.0, 100.0))
		queue_redraw()

	func values() -> Array[float]:
		return _values.duplicate()

	func _draw() -> void:
		var bounds := Rect2(Vector2.ZERO, size)
		draw_rect(bounds, Color("#10283a"), true)
		if _values.is_empty() or size.x <= 0.0 or size.y <= 0.0:
			return
		var inset := 10.0
		var chart_height := maxf(size.y - inset * 2.0, 1.0)
		var threshold_y := inset + chart_height * 0.30
		draw_dashed_line(Vector2(inset, threshold_y), Vector2(size.x - inset, threshold_y), Color("#ffd66b", 0.7), 1.5, 5.0, 4.0, true)
		var gap := 7.0
		var available_width := maxf(size.x - inset * 2.0, 1.0)
		var bar_width := maxf((available_width - gap * float(_values.size() - 1)) / float(_values.size()), 3.0)
		for index in range(_values.size()):
			var ratio := _values[index] / 100.0
			var bar_height := maxf(chart_height * ratio, 3.0)
			var x := inset + float(index) * (bar_width + gap)
			var y := inset + chart_height - bar_height
			var color := Color("#6cdda0") if _values[index] >= 70.0 else Color("#f5b858")
			draw_rect(Rect2(x, y, minf(bar_width, size.x - x - inset), bar_height), color, true)
