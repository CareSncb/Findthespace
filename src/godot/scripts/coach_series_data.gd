extends RefCounted
class_name CoachSeriesData

const MAX_QUESTIONS := 12
const MAX_SERIES := 20

static func create_series(title: String, team_size: int, position_id: String) -> Dictionary:
	var valid_position := String(ScenarioData.position_for(team_size, position_id).get("id", "gk"))
	return {
		"id": "coach_%s" % str(int(Time.get_unix_time_from_system() * 1000.0)) + "_%d" % randi_range(0, 9999),
		"title": title.strip_edges().left(60),
		"team_size": team_size,
		"position_id": valid_position,
		"questions": []
	}

static func default_question(team_size: int) -> Dictionary:
	var positions: Array = ScenarioData.positions_for(team_size)
	var our_team: Array = []
	var opponents: Array = []
	for position: Dictionary in positions:
		var point := [float(position.get("x", 50.0)), float(position.get("y", 70.0))]
		our_team.append(point.duplicate())
		opponents.append([100.0 - point[0], 140.0 - point[1]])
	return {
		"u": our_team,
		"h": opponents,
		"b": [0, mini(1, positions.size() - 1)],
		"k": [[50.0, 50.0]],
		"m": "",
		"mf": "",
		"mn": ""
	}

static func import_code(code: String) -> Dictionary:
	var raw := _extract_code(code.strip_edges())
	if raw.length() < 20 or raw.length() > 30000 or not _is_base64url(raw):
		return {}
	var padded := raw.replace("-", "+").replace("_", "/")
	padded += "=".repeat((4 - padded.length() % 4) % 4)
	var payload_bytes := Marshalls.base64_to_raw(padded)
	var parser := JSON.new()
	if parser.parse(payload_bytes.get_string_from_utf8()) != OK:
		return {}
	var parsed: Variant = parser.data
	if not (parsed is Dictionary):
		return {}
	var format := int(parsed.get("f", 0))
	var position_id := String(parsed.get("p", ""))
	if format not in [5, 8, 11] or String(ScenarioData.position_for(format, position_id).get("id", "")) != position_id:
		return {}
	var source_questions: Variant = parsed.get("q", null)
	if not (source_questions is Array) or source_questions.is_empty() or source_questions.size() > MAX_QUESTIONS:
		return {}
	var valid_questions: Array[Dictionary] = []
	var me_index := _position_index(format, position_id)
	for source: Variant in source_questions:
		if not (source is Dictionary):
			return {}
		var normalized := _validate_question(source, format, me_index)
		if normalized.is_empty():
			return {}
		valid_questions.append(normalized)
	var id := "coach_%s" % str(absi(hash(raw)))
	return {"id": id, "title": String(parsed.get("t", "Coach")).strip_edges().left(60), "team_size": format, "position_id": position_id, "questions": valid_questions}

static func export_code(series: Dictionary) -> String:
	var payload := {"v": 1, "t": String(series.get("title", "Coach")).left(60), "f": int(series.get("team_size", 5)), "p": String(series.get("position_id", "gk")), "q": []}
	for question: Dictionary in series.get("questions", []):
		payload["q"].append({
			"u": question.get("u", []),
			"h": question.get("h", []),
			"b": question.get("b", []),
			"k": question.get("k", []),
			"m": _preferred_tip(question)
		})
	var encoded := Marshalls.utf8_to_base64(JSON.stringify(payload))
	return "coach=" + encoded.replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")

static func to_scenarios(series: Dictionary) -> Array[Dictionary]:
	var scenarios: Array[Dictionary] = []
	var format := int(series.get("team_size", 5))
	var position_id := String(series.get("position_id", "gk"))
	var role := String(ScenarioData.position_for(format, position_id).get("role", "CM"))
	var questions: Array = series.get("questions", [])
	for index in range(questions.size()):
		var question: Dictionary = questions[index]
		var owner := int(question["b"][0])
		var carrier_index := int(question["b"][1])
		var carrying_team: Array = question["u"] if owner == 0 else question["h"]
		var point: Array = carrying_team[carrier_index]
		var target_points: Array = question["k"].duplicate(true)
		var tip := {
			"fr": String(question.get("mf", question.get("m", ""))),
			"nl": String(question.get("mn", question.get("m", "")))
		}
		scenarios.append({
			"id": "%s_%02d" % [String(series.get("id", "coach")), index + 1],
			"team_size": format,
			"position_id": position_id,
			"role": role,
			"state": "open" if owner == 0 else "close",
			"ball": point.duplicate(),
			"target": target_points[0].duplicate(),
			"alternatives": target_points.duplicate(),
			"decoys": target_points.slice(1),
			"tip": tip,
			"players_us": question["u"].duplicate(true),
			"players_them": question["h"].duplicate(true)
		})
	return scenarios

static func _validate_question(source: Dictionary, team_size: int, me_index: int) -> Dictionary:
	var our_team: Variant = source.get("u", null)
	var opponents: Variant = source.get("h", null)
	var possession: Variant = source.get("b", null)
	var target_points: Variant = source.get("k", null)
	if not (our_team is Array) or not (opponents is Array) or our_team.size() != team_size or opponents.size() != team_size:
		return {}
	if not (possession is Array) or possession.size() != 2 or not _is_integer_number(possession[0]) or not _is_integer_number(possession[1]):
		return {}
	var owner := int(possession[0])
	var carrier := int(possession[1])
	if owner not in [0, 1] or carrier < 0 or carrier >= team_size:
		return {}
	if owner == 0 and carrier == me_index:
		return {}
	if not (target_points is Array) or target_points.is_empty() or target_points.size() > 3:
		return {}
	var normalized_us: Array = []
	var normalized_them: Array = []
	for position: Variant in our_team:
		if not _valid_point(position):
			return {}
		normalized_us.append([roundf(float(position[0])), roundf(float(position[1]))])
	for position: Variant in opponents:
		if not _valid_point(position):
			return {}
		normalized_them.append([roundf(float(position[0])), roundf(float(position[1]))])
	var normalized_targets: Array = []
	for point: Variant in target_points:
		if not _valid_point(point):
			return {}
		normalized_targets.append([roundf(float(point[0])), roundf(float(point[1]))])
	var message := String(source.get("m", "")).left(200)
	return {"u": normalized_us, "h": normalized_them, "b": [int(possession[0]), int(possession[1])], "k": normalized_targets, "m": message, "mf": String(source.get("mf", message)).left(200), "mn": String(source.get("mn", message)).left(200)}

static func _valid_point(point: Variant) -> bool:
	if not (point is Array) or point.size() != 2:
		return false
	if typeof(point[0]) not in [TYPE_INT, TYPE_FLOAT] or typeof(point[1]) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	return is_finite(float(point[0])) and is_finite(float(point[1])) and float(point[0]) >= 0.0 and float(point[0]) <= 100.0 and float(point[1]) >= 0.0 and float(point[1]) <= 140.0

static func _is_integer_number(value: Variant) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
		return false
	return float(value) == roundf(float(value))

static func _position_index(team_size: int, position_id: String) -> int:
	var positions := ScenarioData.positions_for(team_size)
	for index in range(positions.size()):
		if String(positions[index].get("id", "")) == position_id:
			return index
	return 0

static func _preferred_tip(question: Dictionary) -> String:
	var french := String(question.get("mf", ""))
	return french if not french.is_empty() else String(question.get("mn", question.get("m", "")))

static func _extract_code(value: String) -> String:
	var key_index := value.find("coach=")
	var raw := value.substr(key_index + 6) if key_index >= 0 else value
	return raw.trim_prefix("#").trim_prefix("?").split("&", false, 1)[0].split(" ", false, 1)[0]

static func _is_base64url(value: String) -> bool:
	if value.is_empty():
		return false
	for character in value:
		var code := character.unicode_at(0)
		if not ((code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or character in ["-", "_"]):
			return false
	return true
