extends "res://tests/unit/unit_test.gd"
## The web game's match rules (WebRules), checked on every moment of the
## data file, in every format, for every position that plays it.

func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

## Every (moment, format, position id) the game can compose.
func _cases() -> Array[Dictionary]:
	var cases: Array[Dictionary] = []
	for team_size in [5, 8, 11]:
		for position: Dictionary in ScenarioData.positions_for(team_size):
			for sit: Dictionary in ScenarioData.role_pool(team_size, String(position["role"])):
				cases.append({"sit": sit, "team_size": team_size, "id": String(position["id"])})
	return cases

func test_every_moment_puts_a_carrier_of_the_right_team_on_the_ball() -> void:
	var seed_value := 1
	for case: Dictionary in _cases():
		var c := WebRules.compose(case["sit"], case["team_size"], case["id"], _rng(seed_value))
		seed_value += 1
		var team: Array = c["us"] if c["is_open"] else c["them"]
		var label := "%s %dv%d %s" % [case["sit"]["id"], case["team_size"], case["team_size"], case["id"]]
		assert_true((team[int(c["carrier"])] as Vector2).distance_to(c["ball"]) < 0.01, label + ": the carrier stands on the ball")
		assert_true(not (c["is_open"] and int(c["carrier"]) == int(c["me_idx"])), label + ": the child never starts with the ball")

func test_the_child_never_starts_on_the_answer() -> void:
	var seed_value := 100
	for case: Dictionary in _cases():
		var c := WebRules.compose(case["sit"], case["team_size"], case["id"], _rng(seed_value))
		seed_value += 1
		var start: Vector2 = c["us"][int(c["me_idx"])]
		var label := "%s %dv%d %s" % [case["sit"]["id"], case["team_size"], case["team_size"], case["id"]]
		# As in the web game, the start is pushed away from the ideal spot unless the touchline stops it.
		if start.x > 6.01 and start.x < 93.99 and start.y > 10.01 and start.y < 135.99:
			assert_true(start.distance_to(c["ideal"]) >= (10.9 if c["role"] == "GK" else 21.9), label + ": the start is away from the good spot")

func test_the_ideal_spot_is_good_and_every_decoy_wrong_with_its_advice() -> void:
	var seed_value := 300
	for case: Dictionary in _cases():
		var c := WebRules.compose(case["sit"], case["team_size"], case["id"], _rng(seed_value))
		seed_value += 1
		var label := "%s %dv%d %s" % [case["sit"]["id"], case["team_size"], case["team_size"], case["id"]]
		assert_eq(WebRules.judge(c, {"kind": "tap", "point": c["ideal"]})["res"], "good", label + ": the ideal spot is good")
		for decoy: Dictionary in c["decoys"]:
			var judged := WebRules.judge(c, {"kind": "tap", "point": decoy["p"]})
			if judged["res"] == "wrong":
				assert_false((judged["tip"] as Dictionary).is_empty(), label + ": a wrong spot says why")

func test_open_moments_keep_opponents_out_of_the_pass_lane() -> void:
	var seed_value := 500
	var checked := 0
	for case: Dictionary in _cases():
		var c := WebRules.compose(case["sit"], case["team_size"], case["id"], _rng(seed_value))
		seed_value += 1
		# Two close lanes (an extra good spot) can squeeze a player between them,
		# as in the web game, and a corner along the goal line has no room
		# to clear: check moments with one lane in open play.
		if not c["is_open"] or case["sit"]["theme"] == "set" or case["sit"].has("forced_opponents") or not (c["alts"] as Array).is_empty() or not (c["decoys"] as Array).filter(func(d: Dictionary) -> bool: return d["block"]).is_empty():
			continue
		var ball: Vector2 = c["ball"]
		var ideal: Vector2 = c["ideal"]
		for i in range(1, (c["them"] as Array).size()):
			var o: Vector2 = c["them"][i]
			if o.distance_to(ball) < 12.0:
				continue  # pressing the carrier, not blocking the pass
			var u := clampf((o - ball).dot(ideal - ball) / maxf((ideal - ball).length_squared(), 1.0), 0.05, 0.95)
			assert_true(o.distance_to(ball + (ideal - ball) * u) > 4.0, "%s: opponent %d is not on the pass to the good spot" % [case["sit"]["id"], i])
		checked += 1
	assert_true(checked >= 5, "open moments were checked (%d)" % checked)

func test_gk_radius_is_smaller_and_close_sits_between() -> void:
	var sit: Dictionary = ScenarioData.role_pool(5, "ST").filter(func(s: Dictionary) -> bool: return s["state"] == "open" and not s.has("forced_opponents"))[0]
	var c := WebRules.compose(sit, 5, "st", _rng(7))
	var r := WebRules.radius(5)
	var ideal: Vector2 = c["ideal"]
	c["alts"] = []
	assert_eq(WebRules.judge(c, {"kind": "tap", "point": ideal + Vector2(r.x - 0.5, 0)})["res"], "good", "inside the good radius")
	assert_eq(WebRules.judge(c, {"kind": "tap", "point": ideal + Vector2(r.y - 0.5, 0)})["res"], "close", "between the radii")
	assert_eq(WebRules.judge(c, {"kind": "late"})["res"], "late", "no answer is late")
	c["role"] = "GK"
	assert_eq(WebRules.judge(c, {"kind": "tap", "point": ideal + Vector2(r.x - 0.5, 0)})["res"], "close", "keepers must be more precise")

func test_pick_live_follows_possession_and_ball_target() -> void:
	var pool := ScenarioData.role_pool(5, "ST")
	var slot := ScenarioData.position_for(5, "st")
	var used := {}
	var near_their_goal := WebRules.pick_live(pool, slot, "open", Vector2(50, 30), used, _rng(3))
	assert_eq(String(near_their_goal["sit"]["state"]), "open", "our ball gives an open moment")
	assert_true(float(near_their_goal["sit"]["ball"][1]) < 70.0, "the moment's ball is near the target")
	var again := WebRules.pick_live(pool, slot, "close", Vector2(50, 100), used, _rng(4))
	assert_eq(String(again["sit"]["state"]), "close", "their ball gives a close moment")

func test_right_sided_slot_always_sees_moments_mirrored() -> void:
	var pool := ScenarioData.role_pool(5, "W")
	var picked := WebRules.pick_live(pool, ScenarioData.position_for(5, "rw"), "open", Vector2(80, 60), {}, _rng(9))
	assert_true(bool(picked["flip"]), "the right winger gets the mirrored side")

func test_five_a_side_only_moments_stay_out_of_eleven() -> void:
	for sit: Dictionary in ScenarioData.role_pool(11, "CB"):
		assert_false(bool(sit.get("only5", false)), "only5 moment in 11-a-side: " + String(sit["id"]))
	assert_eq(ScenarioData.role_pool(5, "ST").size() > 0, true, "the data file loads")
