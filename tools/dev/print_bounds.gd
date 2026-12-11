extends SceneTree
## Prints vertex bounds of body regions (debug helper for kit zones, face and hair fitting).
func _initialize() -> void:
	for path in ["res://assets/characters/quaternius/body/Superhero_Male_FullBody.gltf", "res://assets/characters/quaternius/body/Superhero_Female_FullBody.gltf"]:
		var body: Node = (load(path) as PackedScene).instantiate()
		var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
		print(path.get_file(), " head bone ", skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin, " neck ", skeleton.get_bone_global_rest(skeleton.find_bone("neck_01")).origin)
		for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var head_min := Vector3.INF
			var head_max := -Vector3.INF
			var front_z := -INF
			for v in verts:
				if v.y > 1.5:
					head_min = head_min.min(v)
					head_max = head_max.max(v)
				if v.y > 1.55 and absf(v.x) < 0.02:
					front_z = maxf(front_z, v.z)
			print("  ", mi.name, " verts=", verts.size(), " aabb=", mi.mesh.get_aabb(), " skin=", mi.skin != null)
			print("     above 1.5: ", head_min, " .. ", head_max, " nose z=", front_z)
		var mesh: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[-1]
		var vs: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for y in [0.05, 0.1, 0.3, 0.45, 0.5, 0.6, 0.8, 0.95, 1.05, 1.2, 1.35, 1.45, 1.5, 1.55, 1.6, 1.65, 1.7, 1.75, 1.8]:
			var mx := 0.0
			var zmin := INF
			var zmax := -INF
			for v in vs:
				if absf(v.y - y) < 0.01:
					mx = maxf(mx, absf(v.x))
					if absf(v.x) < 0.25:
						zmin = minf(zmin, v.z)
						zmax = maxf(zmax, v.z)
			print("     y=%.2f max|x|=%.3f torso z %.3f..%.3f" % [y, mx, zmin, zmax])
		print("  format ", mesh.mesh.surface_get_format(0), " 8 weights=", (mesh.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) != 0)
		body.free()
	quit()
