extends RefCounted
class_name GameCatalog
## Loads every data file the match needs (tuning, techniques, teams) and checks
## that they fit together. Paths are injectable so tests can use fixtures.
##
## Usage:
##   var catalog := GameCatalog.load_default()
##   if not catalog.errors.is_empty(): push_error(...)

const TUNING_PATH: String = "res://src/godot/data/tuning.json"
const TECHNIQUES_PATH: String = "res://src/godot/data/techniques.json"
const TEAMS_PATH: String = "res://src/godot/data/teams.json"
const ROLES: Array[String] = ["GK", "CB", "FB", "CM", "W", "ST"]
## Skill mini-games of the legacy web game that must stay playable as techniques.
const LEGACY_SKILLS: Array[String] = ["over", "cruyff", "elastico", "panna", "roulette", "rainbow"]

var tuning: Dictionary = {}
var techniques: Array[TechniqueData] = []
var teams: Array[TeamData] = []
## Format ("5", "8", "11") -> {format position id: 11-a-side roster slot}.
var lineup_map: Dictionary = {}
## Problems found while loading or validating; empty when the data is usable.
var errors: Array[String] = []

## Load the shipped data files and validate them.
static func load_default() -> GameCatalog:
	return load_from(TUNING_PATH, TECHNIQUES_PATH, TEAMS_PATH)

## Load data files from explicit paths and validate them.
static func load_from(tuning_path: String, techniques_path: String, teams_path: String) -> GameCatalog:
	var catalog := GameCatalog.new()
	catalog.tuning = catalog._read_json(tuning_path)
	var technique_file := catalog._read_json(techniques_path)
	for entry: Variant in technique_file.get("techniques", []):
		if entry is Dictionary:
			catalog.techniques.append(TechniqueData.from_dict(entry))
	var team_file := catalog._read_json(teams_path)
	catalog.lineup_map = team_file.get("lineup_map", {})
	for entry: Variant in team_file.get("teams", []):
		if entry is Dictionary:
			catalog.teams.append(TeamData.from_dict(entry))
	catalog.validate()
	return catalog

## Technique by id, or null.
func technique(technique_id: String) -> TechniqueData:
	for item: TechniqueData in techniques:
		if item.id == technique_id:
			return item
	return null

## Team by id, or null.
func team(team_id: String) -> TeamData:
	for item: TeamData in teams:
		if item.id == team_id:
			return item
	return null

## The child's own team (the first team flagged "home").
func home_team() -> TeamData:
	for item: TeamData in teams:
		if item.is_home:
			return item
	return null

## Every team the child can play against, in data order.
func rivals() -> Array[TeamData]:
	var result: Array[TeamData] = []
	for item: TeamData in teams:
		if not item.is_home:
			result.append(item)
	return result

## The rival met in match number `index` (they take turns); 0 = the first.
func rival_team(index: int = 0) -> TeamData:
	var all := rivals()
	return all[posmod(index, all.size())] if not all.is_empty() else null

## Tactical role (GK, CB...) of an 11-a-side roster slot.
static func role_for_slot(roster_slot: String) -> String:
	for position: Dictionary in ScenarioData.POSITION_SETS[11]:
		if String(position.get("id", "")) == roster_slot:
			return String(position.get("role", ""))
	return ""

## Check every cross-reference and range. Fills `errors`; returns true when clean.
func validate() -> bool:
	_validate_tuning()
	_validate_techniques()
	_validate_lineup_map()
	_validate_teams()
	return errors.is_empty()

func _validate_tuning() -> void:
	for section: String in ["spirit", "stats", "movement", "animation", "avatar_stats", "match_pitch"]:
		if not tuning.get(section) is Dictionary:
			errors.append("tuning: section '%s' missing" % section)

func _validate_techniques() -> void:
	var seen: Dictionary = {}
	var legacy_found: Dictionary = {}
	for item: TechniqueData in techniques:
		var label := "technique '%s'" % item.id
		if item.id.is_empty() or seen.has(item.id):
			errors.append("%s: empty or duplicate id" % label)
		seen[item.id] = true
		if not TechniqueData.KINDS.has(item.kind):
			errors.append("%s: unknown kind '%s'" % [label, item.kind])
		if not TechniqueData.EXPRESSIONS.has(item.expression):
			errors.append("%s: unknown expression '%s'" % [label, item.expression])
		for language: String in ["fr", "nl"]:
			if String(item.names.get(language, "")).is_empty() or String(item.shouts.get(language, "")).is_empty():
				errors.append("%s: name or shout missing in '%s'" % [label, language])
		for role: String in item.roles:
			if not ROLES.has(role):
				errors.append("%s: unknown role '%s'" % [label, role])
		if item.power < 1 or item.power > 5:
			errors.append("%s: power must be 1-5" % label)
		if item.unlock_stars < 0:
			errors.append("%s: unlock_stars below 0" % label)
		if item.slowmo <= 0.0 or item.slowmo > 1.0:
			errors.append("%s: slowmo must be in (0, 1]" % label)
		if item.camera.is_empty():
			errors.append("%s: no camera shot" % label)
		for shot: Dictionary in item.camera:
			if not MatchDirector.SHOT_TYPES.has(String(shot.get("shot", ""))):
				errors.append("%s: unknown camera shot '%s'" % [label, shot.get("shot", "")])
			if float(shot.get("duration", 0.0)) <= 0.0:
				errors.append("%s: camera shot without duration" % label)
		for effect: Dictionary in item.vfx:
			if not VfxLibrary.EFFECT_IDS.has(String(effect.get("id", ""))):
				errors.append("%s: unknown effect '%s'" % [label, effect.get("id", "")])
		if item.animation.is_empty():
			errors.append("%s: no animation" % label)
		if String(item.sfx.get("cue", "")).is_empty():
			errors.append("%s: no sound cue" % label)
		if not item.legacy_skill.is_empty():
			legacy_found[item.legacy_skill] = true
	for skill: String in LEGACY_SKILLS:
		if not legacy_found.has(skill):
			errors.append("legacy skill '%s' has no technique" % skill)

func _validate_lineup_map() -> void:
	var roster_slots: Array[String] = []
	for position: Dictionary in ScenarioData.POSITION_SETS[11]:
		roster_slots.append(String(position.get("id", "")))
	for team_size: int in [5, 8, 11]:
		var mapping: Dictionary = lineup_map.get(str(team_size), {})
		var used: Dictionary = {}
		for position: Dictionary in ScenarioData.POSITION_SETS[team_size]:
			var position_id := String(position.get("id", ""))
			var roster_slot := String(mapping.get(position_id, ""))
			if not roster_slots.has(roster_slot):
				errors.append("lineup_map %d: position '%s' maps to unknown slot '%s'" % [team_size, position_id, roster_slot])
			elif used.has(roster_slot):
				errors.append("lineup_map %d: slot '%s' used twice" % [team_size, roster_slot])
			used[roster_slot] = true

func _validate_teams() -> void:
	var stat_rules: Dictionary = tuning.get("stats", {})
	var stat_keys: Array = stat_rules.get("keys", [])
	var stat_min := int(stat_rules.get("min", 0))
	var stat_max := int(stat_rules.get("max", 100))
	var player_ids: Dictionary = {}
	var team_ids: Dictionary = {}
	if home_team() == null or rival_team() == null:
		errors.append("teams: need one home team and at least one rival")
	for item: TeamData in teams:
		if item.id.is_empty() or team_ids.has(item.id):
			errors.append("team '%s': empty or duplicate id" % item.id)
		team_ids[item.id] = true
		var slots: Dictionary = {}
		var numbers: Dictionary = {}
		for player: PlayerData in item.players:
			var label := "player '%s' (%s)" % [player.id, item.id]
			if player.id.is_empty() or player_ids.has(player.id):
				errors.append("%s: empty or duplicate id" % label)
			player_ids[player.id] = true
			if slots.has(player.slot):
				errors.append("%s: slot '%s' taken twice" % [label, player.slot])
			slots[player.slot] = true
			if numbers.has(player.number) or player.number <= 0:
				errors.append("%s: invalid or duplicate number" % label)
			numbers[player.number] = true
			var role := role_for_slot(player.slot)
			if role.is_empty():
				errors.append("%s: unknown slot '%s'" % [label, player.slot])
			for key: Variant in stat_keys:
				var value := int(player.stats.get(String(key), -1))
				if value < stat_min or value > stat_max:
					errors.append("%s: stat '%s' = %d outside %d-%d" % [label, key, value, stat_min, stat_max])
			_validate_look(label, player.look)
			var signature := technique(player.signature)
			if signature == null:
				errors.append("%s: unknown signature '%s'" % [label, player.signature])
			elif not signature.allows_role(role):
				errors.append("%s: signature '%s' not allowed for role %s" % [label, player.signature, role])
			for language: String in ["fr", "nl"]:
				if player.nickname(language).is_empty() or player.bio(language).is_empty():
					errors.append("%s: nickname or bio missing in '%s'" % [label, language])
		if slots.size() != 11:
			errors.append("team '%s': %d of 11 slots filled" % [item.id, slots.size()])

func _validate_look(label: String, look: Dictionary) -> void:
	var checks := {
		"build": PlayerData.BUILDS, "hair": PlayerData.HAIR_STYLES, "eyes": PlayerData.EYES,
		"brows": PlayerData.BROWS, "accessory": PlayerData.ACCESSORIES
	}
	for key: String in checks:
		if not (checks[key] as Array).has(String(look.get(key, ""))):
			errors.append("%s: look.%s '%s' unknown" % [label, key, look.get(key, "")])
	if not PlayerData.BODIES.has(String(look.get("body", "male"))):
		errors.append("%s: look.body '%s' unknown" % [label, look.get("body")])
	var skin := int(look.get("skin", -1))
	if skin < 0 or skin > 3:
		errors.append("%s: look.skin must be 0-3" % label)
	var height := float(look.get("height", 0.0))
	if height < 0.85 or height > 1.2:
		errors.append("%s: look.height must be 0.85-1.2" % label)

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		errors.append("missing data file %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		errors.append("invalid JSON in %s" % path)
		return {}
	return parsed
