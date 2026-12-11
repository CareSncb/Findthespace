extends RefCounted
class_name AvatarStats
## Turns the child's real progress into the statistics of their avatar, so the
## player card shows what the child has actually learned.
##
## Each statistic goes from `base` (new profile) to stats.max (mastered):
##   vision    = base + (max - base) * accuracy of "open" decisions
##   defense   = base + (max - base) * accuracy of "close" decisions
##   speed     = base + (max - base) * t, t = 1 at reaction_best_ms, 0 at reaction_worst_ms
##   stamina   = base + (max - base) * min(matches / matches_for_stamina, 1)
##   technique = base + (max - base) * min(training sessions / trainings_for_technique, 1)
##   power     = base + (max - base) * min(stars / stars_for_power, 1)
## Open/close accuracy falls back to the overall accuracy when the history has
## no decision of that kind. Every value is rounded and clamped to [min, max].

## Profile hair style index (profile_setup) -> PlayerData hair style.
const HAIR_FROM_PROFILE: Array[String] = ["swept", "curly", "spiky"]
const HAIR_COLORS: Array[String] = ["#30243a", "#563629", "#b88248"]

## Statistics dictionary for the active profile of `session`.
static func compute(session: SessionData, tuning: Dictionary) -> Dictionary:
	var rules: Dictionary = tuning.get("avatar_stats", {})
	var stat_rules: Dictionary = tuning.get("stats", {})
	var low := int(stat_rules.get("min", 40))
	var high := int(stat_rules.get("max", 99))
	var base := clampi(int(rules.get("base", 55)), low, high)
	var overall := _ratio(session.decisions_correct, session.decisions_total)
	var open_correct := 0
	var open_total := 0
	var close_correct := 0
	var close_total := 0
	for entry: Dictionary in session.match_history:
		open_correct += int(entry.get("open_correct", 0))
		open_total += int(entry.get("open_total", 0))
		close_correct += int(entry.get("close_correct", 0))
		close_total += int(entry.get("close_total", 0))
	var open_accuracy := _ratio(open_correct, open_total) if open_total > 0 else overall
	var close_accuracy := _ratio(close_correct, close_total) if close_total > 0 else overall
	var speed_t := 0.0
	if session.reaction_count > 0:
		var average_ms := float(session.reaction_ms_total) / float(session.reaction_count)
		speed_t = clampf(inverse_lerp(float(rules.get("reaction_worst_ms", 3000)), float(rules.get("reaction_best_ms", 900)), average_ms), 0.0, 1.0)
	var span := float(high - base)
	var values := {
		"vision": open_accuracy,
		"defense": close_accuracy,
		"speed": speed_t,
		"stamina": minf(float(session.matches_played) / maxf(float(rules.get("matches_for_stamina", 40)), 1.0), 1.0),
		"technique": minf(float(session.training_sessions) / maxf(float(rules.get("trainings_for_technique", 30)), 1.0), 1.0),
		"power": minf(float(session.stars_earned) / maxf(float(rules.get("stars_for_power", 50)), 1.0), 1.0)
	}
	var result: Dictionary = {}
	for key: String in values:
		result[key] = clampi(roundi(float(base) + span * float(values[key])), low, high)
	return result

## The avatar as a PlayerData: profile name and look, team-independent.
## `position_id` is the profile's chosen position for its team size.
static func create_avatar(session: SessionData, tuning: Dictionary, signature: String = "") -> PlayerData:
	var avatar := PlayerData.new()
	avatar.id = "avatar"
	avatar.is_avatar = true
	avatar.number = 10
	avatar.first_name = session.player_name
	avatar.nicknames = {"fr": session.player_name, "nl": session.player_name}
	avatar.bios = {"fr": "C'est toi !", "nl": "Dat ben jij!"}
	var hair_index := clampi(session.hair_style, 0, HAIR_FROM_PROFILE.size() - 1)
	avatar.look = {
		"height": 1.0, "build": "athletic", "skin": clampi(session.skin_tone, 0, 3),
		"hair": HAIR_FROM_PROFILE[hair_index], "hair_color": HAIR_COLORS[hair_index],
		"eyes": "bright", "brows": "angled", "accessory": "captain_band"
	}
	avatar.stats = compute(session, tuning)
	avatar.signature = signature
	return avatar

static func _ratio(part: int, total: int) -> float:
	return float(part) / float(total) if total > 0 else 0.0
