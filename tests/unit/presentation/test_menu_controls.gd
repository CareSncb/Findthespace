extends "res://tests/unit/unit_test.gd"
## Menu controls: position remapping between formats, the position pitch,
## chips and touch scrolling helpers.

func test_remap_keeps_the_same_place() -> void:
	assert_eq(ScenarioData.remap_position("st", 5, 11), "st", "same id in the other format")
	assert_eq(ScenarioData.remap_position("cb", 8, 11), "lcb", "a centre back stays a centre back")
	assert_eq(ScenarioData.remap_position("lcm", 11, 5), "gk", "no midfielder in 5-a-side: first position")
	for team_size: int in [5, 8, 11]:
		for entry: Dictionary in ScenarioData.positions_for(team_size):
			for target: int in [5, 8, 11]:
				var mapped := ScenarioData.remap_position(String(entry["id"]), team_size, target)
				assert_eq(String(ScenarioData.position_for(target, mapped)["id"]), mapped, "%s %d→%d is a real position" % [entry["id"], team_size, target])

func test_position_pitch_has_one_chip_per_position() -> void:
	for team_size: int in [5, 8, 11]:
		var pitch := PositionPitch.new()
		pitch.setup(team_size, "st", "fr")
		var dots := pitch.find_children("Position_*", "Button", false, false)
		assert_eq(dots.size(), ScenarioData.positions_for(team_size).size(), "%d-a-side chips" % team_size)
		assert_eq(pitch.selected_id, "st", "striker selected")
		pitch.free()

func test_position_pitch_falls_back_to_a_real_position() -> void:
	var pitch := PositionPitch.new()
	pitch.setup(5, "lcm", "nl")
	assert_eq(pitch.selected_id, "gk", "unknown in 5-a-side: first position")
	pitch.free()

func test_position_points_stay_inside_and_keep_order() -> void:
	var area := Vector2(354.0, 360.0)
	var keeper := PositionPitch.to_local_point(Vector2(50.0, 133.0), area)
	var striker := PositionPitch.to_local_point(Vector2(50.0, 40.0), area)
	assert_true(striker.y < keeper.y, "the striker is above the keeper")
	for point: Vector2 in [keeper, striker, PositionPitch.to_local_point(Vector2(12.0, 48.0), area), PositionPitch.to_local_point(Vector2(88.0, 48.0), area)]:
		assert_true(Rect2(Vector2.ZERO, area).has_point(point), "inside the picker: %s" % point)

func test_chips_select_one() -> void:
	var chips := ChoiceChips.new()
	chips.setup([["5", "5"], ["8", "8"], ["11", "11"]], "8", 3)
	assert_eq(chips.selected_id, "8", "initial choice")
	chips.select("11")
	assert_eq(chips.selected_id, "11", "new choice")
	chips.free()

func test_release_buttons_drops_a_press() -> void:
	var holder := Control.new()
	var button := Button.new()
	holder.add_child(button)
	TouchScroll.release_buttons(holder)
	assert_true(not button.disabled, "buttons stay enabled")
	var off := Button.new()
	off.disabled = true
	holder.add_child(off)
	TouchScroll.release_buttons(holder)
	assert_true(off.disabled, "a disabled button stays disabled")
	holder.free()

func test_every_scenario_has_a_ball_carrier() -> void:
	var reach := float(ScenarioData.MATCH_SETTINGS["carrier_reach"]) + float(ScenarioData.MATCH_SETTINGS["carrier_behind"])
	for team_size: int in [5, 8, 11]:
		var positions: Array = ScenarioData.positions_for(team_size)
		for entry: Dictionary in positions:
			var me := String(entry["id"])
			for scenario: Dictionary in ScenarioData.tactical_scenarios_for(team_size, me):
				var arranged := TacticalRules.arrange_players(positions, scenario, me)
				var carrier := int(arranged.get("carrier", -1))
				var team: Array = arranged["us"] if String(scenario.get("state", "")) == "open" else arranged["them"]
				var ball := Vector2(float(scenario["ball"][0]), float(scenario["ball"][1]))
				if carrier < 0 or (team[carrier] as Vector2).distance_to(ball) > reach + 0.01:
					assert_true(false, "%s (%d, %s): nobody on the ball" % [scenario.get("id", "?"), team_size, me])
					return
				if String(scenario.get("state", "")) == "open" and String(positions[carrier]["id"]) == me:
					assert_true(false, "%s: the child carries the ball" % scenario.get("id", "?"))
					return
	assert_true(true, "the ball always has a carrier")
