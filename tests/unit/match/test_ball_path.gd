extends "res://tests/unit/unit_test.gd"
## Contacts without physics: passes lift over bodies, players keep apart.

func _bodies(points: Array) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for point: Vector3 in points:
		result.append(point)
	return result

func test_clear_line_keeps_the_low_pass() -> void:
	var peak := BallPath.peak_height(Vector3(0, 0, 0), Vector3(0, 0, -20), _bodies([Vector3(5, 0, -10)]), 1.8, 1.4, 4.2, 9.0)
	assert_eq(peak, 1.8, "nobody on the line: low pass")

func test_body_in_the_middle_is_lobbed() -> void:
	var peak := BallPath.peak_height(Vector3(0, 0, 0), Vector3(0, 0, -20), _bodies([Vector3(0.5, 0, -10)]), 1.8, 1.4, 4.2, 9.0)
	assert_true(absf(peak - 4.2) < 0.01, "over the head at mid-flight (got %.2f)" % peak)

func test_passer_and_receiver_do_not_lift_the_ball() -> void:
	var peak := BallPath.peak_height(Vector3(0, 0, 0), Vector3(0, 0, -20), _bodies([Vector3(0, 0, -0.5), Vector3(0, 0, -19.8)]), 1.8, 1.4, 4.2, 9.0)
	assert_eq(peak, 1.8, "the ends of the pass are the players touching it")

func test_lob_is_capped() -> void:
	var peak := BallPath.peak_height(Vector3(0, 0, 0), Vector3(0, 0, -20), _bodies([Vector3(0, 0, -2.6)]), 1.8, 1.4, 4.2, 9.0)
	assert_true(peak <= 9.0 and peak > 4.2, "near an end: higher, never above the cap (got %.2f)" % peak)

func test_separate_keeps_the_gap_and_fixed_points() -> void:
	var points: Array[Vector2] = [Vector2(50, 50), Vector2(51, 50), Vector2(50, 50), Vector2(80, 80)]
	var fixed: Array[int] = [0]
	var apart := BallPath.separate(points, fixed, 4.0)
	assert_eq(apart[0], Vector2(50, 50), "the child's player never moves")
	assert_eq(apart[3], Vector2(80, 80), "far players stay")
	for a in range(apart.size()):
		for b in range(a + 1, apart.size()):
			assert_true(apart[a].distance_to(apart[b]) >= 3.99, "%d and %d keep the gap" % [a, b])
	assert_eq(BallPath.separate(points, fixed, 4.0), apart, "deterministic")

func test_push_out_slides_around_a_body() -> void:
	var bodies: Array[Vector2] = [Vector2(50, 50)]
	var out := BallPath.push_out(Vector2(51, 50), bodies, 4.0)
	assert_true(absf(out.distance_to(Vector2(50, 50)) - 4.0) < 0.001, "pushed to the edge")
	assert_eq(BallPath.push_out(Vector2(60, 50), bodies, 4.0), Vector2(60, 50), "free spot unchanged")

func test_arranged_players_never_overlap() -> void:
	for team_size: int in [5, 8, 11]:
		var positions: Array = ScenarioData.positions_for(team_size)
		for scenario: Dictionary in ScenarioData.tactical_scenarios_for(team_size, String(positions[positions.size() - 1]["id"])):
			var arranged := TacticalRules.arrange_players(positions, scenario, String(positions[positions.size() - 1]["id"]))
			var everyone: Array[Vector2] = []
			everyone.append_array(arranged["us"])
			everyone.append_array(arranged["them"])
			for a in range(everyone.size()):
				for b in range(a + 1, everyone.size()):
					if everyone[a].distance_to(everyone[b]) < 3.9:
						assert_true(false, "%s (%dv%d): players %d and %d overlap" % [scenario.get("id", "?"), team_size, team_size, a, b])
						return
	assert_true(true, "no overlap in any situation")
