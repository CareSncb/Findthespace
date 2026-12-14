extends "res://tests/unit/unit_test.gd"
## Tactical moments ported from the web game, mirroring and player placement.

const ROLES: Array[String] = ["GK", "CB", "FB", "CM", "W", "ST"]

func test_every_web_moment_is_available() -> void:
	var ids: Dictionary = {}
	var total := 0
	for team_size: int in [5, 8, 11]:
		for position: Dictionary in ScenarioData.positions_for(team_size):
			var position_id := String(position["id"])
			var pool := ScenarioData.tactical_scenarios_for(team_size, position_id)
			for theme in ["press2", "one2", "back", "set"]:
				pool.append_array(ScenarioData.thematic_scenarios_for(team_size, position_id, theme))
			for scenario: Dictionary in pool:
				ids[String(scenario["id"])] = true
	total = ids.size()
	assert_eq(total, 137, "the 137 moments of the web game (64 first port + 73 ported)")

func test_every_role_has_open_and_close_everyday_moments() -> void:
	var by_role := {"GK": "gk", "CB": "cb", "FB": "lb", "CM": "cm", "W": "lw", "ST": "st"}
	for role: String in ROLES:
		var pool := ScenarioData.tactical_scenarios_for(8 if role != "CB" else 5, by_role[role])
		var open := pool.filter(func(item: Dictionary) -> bool: return item["state"] == "open").size()
		var close := pool.size() - open
		assert_true(open >= 4 and close >= 4, "%s: %d open / %d close" % [role, open, close])

func test_moments_are_valid() -> void:
	for scenario: Dictionary in ScenarioData._ported_situations():
		var label := String(scenario.get("id", "?"))
		assert_true(ROLES.has(String(scenario.get("role", ""))), label + ": role")
		assert_true(["open", "close"].has(String(scenario.get("state", ""))), label + ": state")
		for key: String in ["ball", "target"]:
			var point: Array = scenario[key]
			assert_true(point[0] >= 0 and point[0] <= 100 and point[1] >= 0 and point[1] <= 140, label + ": " + key + " on the pitch")
		assert_eq((scenario["decoys"] as Array).size(), 2, label + ": two decoys")
		assert_false(String(scenario["tip"]["fr"]).is_empty() or String(scenario["tip"]["nl"]).is_empty(), label + ": tips")

func test_alternatives_are_attached() -> void:
	var pool := ScenarioData.tactical_scenarios_for(5, "st")
	var found := false
	for scenario: Dictionary in pool:
		if not (scenario.get("alternatives", []) as Array).is_empty():
			found = true
	assert_true(found, "striker moments carry their other good spots")

func test_right_side_players_get_mirrored_moments() -> void:
	var left := ScenarioData.tactical_scenarios_for(5, "lw")
	var right := ScenarioData.tactical_scenarios_for(5, "rw")
	assert_eq(left.size(), right.size(), "same moments on both wings")
	for index in range(left.size()):
		# Mirrored, give or take the web game's small jitter (up to 6 on each side).
		assert_near(float(right[index]["target"][0]), 100.0 - float(left[index]["target"][0]), 12.0, "right winger target mirrored")
		assert_true(bool(right[index]["mirrored"]) and not bool(left[index]["mirrored"]), "only the right winger sees it mirrored")
		assert_eq(right[index]["id"], left[index]["id"], "same id: mistakes are counted together")

func test_forced_opponent_and_mate_take_the_nearest_player() -> void:
	var positions := ScenarioData.positions_for(5)
	var scenario := {"state": "open", "ball": [50, 70], "target": [50, 40], "forced_opponents": [[40, 104]], "mates": [[12, 62]]}
	var arranged := TacticalRules.arrange_players(positions, scenario, "st")
	assert_true((arranged["them"] as Array).has(Vector2(40, 104)), "an opponent stands on the forced point")
	assert_true((arranged["us"] as Array).has(Vector2(12, 62)), "a team mate stands on the mate point")
	assert_eq(arranged["them"][0], Vector2(50.0, 7.0), "the opponents' keeper never moves")

func test_a_mate_presses_unless_it_is_your_job() -> void:
	var positions := ScenarioData.positions_for(5)
	var scenario := {"state": "close", "ball": [20, 90], "target": [42, 112]}
	var arranged := TacticalRules.arrange_players(positions, scenario, "cb")
	var pressing := Vector2(20.0 + 30.0 * 0.06, 99.0)
	assert_true((arranged["us"] as Array).has(pressing), "nearest team mate steps in front of the ball")
	scenario["press"] = true
	var own_job := TacticalRules.arrange_players(positions, scenario, "cb")
	assert_false((own_job["us"] as Array).has(pressing), "press moment: nobody presses for you")
