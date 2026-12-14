extends SceneTree
## Prints rest transforms of a few bones (debug helper).
func _initialize() -> void:
	var body: Node = (load("res://assets/characters/quaternius/body/Superhero_Male_FullBody.gltf") as PackedScene).instantiate()
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	for name in ["root", "pelvis", "thigh_l", "Head", "upperarm_l", "foot_l"]:
		var bone := skeleton.find_bone(name)
		print(name, " local=", skeleton.get_bone_rest(bone), "\n   global_basis=", skeleton.get_bone_global_rest(bone).basis.get_euler() * 57.2958)
	print("skeleton node transform ", skeleton.transform, " armature ", (skeleton.get_parent() as Node3D).transform)
	body.free()
	quit()
