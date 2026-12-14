extends "res://tests/unit/unit_test.gd"
## AvatarStats: the avatar card reflects real progress.

var tuning: Dictionary

func before_each() -> void:
	tuning = GameCatalog.load_default().tuning

func test_new_profile_starts_at_base() -> void:
	var session := SessionData.new()
	var stats := AvatarStats.compute(session, tuning)
	for key: String in ["speed", "technique", "power", "vision", "defense", "stamina"]:
		assert_eq(int(stats.get(key, -1)), 55, "new profile %s" % key)

func test_mastered_profile_reaches_max() -> void:
	var session := SessionData.new()
	session.decisions_correct = 50
	session.decisions_total = 50
	session.reaction_ms_total = 800 * 10
	session.reaction_count = 10
	session.matches_played = 40
	session.training_sessions = 30
	session.stars_earned = 50
	var stats := AvatarStats.compute(session, tuning)
	for key: String in ["speed", "technique", "power", "vision", "defense", "stamina"]:
		assert_eq(int(stats.get(key, -1)), 99, "mastered %s" % key)

func test_open_and_close_accuracy_feed_vision_and_defense() -> void:
	var session := SessionData.new()
	session.decisions_correct = 5
	session.decisions_total = 10
	session.match_history = [{"open_correct": 4, "open_total": 4, "close_correct": 1, "close_total": 4}] as Array[Dictionary]
	var stats := AvatarStats.compute(session, tuning)
	assert_eq(int(stats["vision"]), 99, "all open decisions right")
	assert_eq(int(stats["defense"]), 66, "55 + 44 * 0.25 = 66")

func test_reaction_time_midpoint() -> void:
	var session := SessionData.new()
	session.reaction_ms_total = 1950
	session.reaction_count = 1
	assert_eq(int(AvatarStats.compute(session, tuning)["speed"]), 77, "halfway between 3000 and 900 ms: 55 + 22")

func test_avatar_uses_profile_look() -> void:
	var session := SessionData.new()
	session.player_name = "Lucas"
	session.skin_tone = 3
	session.hair_style = 2
	var avatar := AvatarStats.create_avatar(session, tuning, "meteor_shot")
	assert_true(avatar.is_avatar, "flagged as avatar")
	assert_eq(avatar.first_name, "Lucas", "profile name")
	assert_eq(int(avatar.look["skin"]), 3, "profile skin tone")
	assert_eq(String(avatar.look["hair"]), "spiky", "profile hair style")
	assert_eq(avatar.signature, "meteor_shot", "chosen signature")
