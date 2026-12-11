extends "res://tests/unit/unit_test.gd"
## GameCatalog: shipped data integrity, line-ups and validation of bad data.

var catalog: GameCatalog

func before_each() -> void:
	catalog = GameCatalog.load_default()

func test_shipped_data_has_no_errors() -> void:
	assert_eq(catalog.errors.size(), 0, "shipped data errors: %s" % "; ".join(catalog.errors))

func test_six_complete_teams() -> void:
	assert_eq(catalog.teams.size(), 6, "the child's team and five rivals")
	for team: TeamData in catalog.teams:
		assert_eq(team.players.size(), 11, "players in %s" % team.id)
	assert_true(catalog.home_team() != null and catalog.home_team().id == "cometes", "home team is Les Comètes")
	assert_true(catalog.rival_team() != null and catalog.rival_team().id == "orages", "rival team is Les Orages")

func test_every_legacy_skill_is_a_technique() -> void:
	for skill: String in GameCatalog.LEGACY_SKILLS:
		var found := false
		for item: TechniqueData in catalog.techniques:
			if item.legacy_skill == skill and item.kind == "dribble":
				found = true
		assert_true(found, "legacy skill %s kept as a dribble technique" % skill)

func test_lineups_cover_every_format() -> void:
	var team := catalog.home_team()
	for team_size: int in [5, 8, 11]:
		var positions: Array = ScenarioData.positions_for(team_size)
		var lineup := team.lineup(team_size, positions, catalog.lineup_map)
		assert_eq(lineup.size(), positions.size(), "line-up size for %d" % team_size)
		for player: PlayerData in lineup:
			assert_true(player != null, "no empty place in %d-a-side" % team_size)

func test_avatar_takes_the_chosen_place_and_mentor_is_displaced_player() -> void:
	var team := catalog.home_team()
	var avatar := PlayerData.new()
	avatar.id = "avatar"
	avatar.is_avatar = true
	var positions: Array = ScenarioData.positions_for(5)
	var lineup := team.lineup(5, positions, catalog.lineup_map, avatar, "st")
	var striker_index := -1
	for index in range(positions.size()):
		if String(positions[index]["id"]) == "st":
			striker_index = index
	assert_true(lineup[striker_index] == avatar, "avatar plays striker")
	var mentor := team.mentor_for(5, "st", catalog.lineup_map)
	assert_eq(mentor.id, "adam", "the striker mentor is Adam, Renard des Surfaces")
	assert_eq(mentor.nickname("fr"), "Renard des Surfaces", "legacy French position title kept")
	assert_eq(mentor.nickname("nl"), "Goaltjesdief", "legacy Dutch position title kept")

func test_validation_rejects_bad_data() -> void:
	var broken := GameCatalog.new()
	broken.tuning = catalog.tuning
	broken.lineup_map = catalog.lineup_map
	var shot := TechniqueData.from_dict({"id": "x", "kind": "shot", "name": {"fr": "X", "nl": "X"}, "shout": {"fr": "X", "nl": "X"},
		"roles": ["ST"], "power": 3, "slowmo": 0.5, "camera": [{"shot": "drone", "duration": 0.5}], "vfx": [{"id": "glitter", "at": 0.0}], "sfx": {"cue": "boom"}})
	broken.techniques.append(shot)
	broken.techniques.append(shot)
	var team := TeamData.from_dict({"id": "t", "home": true, "players": [
		{"id": "p", "number": 1, "slot": "gk", "name": "P", "nickname": {"fr": "P", "nl": "P"}, "bio": {"fr": "p", "nl": "p"},
		"look": {"height": 1.0, "build": "slim", "skin": 0, "hair": "spiky", "eyes": "round", "brows": "thin", "accessory": "none"},
		"stats": {"speed": 50, "technique": 50, "power": 50, "vision": 50, "defense": 50, "stamina": 50}, "signature": "x"}]})
	broken.teams.append(team)
	assert_false(broken.validate(), "broken data must fail validation")
	var text := "\n".join(broken.errors)
	assert_true(text.contains("duplicate id"), "duplicate technique id reported")
	assert_true(text.contains("unknown camera shot 'drone'"), "unknown camera shot reported")
	assert_true(text.contains("unknown effect 'glitter'"), "unknown effect reported")
	assert_true(text.contains("not allowed for role GK"), "signature/role mismatch reported")
	assert_true(text.contains("1 of 11 slots"), "incomplete team reported")
	assert_true(text.contains("legacy skill 'over'"), "missing legacy skill reported")

func test_unknown_body_is_reported() -> void:
	var checker := GameCatalog.new()
	checker._validate_look("player x", {"body": "robot", "build": "slim", "hair": "spiky", "eyes": "round", "brows": "thin", "accessory": "none", "skin": 1, "height": 1.0})
	assert_eq(checker.errors.size(), 1, "one error")
	assert_true(checker.errors.size() == 1 and checker.errors[0].contains("body"), "the body is named")

func test_profile_shirts_change_the_home_kit() -> void:
	var catalog := GameCatalog.load_default()
	var home := catalog.home_team()
	assert_eq(home.kit_variants.size(), ProfileSetup.KIT_UNLOCK_STARS.size(), "one variant per profile shirt")
	assert_eq(home.with_kit_variant(0).kit["main"], home.kit["main"], "shirt 0 is the club colours")
	var blue := home.with_kit_variant(1)
	assert_true(blue.kit["main"] != home.kit["main"], "shirt 1 changes the main colour")
	assert_eq(blue.kit["shorts"], home.kit["shorts"], "unchanged parts keep the club colours")
	assert_eq(blue.players.size(), home.players.size(), "same players")
	assert_eq(home.with_kit_variant(99), home, "out of range keeps the club colours")

func test_rival_changes_kit_only_on_a_colour_clash() -> void:
	var catalog := GameCatalog.load_default()
	var home := catalog.home_team()
	var rival := catalog.rival_team()
	assert_eq(rival.against(home), rival, "coral against blue: no change")
	var away := rival.against(home.with_kit_variant(1))
	assert_true(away != rival, "blue against blue: away kit")
	assert_false(away.clashes_with(home.with_kit_variant(1)), "the away kit no longer clashes")
	for index in range(home.kit_variants.size()):
		assert_false(rival.against(home.with_kit_variant(index)).clashes_with(home.with_kit_variant(index)), "never a clash, shirt %d" % index)

func test_five_rivals_take_turns() -> void:
	var catalog := GameCatalog.load_default()
	var rivals := catalog.rivals()
	assert_eq(rivals.size(), 5, "Orages, Volcans, Lynx, Marées, Faucons")
	var seen: Array[String] = []
	for index in range(5):
		seen.append(catalog.rival_team(index).id)
	assert_eq(seen.size(), 5, "five matches")
	for rival in rivals:
		assert_true(seen.has(rival.id), "%s is met within five matches" % rival.id)
		assert_eq(rival.players.size(), 11, "%s has a full squad" % rival.id)
	assert_eq(catalog.rival_team(5).id, catalog.rival_team(0).id, "then it starts again")
