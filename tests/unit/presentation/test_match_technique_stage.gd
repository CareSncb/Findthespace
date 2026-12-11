extends "res://tests/unit/unit_test.gd"
## Which special technique a full Spirit gauge plays in a real match.

var catalog: GameCatalog

func before_each() -> void:
	catalog = GameCatalog.load_default()

func test_attackers_shoot_when_their_team_has_the_ball() -> void:
	var technique := MatchTechniqueStage.choose(catalog, null, "ST", 0, "open")
	assert_true(technique != null, "a striker always has a technique")
	assert_eq(technique.id, "meteor_shot", "the strongest unlocked shot at 0 stars")
	assert_true(MatchTechniqueStage.scores(technique), "a shot technique scores")

func test_defenders_intercept_when_the_other_team_has_the_ball() -> void:
	var technique := MatchTechniqueStage.choose(catalog, null, "CB", 0, "close")
	assert_eq(technique.id, "flash_read", "centre-back reads the pass")
	assert_false(MatchTechniqueStage.scores(technique), "an interception is not a goal")

func test_more_stars_unlock_stronger_defending() -> void:
	var technique := MatchTechniqueStage.choose(catalog, null, "CB", 7, "close")
	assert_eq(technique.id, "iron_wall", "iron wall (power 4) beats flash read once unlocked")

func test_keeper_saves_when_defending_and_passes_when_attacking() -> void:
	assert_eq(MatchTechniqueStage.choose(catalog, null, "GK", 0, "close").id, "granite_hand", "keeper save")
	var with_ball := MatchTechniqueStage.choose(catalog, null, "GK", 0, "open")
	assert_eq(with_ball.kind, "save", "no keeper pass before 4 stars: falls back to a save")
	assert_eq(MatchTechniqueStage.choose(catalog, null, "GK", 4, "open").id, "moon_lob", "moon lob from 4 stars")

func test_full_backs_pass_when_attacking() -> void:
	var technique := MatchTechniqueStage.choose(catalog, null, "FB", 0, "open")
	assert_eq(technique.id, "laser_pass", "full-backs have no shot: the pass group comes next")

func test_striker_without_defending_technique_falls_back_to_a_dribble() -> void:
	var technique := MatchTechniqueStage.choose(catalog, null, "ST", 0, "close")
	assert_eq(technique.kind, "dribble", "a pressing striker wins the ball and dribbles")

func test_signature_technique_wins() -> void:
	var player := PlayerData.new()
	player.signature = "spiral_shot"
	assert_eq(MatchTechniqueStage.choose(catalog, player, "W", 6, "open").id, "spiral_shot", "signature first")

func test_meteor_shot_shouts_its_own_name() -> void:
	assert_true(MatchTechniqueStage.shouts_its_name(catalog.technique("meteor_shot")), "meteor shot has a shout_text effect")
