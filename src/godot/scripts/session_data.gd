extends RefCounted
class_name SessionData

const SAVE_PATH: String = "user://find_the_space_profile.json"
const MATCH_HISTORY_LIMIT: int = 80

var player_name: String = ""
var language: String = "nl"
var team_size: int = 5
var position_id: String = "gk"
var skin_tone: int = 1
var hair_style: int = 0
var kit_style: int = 0
var matches_played: int = 0
var decisions_correct: int = 0
var decisions_total: int = 0
var reaction_ms_total: int = 0
var reaction_count: int = 0
var stars_earned: int = 0
var daily_match_limit: int = 0
var daily_matches_played: int = 0
var daily_match_date: String = ""
var match_history: Array[Dictionary] = []
var training_sessions: int = 0
var training_best: Dictionary = {}
var training_history: Dictionary = {}
var scenario_misses: Dictionary = {}
var coach_series: Array[Dictionary] = []
## Counters read by the trophy challenges (see TrophyBook).
var trophy_stats: Dictionary = {}
var profiles: Array[Dictionary] = []
var active_profile_id: String = ""

## Load the multi-player store, or migrate the previous single-player save.
func load_profile() -> void:
	profiles.clear()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return
	var saved_profiles: Variant = parsed.get("profiles", null)
	if saved_profiles is Array:
		for saved_profile: Variant in saved_profiles:
			if saved_profile is Dictionary and not String(saved_profile.get("id", "")).is_empty():
				profiles.append(saved_profile.duplicate(true))
		active_profile_id = String(parsed.get("active_profile_id", ""))
		if not has_profile_id(active_profile_id) and not profiles.is_empty():
			active_profile_id = String(profiles[0].get("id", ""))
		if not active_profile_id.is_empty():
			select_profile(active_profile_id)
		return

	## Preserve the old single-player save as the first profile without dropping progress.
	_apply_profile_data(parsed)
	active_profile_id = _make_profile_id(player_name)
	profiles.append(_profile_data())
	save_profile()

func has_profiles() -> bool:
	return not profiles.is_empty()

func list_profiles() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for profile: Dictionary in profiles:
		result.append(profile.duplicate(true))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("last_played", 0)) > int(b.get("last_played", 0))
	)
	return result

func has_profile_id(profile_id: String) -> bool:
	for profile: Dictionary in profiles:
		if String(profile.get("id", "")) == profile_id:
			return true
	return false

func profile_name_exists(candidate: String, except_id: String = "") -> bool:
	var normalized := candidate.strip_edges().to_lower()
	for profile: Dictionary in profiles:
		if String(profile.get("id", "")) == except_id:
			continue
		if String(profile.get("player_name", "")).strip_edges().to_lower() == normalized:
			return true
	return false

func prepare_new_profile() -> void:
	active_profile_id = ""
	player_name = ""
	team_size = 5
	position_id = "gk"
	skin_tone = 1
	hair_style = 0
	kit_style = 0
	matches_played = 0
	decisions_correct = 0
	decisions_total = 0
	reaction_ms_total = 0
	reaction_count = 0
	stars_earned = 0
	daily_match_limit = 0
	daily_matches_played = 0
	daily_match_date = ""
	match_history.clear()
	training_sessions = 0
	training_best = {}
	training_history = {}
	scenario_misses = {}
	coach_series.clear()
	trophy_stats = {}

func select_profile(profile_id: String) -> bool:
	for profile: Dictionary in profiles:
		if String(profile.get("id", "")) == profile_id:
			active_profile_id = profile_id
			_apply_profile_data(profile)
			_save_active_profile()
			return true
	return false

## Save the active player, creating a profile if the form has just been completed.
func save_profile() -> bool:
	if player_name.strip_edges().is_empty():
		return false
	if active_profile_id.is_empty():
		if profile_name_exists(player_name):
			return false
		active_profile_id = _make_profile_id(player_name)
	_save_active_profile()
	return _write_store()

func reset_progress() -> void:
	matches_played = 0
	decisions_correct = 0
	decisions_total = 0
	reaction_ms_total = 0
	reaction_count = 0
	stars_earned = 0
	match_history.clear()
	training_sessions = 0
	training_best.clear()
	training_history.clear()
	scenario_misses.clear()
	trophy_stats = {}
	kit_style = 0

func delete_active_profile(store_path: String = SAVE_PATH) -> bool:
	if active_profile_id.is_empty():
		return false
	for index in range(profiles.size() - 1, -1, -1):
		if String(profiles[index].get("id", "")) == active_profile_id:
			profiles.remove_at(index)
	active_profile_id = ""
	return _write_store(store_path)

func create_backup_code() -> String:
	var payload := {"version": 1, "profile": _profile_data()}
	return Marshalls.utf8_to_base64(JSON.stringify(payload)).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")

func restore_backup_code(code: String) -> bool:
	var raw := code.strip_edges()
	if raw.length() < 24 or raw.length() > 500000:
		return false
	for character in raw:
		var value := character.unicode_at(0)
		if not ((value >= 48 and value <= 57) or (value >= 65 and value <= 90) or (value >= 97 and value <= 122) or character in ["-", "_"]):
			return false
	var normalized := raw.replace("-", "+").replace("_", "/")
	normalized += "=".repeat((4 - normalized.length() % 4) % 4)
	var parser := JSON.new()
	if parser.parse(Marshalls.base64_to_raw(normalized).get_string_from_utf8()) != OK:
		return false
	var decoded: Variant = parser.data
	if not (decoded is Dictionary) or int(decoded.get("version", 0)) != 1:
		return false
	var profile: Variant = decoded.get("profile", null)
	if not (profile is Dictionary) or String(profile.get("id", "")) != active_profile_id or String(profile.get("player_name", "")).strip_edges().to_lower() != player_name.strip_edges().to_lower():
		return false
	if int(profile.get("team_size", 0)) not in [5, 8, 11] or not (profile.get("match_history", []) is Array):
		return false
	var restored_series: Array[Dictionary] = []
	var source_series: Variant = profile.get("coach_series", [])
	if source_series is Array:
		for candidate: Variant in source_series:
			if not (candidate is Dictionary):
				continue
			var questions: Variant = candidate.get("questions", null)
			if not (questions is Array) or questions.is_empty() or questions.size() > CoachSeriesData.MAX_QUESTIONS:
				continue
			var question_shapes_valid := true
			for question: Variant in questions:
				if not (question is Dictionary):
					question_shapes_valid = false
					break
			if not question_shapes_valid:
				continue
			var verified := CoachSeriesData.import_code(CoachSeriesData.export_code(candidate))
			if not verified.is_empty():
				restored_series.append(verified)
			if restored_series.size() >= CoachSeriesData.MAX_SERIES:
				break
	profile["coach_series"] = restored_series
	_apply_profile_data(profile)
	return true

func _save_active_profile() -> void:
	var payload := _profile_data()
	var found := false
	for index in range(profiles.size()):
		if String(profiles[index].get("id", "")) == active_profile_id:
			profiles[index] = payload
			found = true
			break
	if not found:
		profiles.append(payload)

func _write_store(store_path: String = SAVE_PATH) -> bool:
	var file := FileAccess.open(store_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"version": 3, "active_profile_id": active_profile_id, "profiles": profiles}))
	file.close()
	return true

func _profile_data() -> Dictionary:
	return {
		"id": active_profile_id,
		"player_name": player_name,
		"language": language,
		"team_size": team_size,
		"position_id": position_id,
		"skin_tone": skin_tone,
		"hair_style": hair_style,
		"kit_style": kit_style,
		"matches_played": matches_played,
		"decisions_correct": decisions_correct,
		"decisions_total": decisions_total,
		"reaction_ms_total": reaction_ms_total,
		"reaction_count": reaction_count,
		"stars_earned": stars_earned,
		"daily_match_limit": daily_match_limit,
		"daily_matches_played": daily_matches_played,
		"daily_match_date": daily_match_date,
		"match_history": match_history.duplicate(true),
		"training_sessions": training_sessions,
		"training_best": training_best.duplicate(true),
		"training_history": training_history.duplicate(true),
		"scenario_misses": scenario_misses.duplicate(true),
		"coach_series": coach_series.duplicate(true),
		"trophy_stats": trophy_stats.duplicate(true),
		"last_played": int(Time.get_unix_time_from_system())
	}

func _apply_profile_data(data: Dictionary) -> void:
	player_name = String(data.get("player_name", ""))
	language = String(data.get("language", "nl"))
	if language not in ["fr", "nl"]:
		language = "nl"
	team_size = int(data.get("team_size", 5))
	if team_size not in [5, 8, 11]:
		team_size = 5
	position_id = String(data.get("position_id", "gk"))
	position_id = String(ScenarioData.position_for(team_size, position_id).get("id", "gk"))
	skin_tone = clampi(int(data.get("skin_tone", 1)), 0, 3)
	hair_style = clampi(int(data.get("hair_style", 0)), 0, 2)
	kit_style = clampi(int(data.get("kit_style", 0)), 0, ProfileSetup.KIT_UNLOCK_STARS.size() - 1)
	matches_played = int(data.get("matches_played", 0))
	decisions_correct = int(data.get("decisions_correct", 0))
	decisions_total = maxi(decisions_correct, int(data.get("decisions_total", decisions_correct)))
	reaction_ms_total = maxi(0, int(data.get("reaction_ms_total", 0)))
	reaction_count = maxi(0, int(data.get("reaction_count", 0)))
	stars_earned = maxi(0, int(data.get("stars_earned", 0)))
	daily_match_limit = clampi(int(data.get("daily_match_limit", 0)), 0, 12)
	if daily_match_limit not in [0, 3, 5, 8, 12]:
		daily_match_limit = 0
	daily_match_date = String(data.get("daily_match_date", ""))
	daily_matches_played = maxi(0, int(data.get("daily_matches_played", 0)))
	var saved_history: Variant = data.get("match_history", [])
	match_history.clear()
	if saved_history is Array:
		for entry: Variant in saved_history:
			if entry is Dictionary:
				match_history.append(entry.duplicate(true))
	match_history = match_history.slice(maxi(0, match_history.size() - MATCH_HISTORY_LIMIT))
	training_sessions = int(data.get("training_sessions", 0))
	var saved_training_best: Variant = data.get("training_best", {})
	training_best = saved_training_best.duplicate(true) if saved_training_best is Dictionary else {}
	var saved_training_history: Variant = data.get("training_history", {})
	training_history = saved_training_history.duplicate(true) if saved_training_history is Dictionary else {}
	for history_key: Variant in training_history.keys():
		var runs_value: Variant = training_history[history_key]
		var valid_runs: Array[Dictionary] = []
		if runs_value is Array:
			for run: Variant in runs_value:
				if run is Dictionary:
					var total := maxi(0, int(run.get("total", 0)))
					valid_runs.append({"date": String(run.get("date", "")), "correct": clampi(int(run.get("correct", 0)), 0, total), "total": total})
		training_history[history_key] = valid_runs.slice(maxi(0, valid_runs.size() - 30))
	var saved_scenario_misses: Variant = data.get("scenario_misses", {})
	scenario_misses = saved_scenario_misses.duplicate(true) if saved_scenario_misses is Dictionary else {}
	var saved_trophy_stats: Variant = data.get("trophy_stats", {})
	trophy_stats = saved_trophy_stats.duplicate(true) if saved_trophy_stats is Dictionary else {}
	coach_series.clear()
	var saved_coach_series: Variant = data.get("coach_series", [])
	if saved_coach_series is Array:
		for series: Variant in saved_coach_series:
			if series is Dictionary and Array(series.get("questions", [])).size() > 0:
				coach_series.append(series.duplicate(true))

func can_start_session() -> bool:
	return daily_match_limit <= 0 or _matches_today() < daily_match_limit

func matches_played_today() -> int:
	return _matches_today()

func record_match(report: Dictionary, mode: String = "") -> void:
	var today := Time.get_date_string_from_system()
	if daily_match_date != today:
		daily_match_date = today
		daily_matches_played = 0
	matches_played += 1
	decisions_correct += int(report.get("correct", 0))
	decisions_total += int(report.get("total", 0))
	var match_reaction_total := 0
	var match_reaction_count := 0
	var open_correct := 0
	var open_total := 0
	var close_correct := 0
	var close_total := 0
	for event: Dictionary in report.get("scenario_events", []):
		var response_ms := int(event.get("response_ms", -1))
		if response_ms >= 0:
			match_reaction_total += response_ms
			match_reaction_count += 1
		var state := String(event.get("state", ""))
		if state == "open":
			open_total += 1
			if bool(event.get("correct", false)):
				open_correct += 1
		elif state == "close":
			close_total += 1
			if bool(event.get("correct", false)):
				close_correct += 1
	reaction_ms_total += match_reaction_total
	reaction_count += match_reaction_count
	stars_earned += clampi(int(report.get("stars", 0)), 0, 3)
	daily_matches_played += 1
	match_history.append({
		"date": today,
		"mode": mode,
		"team_size": team_size,
		"position_id": position_id,
		"correct": int(report.get("correct", 0)),
		"total": int(report.get("total", 0)),
		"reaction_ms_total": match_reaction_total,
		"reaction_count": match_reaction_count,
		"stars": clampi(int(report.get("stars", 0)), 0, 3),
		"goals": int(report.get("team_goals", 0)),
		"conceded": int(report.get("opponent_goals", 0)),
		"open_correct": open_correct,
		"open_total": open_total,
		"close_correct": close_correct,
		"close_total": close_total
	})
	if match_history.size() > MATCH_HISTORY_LIMIT:
		match_history.pop_front()
	var position := ScenarioData.position_for(team_size, position_id)
	TrophyBook.load_default().record_match(trophy_stats, report, {
		"mode": mode, "team_size": team_size, "position_id": position_id,
		"role": String(position.get("role", "")), "date": today
	})

## Ids of the cups this profile has won.
func won_trophies() -> Array[String]:
	return TrophyBook.load_default().won_ids(trophy_stats)

func record_training(theme_id: String, report: Dictionary) -> void:
	training_sessions += 1
	var total := maxi(0, int(report.get("total", report.get("correct", 0))))
	var score := clampi(int(report.get("correct", 0)), 0, total)
	training_best[theme_id] = maxi(score, int(training_best.get(theme_id, 0)))
	var runs_value: Variant = training_history.get(theme_id, [])
	var runs: Array[Dictionary] = []
	if runs_value is Array:
		for run: Variant in runs_value:
			if run is Dictionary:
				runs.append(run.duplicate(true))
	runs.append({"date": Time.get_date_string_from_system(), "correct": score, "total": total})
	if runs.size() > 30:
		runs.pop_front()
	training_history[theme_id] = runs

func record_scenario_result(scenario_id: String, correct: bool) -> void:
	if scenario_id.is_empty():
		return
	var context_key := "%d:%s" % [team_size, position_id]
	var context_value: Variant = scenario_misses.get(context_key, {})
	var counts: Dictionary = context_value if context_value is Dictionary else {}
	var count := int(counts.get(scenario_id, 0))
	count = maxi(0, count - 1) if correct else count + 1
	if count == 0:
		counts.erase(scenario_id)
	else:
		counts[scenario_id] = count
	scenario_misses[context_key] = counts

func scenario_misses_for_active_player() -> Dictionary:
	var context_key := "%d:%s" % [team_size, position_id]
	var context_value: Variant = scenario_misses.get(context_key, {})
	return context_value.duplicate(true) if context_value is Dictionary else {}

func _matches_today() -> int:
	return daily_matches_played if daily_match_date == Time.get_date_string_from_system() else 0

func _make_profile_id(name: String) -> String:
	return name.strip_edges().to_lower()
