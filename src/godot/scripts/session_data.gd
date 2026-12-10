extends RefCounted
class_name SessionData

const SAVE_PATH: String = "user://find_the_space_profile.json"

var player_name: String = ""
var language: String = "nl"
var team_size: int = 5
var position_id: String = "gk"
var matches_played: int = 0
var decisions_correct: int = 0
var training_sessions: int = 0
var training_best: Dictionary = {}
var scenario_misses: Dictionary = {}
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
	matches_played = 0
	decisions_correct = 0
	training_sessions = 0
	training_best = {}
	scenario_misses = {}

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

func _write_store() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"version": 2, "active_profile_id": active_profile_id, "profiles": profiles}))
	file.close()
	return true

func _profile_data() -> Dictionary:
	return {
		"id": active_profile_id,
		"player_name": player_name,
		"language": language,
		"team_size": team_size,
		"position_id": position_id,
		"matches_played": matches_played,
		"decisions_correct": decisions_correct,
		"training_sessions": training_sessions,
		"training_best": training_best.duplicate(true),
		"scenario_misses": scenario_misses.duplicate(true),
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
	matches_played = int(data.get("matches_played", 0))
	decisions_correct = int(data.get("decisions_correct", 0))
	training_sessions = int(data.get("training_sessions", 0))
	var saved_training_best: Variant = data.get("training_best", {})
	training_best = saved_training_best.duplicate(true) if saved_training_best is Dictionary else {}
	var saved_scenario_misses: Variant = data.get("scenario_misses", {})
	scenario_misses = saved_scenario_misses.duplicate(true) if saved_scenario_misses is Dictionary else {}

func record_match(report: Dictionary) -> void:
	matches_played += 1
	decisions_correct += int(report.get("correct", 0))

func record_training(theme_id: String, report: Dictionary) -> void:
	training_sessions += 1
	var score := int(report.get("correct", 0))
	training_best[theme_id] = maxi(score, int(training_best.get(theme_id, 0)))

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

func _make_profile_id(name: String) -> String:
	return name.strip_edges().to_lower()
