extends RefCounted
class_name TrophyBook
## The trophy cabinet ported from the web game: 29 cups, 70 challenges
## (data/trophies.json). This class keeps the counters the challenges read
## (record_match) and says which cups are won (won_ids). Counters live in the
## profile (SessionData.trophy_stats), so they survive the 80-match history.
##
## Counter buckets: "all", one per format ("5", "8", "11") and one per format
## and position ("5-gk"). A win is more goals than the opponents in the live
## match, and more good answers than mistakes in the exercises (as in the web
## game). "Fast" answers come within fast_ms of the start of the moment.

const DATA_PATH: String = "res://src/godot/data/trophies.json"
## Counters kept per bucket.
const BUCKET_STATS: Array[String] = [
	"matches", "good", "wins", "open_good", "close_good", "goals", "open_perfect", "close_perfect",
	"clean", "fast", "true_wins", "true_fast_wins", "true_three_stars", "true_perfect", "true_flash"
]
## Stats that are lists; a challenge reads their size.
const LIST_STATS: Array[String] = ["roles", "formats", "three_star_modes", "skills"]
## Stats stored once for the whole profile.
const PROFILE_STATS: Array[String] = ["best_streak", "best_days", "best_win_run", "skill_count"]
## The six legacy dribbles counted by the skill cups.
const SKILL_IDS: Array[String] = ["over", "cruyff", "elastico", "panna", "roulette", "rainbow"]

static var _default: TrophyBook

var cups: Array[Dictionary] = []
var fast_ms: int = 1500

## The shipped trophy catalog, loaded once.
static func load_default() -> TrophyBook:
	if _default == null:
		_default = TrophyBook.new()
		var file := FileAccess.open(DATA_PATH, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(file.get_as_text()) if file != null else null
		if parsed is Dictionary:
			_default.fast_ms = int(parsed.get("fast_ms", 1500))
			for cup: Variant in parsed.get("cups", []):
				if cup is Dictionary:
					_default.cups.append(cup)
	return _default

## The cup with `cup_id`, or an empty dictionary.
func cup(cup_id: String) -> Dictionary:
	for item: Dictionary in cups:
		if String(item.get("id", "")) == cup_id:
			return item
	return {}

## Current value of `stat` within `scope` ("" = everything).
static func value(stats: Dictionary, stat: String, scope: String = "") -> int:
	if LIST_STATS.has(stat):
		return (stats.get(stat, []) as Array).size()
	if PROFILE_STATS.has(stat):
		return int(stats.get(stat, 0))
	var bucket: Dictionary = stats.get("all", {}) if scope.is_empty() else (stats.get("by_scope", {}) as Dictionary).get(scope, {})
	return int(bucket.get(stat, 0))

## Progress of one challenge, from 0.0 to 1.0.
static func challenge_progress(stats: Dictionary, challenge: Dictionary) -> float:
	var goal := maxi(int(challenge.get("goal", 1)), 1)
	return clampf(float(value(stats, String(challenge.get("stat", "")), String(challenge.get("scope", "")))) / float(goal), 0.0, 1.0)

## True when every challenge of `cup_data` (and every required cup) is done.
func is_won(stats: Dictionary, cup_data: Dictionary) -> bool:
	for challenge: Dictionary in cup_data.get("challenges", []):
		if challenge_progress(stats, challenge) < 1.0:
			return false
	for required: Variant in cup_data.get("requires", []):
		if not is_won(stats, cup(String(required))):
			return false
	return not cup_data.is_empty()

## Ids of every won cup, in catalog order.
func won_ids(stats: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for item: Dictionary in cups:
		if is_won(stats, item):
			result.append(String(item["id"]))
	return result

## Cup name in `language`, with its tier when it has one.
static func cup_name(cup_data: Dictionary, language: String) -> String:
	var names: Dictionary = cup_data.get("name", {})
	return String(names.get(language, names.get("fr", cup_data.get("id", ""))))

## Add one finished match to `stats`. `context` gives "mode", "team_size",
## "position_id", "role" and "date" (YYYY-MM-DD).
func record_match(stats: Dictionary, report: Dictionary, context: Dictionary) -> void:
	var mode := String(context.get("mode", ""))
	var team_size := int(context.get("team_size", 5))
	var position_id := String(context.get("position_id", ""))
	var events: Array = report.get("scenario_events", [])
	var correct := int(report.get("correct", 0))
	var total := int(report.get("total", 0))
	var live := mode == "live"
	var goals := int(report.get("team_goals", 0))
	var conceded := int(report.get("opponent_goals", 0))
	var win := goals > conceded if live else (total > 0 and correct * 2 > total)
	var fast := 0
	var counts := {"open": [0, 0], "close": [0, 0]}
	for event: Variant in events:
		if not event is Dictionary:
			continue
		var good := bool(event.get("correct", false))
		var response := int(event.get("response_ms", -1))
		if good and response >= 0 and response <= fast_ms:
			fast += 1
		var state := String(event.get("state", ""))
		if counts.has(state):
			counts[state][1] += 1
			if good:
				counts[state][0] += 1
	var perfect := total > 0 and correct == total
	var all_fast := total > 0 and fast == total
	var true_match := mode == "true_match"
	var stars := int(report.get("stars", 0))
	var add := {
		"matches": 1, "good": correct, "wins": int(win),
		"open_good": counts["open"][0], "close_good": counts["close"][0], "goals": goals,
		"open_perfect": int(counts["open"][1] > 0 and counts["open"][0] == counts["open"][1]),
		"close_perfect": int(counts["close"][1] > 0 and counts["close"][0] == counts["close"][1]),
		"clean": int(live and conceded == 0), "fast": fast,
		"true_wins": int(true_match and win), "true_fast_wins": int(true_match and win and all_fast),
		"true_three_stars": int(true_match and stars >= 3), "true_perfect": int(true_match and perfect),
		"true_flash": int(true_match and perfect and all_fast)
	}
	var scopes: Array[String] = [str(team_size), "%d-%s" % [team_size, position_id]]
	_add_to_bucket(stats, "all", add)
	for scope in scopes:
		_add_to_bucket(stats, scope, add)
	# Streak of good answers, across matches.
	var streak := int(stats.get("streak", 0))
	for event: Variant in events:
		if event is Dictionary and bool(event.get("correct", false)):
			streak += 1
			stats["best_streak"] = maxi(int(stats.get("best_streak", 0)), streak)
		else:
			streak = 0
	stats["streak"] = streak
	var win_run := int(stats.get("win_run", 0)) + 1 if win else 0
	stats["win_run"] = win_run
	stats["best_win_run"] = maxi(int(stats.get("best_win_run", 0)), win_run)
	_add_to_list(stats, "roles", String(context.get("role", "")))
	_add_to_list(stats, "formats", str(team_size))
	if stars >= 3:
		_add_to_list(stats, "three_star_modes", mode.get_slice(":", 0))
	_record_day(stats, String(context.get("date", "")))
	var skills: Array = []
	skills.append_array(report.get("skills", []))
	for technique_id: Variant in report.get("techniques", []):
		if SKILL_IDS.has(String(technique_id)):
			skills.append(technique_id)
	stats["skill_count"] = int(stats.get("skill_count", 0)) + skills.size()
	for skill_id: Variant in skills:
		_add_to_list(stats, "skills", String(skill_id))

static func _add_to_bucket(stats: Dictionary, scope: String, add: Dictionary) -> void:
	var bucket: Dictionary
	if scope == "all":
		bucket = stats.get("all", {})
		stats["all"] = bucket
	else:
		var by_scope: Dictionary = stats.get("by_scope", {})
		stats["by_scope"] = by_scope
		bucket = by_scope.get(scope, {})
		by_scope[scope] = bucket
	for key: String in add:
		bucket[key] = int(bucket.get(key, 0)) + int(add[key])

static func _add_to_list(stats: Dictionary, key: String, item: String) -> void:
	if item.is_empty():
		return
	var list: Array = stats.get(key, [])
	if not list.has(item):
		list.append(item)
	stats[key] = list

## Consecutive days played: the same day counts once, a gap restarts at 1.
static func _record_day(stats: Dictionary, date: String) -> void:
	if date.is_empty():
		return
	var last := String(stats.get("last_day", ""))
	if last == date:
		return
	var run := 1
	if not last.is_empty():
		var gap := Time.get_unix_time_from_datetime_string(date) - Time.get_unix_time_from_datetime_string(last)
		if gap == 86400:
			run = int(stats.get("day_run", 0)) + 1
	stats["last_day"] = date
	stats["day_run"] = run
	stats["best_days"] = maxi(int(stats.get("best_days", 0)), run)
