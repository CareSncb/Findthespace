extends "res://tests/unit/unit_test.gd"
## Trophy counters and cups ported from the web game.

var book: TrophyBook

func before_each() -> void:
	book = TrophyBook.load_default()

func _events(results: Array, state: String = "open", response_ms: int = 900) -> Array:
	var events: Array = []
	for good: Variant in results:
		events.append({"id": "x", "state": state, "correct": bool(good), "response_ms": response_ms})
	return events

func _context(mode: String = "live", team_size: int = 5, position_id: String = "st", role: String = "ST", date: String = "2026-12-01") -> Dictionary:
	return {"mode": mode, "team_size": team_size, "position_id": position_id, "role": role, "date": date}

func test_catalog_has_every_web_cup() -> void:
	assert_eq(book.cups.size(), 29, "6 general + 15 position + 5 hard + 2 skill + legend")
	var challenges := 0
	var known: Array[String] = []
	known.append_array(TrophyBook.BUCKET_STATS)
	known.append_array(TrophyBook.LIST_STATS)
	known.append_array(TrophyBook.PROFILE_STATS)
	for cup_data: Dictionary in book.cups:
		for challenge: Dictionary in cup_data.get("challenges", []):
			challenges += 1
			assert_true(known.has(String(challenge["stat"])), "%s reads a known stat" % challenge["id"])
			assert_false(String(challenge["text"]["fr"]).is_empty() or String(challenge["text"]["nl"]).is_empty(), "%s texts" % challenge["id"])
	assert_eq(challenges, 70, "70 challenges")

func test_first_win_gives_the_first_cup() -> void:
	var stats := {}
	assert_false(book.won_ids(stats).has("start"), "nothing at the start")
	var report := {"correct": 5, "total": 6, "team_goals": 2, "opponent_goals": 1, "stars": 3, "scenario_events": _events([true, true, true, true, true, false])}
	book.record_match(stats, report, _context())
	assert_eq(TrophyBook.value(stats, "wins"), 1, "a live match is won on goals")
	assert_eq(TrophyBook.value(stats, "good", "5-st"), 5, "counted for the 5-a-side striker too")
	assert_true(book.won_ids(stats).has("start"), "play, choose well 5 times, win: Premiers Pas")
	assert_eq(TrophyBook.value(stats, "best_streak"), 5, "five good answers in a row")

func test_exercises_are_won_on_answers_and_clean_sheets_need_the_live_match() -> void:
	var stats := {}
	book.record_match(stats, {"correct": 3, "total": 8, "scenario_events": _events([true, true, true, false, false, false, false, false])}, _context("open_close"))
	assert_eq(TrophyBook.value(stats, "wins"), 0, "3 good out of 8 is not a win")
	assert_eq(TrophyBook.value(stats, "clean"), 0, "no goals in an exercise, no clean sheet")
	book.record_match(stats, {"correct": 8, "total": 8, "team_goals": 0, "opponent_goals": 0, "scenario_events": _events([true, true, true, true, true, true, true, true], "close")}, _context())
	assert_eq(TrophyBook.value(stats, "clean"), 1, "live match without conceding")
	assert_eq(TrophyBook.value(stats, "close_perfect"), 1, "all FERMER answers right")

func test_true_match_flash_needs_perfect_and_fast() -> void:
	var stats := {}
	book.record_match(stats, {"correct": 8, "total": 8, "stars": 3, "scenario_events": _events([true, true, true, true, true, true, true, true], "open", 800)}, _context("true_match", 5, "gk", "GK"))
	assert_eq(TrophyBook.value(stats, "true_flash", "5-gk"), 1, "perfect and fast")
	book.record_match(stats, {"correct": 8, "total": 8, "stars": 3, "scenario_events": _events([true, true, true, true, true, true, true, true], "open", 2500)}, _context("true_match", 5, "gk", "GK"))
	assert_eq(TrophyBook.value(stats, "true_flash", "5-gk"), 1, "slow answers do not count")
	assert_eq(TrophyBook.value(stats, "true_perfect", "5-gk"), 2, "both were perfect")

func test_days_in_a_row() -> void:
	var stats := {}
	for date: String in ["2026-12-01", "2026-12-01", "2026-12-02", "2026-12-03", "2026-12-05"]:
		book.record_match(stats, {"correct": 1, "total": 2, "scenario_events": []}, _context("live", 5, "st", "ST", date))
	assert_eq(TrophyBook.value(stats, "best_days"), 3, "1, 2, 3 December; the 5th restarts")

func test_dribbles_count_for_the_skill_cups() -> void:
	var stats := {}
	book.record_match(stats, {"correct": 1, "total": 1, "skills": ["over", "cruyff"], "techniques": ["elastico", "meteor_shot"], "scenario_events": []}, _context())
	assert_eq(TrophyBook.value(stats, "skill_count"), 3, "two dribbles plus one dribble technique; the shot is not a dribble")
	assert_eq(TrophyBook.value(stats, "skills"), 3, "three different moves")

func test_legend_needs_every_gold_position_cup() -> void:
	var legend := book.cup("legend")
	assert_eq((legend["requires"] as Array).size(), 5, "five gold cups")
	assert_false(book.is_won({}, legend), "not won from nothing")

func test_skill_pick_follows_the_web_rules() -> void:
	for attempt in range(20):
		assert_true(["over", "cruyff"].has(MatchTechniqueStage.pick_skill("GK", true, [])), "keepers: over or cruyff")
		assert_true(["over", "cruyff", "elastico"].has(MatchTechniqueStage.pick_skill("ST", false, [])), "slow: simple moves")
	assert_eq(MatchTechniqueStage.pick_skill("GK", true, ["over"]), "cruyff", "a new move first")

func test_kits_unlock_with_stars_then_trophies() -> void:
	assert_true(ProfileSetup.is_kit_unlocked(0, 0, 0), "club colours from the start")
	assert_false(ProfileSetup.is_kit_unlocked(4, 99, 9), "black needs 10 trophies")
	assert_true(ProfileSetup.is_kit_unlocked(4, 0, 10), "black with 10 trophies")
	assert_true(ProfileSetup.is_kit_unlocked(5, 0, 15), "gold with 15 trophies")
