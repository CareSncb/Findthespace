extends "res://tests/unit/unit_test.gd"
## KitMesh: kit regions from rest positions (male reference body, metres).

func test_feet_to_head_regions() -> void:
	assert_eq(KitMesh.region_for(Vector3(0.1, 0.05, 0.0)), KitMesh.REGION_BOOTS, "foot is a boot")
	assert_eq(KitMesh.region_for(Vector3(0.1, 0.3, 0.0)), KitMesh.REGION_SOCKS, "shin is a sock")
	assert_eq(KitMesh.region_for(Vector3(0.1, 0.52, 0.0)), KitMesh.REGION_SKIN, "knee is bare")
	assert_eq(KitMesh.region_for(Vector3(0.1, 0.8, 0.0)), KitMesh.REGION_SHORTS, "thigh wears shorts")
	assert_eq(KitMesh.region_for(Vector3(0.0, 1.25, 0.1)), KitMesh.REGION_SHIRT, "chest wears the shirt")
	assert_eq(KitMesh.region_for(Vector3(0.0, 1.7, 0.08)), KitMesh.REGION_HEAD, "face is the head")

func test_short_sleeves_end_mid_arm() -> void:
	# T-pose arm at shoulder height: upper arm in the sleeve, forearm bare.
	assert_eq(KitMesh.region_for(Vector3(0.3, 1.45, 0.0)), KitMesh.REGION_SHIRT, "upper arm in the sleeve")
	assert_eq(KitMesh.region_for(Vector3(0.6, 1.45, 0.0)), KitMesh.REGION_SKIN, "forearm bare")
	assert_eq(KitMesh.region_for(Vector3(0.9, 1.45, 0.0)), KitMesh.REGION_SKIN, "hand bare")

func test_softened_normals_stay_unit_and_round_the_head() -> void:
	# A tiny two-triangle patch on the "face" with sharply different normals.
	var vertices := PackedVector3Array([Vector3(0, 1.7, 0.1), Vector3(0.02, 1.7, 0.1), Vector3(0, 1.72, 0.1), Vector3(0.02, 1.72, 0.1)])
	var normals := PackedVector3Array([Vector3(1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, 1)])
	var indices := PackedInt32Array([0, 1, 2, 1, 3, 2])
	var regions := PackedInt32Array([KitMesh.REGION_HEAD, KitMesh.REGION_HEAD, KitMesh.REGION_HEAD, KitMesh.REGION_HEAD])
	var result := KitMesh.soften_normals(vertices, normals, indices, regions, Vector3(0, 1.7, 0.0), Vector3(0.1, 0.1, 0.1))
	for normal in result:
		assert_near(normal.length(), 1.0, 0.001, "normal stays unit length")
		assert_true(normal.z > 0.8, "face normals lean towards the front of the head ellipsoid")
