extends "res://tests/unit/unit_test.gd"
## TechniqueSelector: filters, signature priority, power order, next unlock.

var catalog: GameCatalog

func _technique(id: String, kind: String, roles: Array, stars: int, power: int) -> TechniqueData:
	return TechniqueData.from_dict({"id": id, "kind": kind, "roles": roles, "unlock_stars": stars, "power": power})

func before_each() -> void:
	catalog = GameCatalog.new()
	catalog.techniques.append(_technique("basic_shot", "shot", ["ST", "W"], 0, 2))
	catalog.techniques.append(_technique("big_shot", "shot", ["ST"], 0, 4))
	catalog.techniques.append(_technique("locked_shot", "shot", ["ST"], 10, 5))
	catalog.techniques.append(_technique("curve", "curve_shot", ["W"], 3, 3))
	catalog.techniques.append(_technique("save", "save", ["GK"], 0, 3))

func test_role_and_stars_filter() -> void:
	var ids: Array[String] = []
	for item: TechniqueData in TechniqueSelector.available(catalog, "ST", 0, ["shot"] as Array[String]):
		ids.append(item.id)
	assert_eq(ids, ["basic_shot", "big_shot"] as Array[String], "locked and other-role techniques excluded")

func test_signature_wins_when_available() -> void:
	var player := PlayerData.new()
	player.signature = "basic_shot"
	var picked := TechniqueSelector.pick(catalog, player, "ST", 0, ["shot"] as Array[String])
	assert_eq(picked.id, "basic_shot", "signature beats a stronger technique")

func test_most_powerful_without_signature() -> void:
	var player := PlayerData.new()
	player.signature = "locked_shot"
	assert_eq(TechniqueSelector.pick(catalog, player, "ST", 0, ["shot"] as Array[String]).id, "big_shot", "locked signature ignored")
	assert_eq(TechniqueSelector.pick(catalog, player, "ST", 10, ["shot"] as Array[String]).id, "locked_shot", "signature once unlocked")

func test_no_candidate_returns_null() -> void:
	assert_true(TechniqueSelector.pick(catalog, null, "CB", 99, ["shot"] as Array[String]) == null, "defender has no shot here")

func test_next_unlock() -> void:
	assert_eq(TechniqueSelector.next_unlock(catalog, "W", 0).id, "curve", "next for winger")
	assert_eq(TechniqueSelector.next_unlock(catalog, "ST", 0).id, "locked_shot", "next for striker")
	assert_true(TechniqueSelector.next_unlock(catalog, "GK", 0) == null, "keeper has everything")

func test_every_shipped_player_has_a_technique_for_each_action_family() -> void:
	var shipped := GameCatalog.load_default()
	for team: TeamData in shipped.teams:
		for player: PlayerData in team.players:
			var role := GameCatalog.role_for_slot(player.slot)
			var signature := shipped.technique(player.signature)
			var picked := TechniqueSelector.pick(shipped, player, role, 999, [signature.kind] as Array[String])
			assert_eq(picked.id, player.signature, "%s uses their signature once everything is unlocked" % player.id)
