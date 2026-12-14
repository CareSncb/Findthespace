extends RefCounted
class_name ScenarioData

const MATCH_SETTINGS: Dictionary = {
	"situation_count": 8,
	"decision_time_seconds": 3.0,
	"one_star_accuracy": 0.20,
	"two_star_accuracy": 0.45,
	"three_star_accuracy": 0.70,
	"hint_after_errors": 2,
	"good_radius": {5: 15.0, 8: 13.0, 11: 11.0},
	"close_radius": {5: 25.0, 8: 22.0, 11: 19.0},
	"level2_time_start": 4.0,
	"level2_time_end": 3.0,
	"level3_time_start": 4.0,
	"level3_time_end": 2.8,
	"ring_count": 3,
	"live_phase_count": 30,
	"live_time_start": 2.5,
	"live_time_end": 1.9,
	"live_half_time_seconds": 1.4,
	"live_feedback_seconds": 0.7,
	"live_player_speed": 32.0,
	"theme_situation_count": 6,
	"theme_time_start": 4.6,
	"theme_time_end": 3.4,
	# A team mate presses the ball when it is this close (field units)...
	"presser_reach": 42.0,
	# ...but never stands closer than this to the good spot.
	"presser_clearance": 14.0,
	# Minimum distance between two players' feet, in field units (≈ 2 world
	# units, a shoulder width at match scale): bodies never overlap.
	"min_player_gap": 4.0,
	# The player carrying the ball stands this far behind it (field units), so
	# the ball sits at their feet; a player already this close to the ball and
	# placed on purpose by the situation is the carrier where they stand.
	"carrier_behind": 1.5,
	"carrier_reach": 3.0,
	# Live match: the carrier walks the ball forward this far during a phase.
	"carrier_advance": 4.0
}

static func stars_for_accuracy(accuracy: float) -> int:
	if accuracy >= float(MATCH_SETTINGS["three_star_accuracy"]):
		return 3
	if accuracy >= float(MATCH_SETTINGS["two_star_accuracy"]):
		return 2
	if accuracy >= float(MATCH_SETTINGS["one_star_accuracy"]):
		return 1
	return 0

const POSITION_SETS: Dictionary = {
	5: [
		{"id": "gk", "role": "GK", "fr": "Gardien", "nl": "Doelman", "x": 50.0, "y": 133.0},
		{"id": "cb", "role": "CB", "fr": "Défenseur", "nl": "Verdediger", "x": 50.0, "y": 106.0},
		{"id": "lw", "role": "W", "fr": "Ailier gauche", "nl": "Linkerflank", "x": 14.0, "y": 80.0},
		{"id": "rw", "role": "W", "fr": "Ailier droit", "nl": "Rechterflank", "x": 86.0, "y": 80.0},
		{"id": "st", "role": "ST", "fr": "Attaquant", "nl": "Spits", "x": 50.0, "y": 50.0}
	],
	8: [
		{"id": "gk", "role": "GK", "fr": "Gardien", "nl": "Doelman", "x": 50.0, "y": 133.0},
		{"id": "lb", "role": "FB", "fr": "Arrière gauche", "nl": "Linksachter", "x": 18.0, "y": 108.0},
		{"id": "cb", "role": "CB", "fr": "Défenseur central", "nl": "Centrale verdediger", "x": 50.0, "y": 113.0},
		{"id": "rb", "role": "FB", "fr": "Arrière droit", "nl": "Rechtsachter", "x": 82.0, "y": 108.0},
		{"id": "lm", "role": "W", "fr": "Milieu gauche", "nl": "Linkermiddenvelder", "x": 16.0, "y": 76.0},
		{"id": "cm", "role": "CM", "fr": "Milieu central", "nl": "Centrale middenvelder", "x": 50.0, "y": 84.0},
		{"id": "rm", "role": "W", "fr": "Milieu droit", "nl": "Rechtermiddenvelder", "x": 84.0, "y": 76.0},
		{"id": "st", "role": "ST", "fr": "Attaquant", "nl": "Spits", "x": 50.0, "y": 50.0}
	],
	11: [
		{"id": "gk", "role": "GK", "fr": "Gardien", "nl": "Doelman", "x": 50.0, "y": 133.0},
		{"id": "lb", "role": "FB", "fr": "Arrière gauche", "nl": "Linksachter", "x": 13.0, "y": 108.0},
		{"id": "lcb", "role": "CB", "fr": "Défenseur central gauche", "nl": "Linker centrale verdediger", "x": 36.0, "y": 115.0},
		{"id": "rcb", "role": "CB", "fr": "Défenseur central droit", "nl": "Rechter centrale verdediger", "x": 64.0, "y": 115.0},
		{"id": "rb", "role": "FB", "fr": "Arrière droit", "nl": "Rechtsachter", "x": 87.0, "y": 108.0},
		{"id": "dm", "role": "CM", "fr": "Milieu défensif", "nl": "Verdedigende middenvelder", "x": 50.0, "y": 94.0},
		{"id": "lcm", "role": "CM", "fr": "Milieu gauche", "nl": "Linkse middenvelder", "x": 30.0, "y": 75.0},
		{"id": "rcm", "role": "CM", "fr": "Milieu droit", "nl": "Rechtse middenvelder", "x": 70.0, "y": 75.0},
		{"id": "lw", "role": "W", "fr": "Ailier gauche", "nl": "Linksbuiten", "x": 12.0, "y": 48.0},
		{"id": "st", "role": "ST", "fr": "Attaquant", "nl": "Spits", "x": 50.0, "y": 40.0},
		{"id": "rw", "role": "W", "fr": "Ailier droit", "nl": "Rechtsbuiten", "x": 88.0, "y": 48.0}
	]
}

## The tactical moments themselves live in data/situations.json: every
## moment of the web game, rebuilt by tools/port/web_situations.mjs.

## Thematic moments transcribed from the existing game's tagged football situations.
static func thematic_scenarios_for(team_size: int, position_id: String, theme_id: String) -> Array[Dictionary]:
	var position := position_for(team_size, position_id)
	var selected: Array[Dictionary] = []
	for scenario: Dictionary in role_pool(team_size, String(position.get("role", "CM"))):
		if String(scenario.get("theme", "")) == theme_id:
			selected.append(prepared(scenario, position, team_size))
	return selected

## Return the role-specific situations with recorded mistakes, most frequent first.
static func weak_scenarios_for(team_size: int, position_id: String, misses: Dictionary) -> Array[Dictionary]:
	var pool := tactical_scenarios_for(team_size, position_id)
	for theme_id in ["press2", "one2", "back", "set"]:
		pool.append_array(thematic_scenarios_for(team_size, position_id, theme_id))
	var selected: Array[Dictionary] = []
	for scenario: Dictionary in pool:
		var count := int(misses.get(String(scenario.get("id", "")), 0))
		if count <= 0:
			continue
		var item := scenario.duplicate(true)
		item["miss_count"] = count
		selected.append(item)
	selected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("miss_count", 0)) > int(b.get("miss_count", 0))
	)
	return selected

const ROLE_FEEDBACK: Dictionary = {
	"GK": {
		"open": {"fr": "Comme gardien, tu peux aussi te rendre disponible pour aider à relancer.", "nl": "Als doelman kun je aanspeelbaar zijn en helpen om de aanval te starten."},
		"close": {"fr": "Reste près de ton but, entre le ballon et le milieu de ta cage.", "nl": "Blijf dicht bij je doel, tussen de bal en het midden van je doel."}
	},
	"CB": {
		"open": {"fr": "Avance avec ton équipe et reste prêt à couvrir derrière.", "nl": "Schuif mee op met je ploeg en blijf klaar om achteraan te helpen."},
		"close": {"fr": "Protège le milieu devant ton but et ne fonce pas tous sur le ballon.", "nl": "Bescherm het midden voor je doel en storm niet allemaal op de bal af."}
	},
	"FB": {
		"open": {"fr": "Écarte-toi le long de la ligne pour offrir une solution de passe.", "nl": "Ga breed langs de zijlijn en bied een oplossing voor een pass."},
		"close": {"fr": "Reviens protéger ton côté et aide ta défense.", "nl": "Kom terug om jouw kant te beschermen en help je verdediging."}
	},
	"CM": {
		"open": {"fr": "Trouve une place libre entre la défense et l’attaque.", "nl": "Zoek een vrije plek tussen de verdediging en de aanval."},
		"close": {"fr": "Aide ton équipe au milieu et ferme les espaces vers l’avant.", "nl": "Help je ploeg op het middenveld en sluit de ruimte naar voren."}
	},
	"W": {
		"open": {"fr": "Écarte-toi pour agrandir le terrain et devenir une option de passe.", "nl": "Ga breed staan om het veld groot te maken en aanspeelbaar te zijn."},
		"close": {"fr": "Reviens aider ton équipe et ferme l’espace sur ton côté.", "nl": "Kom terug om je ploeg te helpen en sluit de ruimte aan jouw kant."}
	},
	"ST": {
		"open": {"fr": "Reste disponible devant et cherche l’espace derrière la défense.", "nl": "Blijf vooraan aanspeelbaar en zoek ruimte achter de verdediging."},
		"close": {"fr": "Tu es le premier défenseur : mets la pression sans te jeter.", "nl": "Jij bent de eerste verdediger: zet druk, maar vlieg er niet in."}
	}
}

## Return position data for the selected team format.
static func positions_for(team_size: int) -> Array:
	return POSITION_SETS.get(team_size, POSITION_SETS[5])

## Return one position by its stable identifier.
static func position_for(team_size: int, position_id: String) -> Dictionary:
	for position: Dictionary in positions_for(team_size):
		if String(position.get("id", "")) == position_id:
			return position
	return positions_for(team_size)[0]

## The same place in another format: the position with the same id, else
## the first one with the same role, else the first position.
static func remap_position(position_id: String, from_team_size: int, to_team_size: int) -> String:
	var targets := positions_for(to_team_size)
	for entry: Dictionary in targets:
		if String(entry.get("id", "")) == position_id:
			return position_id
	var role := String(position_for(from_team_size, position_id).get("role", ""))
	for entry: Dictionary in targets:
		if String(entry.get("role", "")) == role:
			return String(entry.get("id", ""))
	return String(targets[0].get("id", ""))

## Create eight balanced, shuffled opening/closing decisions.
static func create_open_close_rounds() -> Array[Dictionary]:
	var possession: Array[bool] = [true, true, true, true, false, false, false, false]
	possession.shuffle()
	var rounds: Array[Dictionary] = []
	for team_has_ball: bool in possession:
		rounds.append({"team_has_ball": team_has_ball, "state": "open" if team_has_ball else "close"})
	return rounds

## Explain the role-specific positioning idea for the current possession.
static func feedback_for(position_id: String, team_size: int, language: String, team_has_ball: bool) -> String:
	var position: Dictionary = position_for(team_size, position_id)
	var role := String(position.get("role", "CM"))
	var action := "open" if team_has_ball else "close"
	var role_tips: Dictionary = ROLE_FEEDBACK.get(role, ROLE_FEEDBACK["CM"])
	var translated: Dictionary = role_tips.get(action, {})
	return String(translated.get(language, translated.get("fr", "")))

## Return tactical moments appropriate for the selected player's role.
static func tactical_scenarios_for(team_size: int, position_id: String) -> Array[Dictionary]:
	var position := position_for(team_size, position_id)
	var role := String(position.get("role", "CM"))
	var matches: Array[Dictionary] = []
	for scenario: Dictionary in role_pool(team_size, role):
		if String(scenario.get("theme", "")).is_empty():
			matches.append(prepared(scenario, position, team_size))
	return matches

## Every moment (themes included) for `role` that this format plays, as in
## the web game: 5-a-side-only moments are left out in 8 and 11.
static func role_pool(team_size: int, role: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for scenario: Dictionary in _ported_situations():
		if String(scenario.get("role", "")) == role and (team_size == 5 or not bool(scenario.get("only5", false))):
			result.append(scenario)
	return result

## The web tuning values (data/situations.json "tuning").
static func web_tuning() -> Dictionary:
	return _ported_data().get("tuning", {})

## Moments ported from the web game (data/situations.json), loaded once.
const SITUATIONS_PATH: String = "res://src/godot/data/situations.json"
static var _ported: Dictionary = {}

static func _ported_data() -> Dictionary:
	if _ported.is_empty():
		var file := FileAccess.open(SITUATIONS_PATH, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(file.get_as_text()) if file != null else null
		_ported = parsed if parsed is Dictionary else {"situations": [], "alternatives": {}}
	return _ported

static func _ported_situations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Variant in _ported_data().get("situations", []):
		if item is Dictionary:
			result.append(item)
	return result

## Other good spots for a moment (web ALTS), keyed by role, state and ball.
static func alternatives_for(scenario: Dictionary) -> Array:
	var ball: Variant = scenario.get("ball", [50, 70])
	var key := "%s|%s|%d,%d" % [scenario.get("role", ""), scenario.get("state", ""), int(ball[0]), int(ball[1])]
	return (_ported_data().get("alternatives", {}) as Dictionary).get(key, [])

## A copy of `scenario` ready for the player at `position`, laid out the
## way the web game composes a moment (WebRules.compose): mirrored for a
## player on the right, a little jitter, the 11-a-side spot, both teams in
## shape, the ball at a carrier's feet and only the extra good spots that
## really work. The composition is kept under "web" for WebRules.judge;
## ball / target / alternatives / decoys are rewritten to match it.
## Without `team_size` (coach series) it is only mirrored, as before.
static func prepared(scenario: Dictionary, position: Dictionary, team_size: int = 0, rng: RandomNumberGenerator = null) -> Dictionary:
	if team_size <= 0:
		var item := scenario.duplicate(true)
		if not item.has("alternatives"):
			var alternatives := alternatives_for(scenario)
			if not alternatives.is_empty():
				item["alternatives"] = alternatives.duplicate(true)
		var x := float(position.get("x", 50.0))
		if x > 50.0 or (is_equal_approx(x, 50.0) and randf() < 0.5):
			item = mirrored(item)
		return item
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	return from_composition(scenario, WebRules.compose(scenario, team_size, String(position.get("id", "")), rng))

## `scenario` rewritten from a WebRules composition `c` (see prepared).
static func from_composition(scenario: Dictionary, c: Dictionary) -> Dictionary:
	var item := scenario.duplicate(true)
	var web := c.duplicate()
	web.erase("sit")
	item["web"] = web
	item["mirrored"] = bool(c["flip"])
	item["ball"] = [c["ball"].x, c["ball"].y]
	item["target"] = [c["ideal"].x, c["ideal"].y]
	var alternatives: Array = []
	for alt: Dictionary in c["alts"]:
		alternatives.append([alt["p"].x, alt["p"].y])
	item["alternatives"] = alternatives
	var decoys: Array = []
	var tips: Array = []
	for decoy: Dictionary in c["decoys"]:
		decoys.append([decoy["p"].x, decoy["p"].y])
		tips.append(decoy["tip"])
	item["decoys"] = decoys
	item["decoy_tips"] = tips
	return item

## The same moment seen from the other side of the pitch (x -> 100 - x).
static func mirrored(scenario: Dictionary) -> Dictionary:
	var item := scenario.duplicate(true)
	for key: String in ["ball", "target"]:
		if item.get(key) is Array and (item[key] as Array).size() >= 2:
			item[key] = [100.0 - float(item[key][0]), float(item[key][1])]
	for key: String in ["decoys", "alternatives", "forced_opponents", "mates", "players_us", "players_them"]:
		if item.get(key) is Array:
			var points: Array = []
			for point: Variant in item[key]:
				points.append([100.0 - float(point[0]), float(point[1])] if point is Array and point.size() >= 2 else point)
			item[key] = points
	item["mirrored"] = not bool(scenario.get("mirrored", false))
	return item
