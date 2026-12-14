extends "res://tests/unit/unit_test.gd"
## HairBuilder: every style of PlayerData builds outward-facing geometry.

const CENTER := Vector3(0.0, 1.7, 0.0)
const RADII := Vector3(0.09, 0.105, 0.1)

func test_every_player_hair_style_builds() -> void:
	for style: String in PlayerData.HAIR_STYLES:
		assert_true(HairBuilder.STYLES.has(style), "builder knows %s" % style)
		var mesh := HairBuilder.build(style, CENTER, RADII)
		assert_true(mesh.get_surface_count() >= 1, "%s has a hair surface" % style)
		var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		assert_true(vertices.size() > 100, "%s has geometry" % style)

func test_normals_point_away_from_the_head() -> void:
	var mesh := HairBuilder.build("buzz", CENTER, RADII)
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var outward := 0
	for index in range(vertices.size()):
		if normals[index].dot(vertices[index] - CENTER) > 0.0:
			outward += 1
	assert_true(float(outward) / vertices.size() > 0.95, "cap normals face outwards (%d of %d)" % [outward, vertices.size()])

func test_headband_is_a_second_surface() -> void:
	assert_eq(HairBuilder.build("spiky", CENTER, RADII).get_surface_count(), 1, "no band by default")
	assert_eq(HairBuilder.build("spiky", CENTER, RADII, true).get_surface_count(), 2, "headband accessory adds a band")
	assert_eq(HairBuilder.build("long_band", CENTER, RADII).get_surface_count(), 2, "long_band style always has its band")
