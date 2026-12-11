extends SceneTree
## Prints the node tree, skeleton bones and mesh bounds of an imported glTF.
## Usage: godot --headless --path . -s res://tools/dev/inspect_character.gd -- res://path/model.gltf

func _initialize() -> void:
	var path := String(OS.get_cmdline_user_args()[0])
	var scene: PackedScene = load(path)
	var root := scene.instantiate()
	_print_tree(root, 0)
	for skeleton: Skeleton3D in root.find_children("*", "Skeleton3D", true, false):
		print("bones: ", skeleton.get_bone_count())
		for bone in range(skeleton.get_bone_count()):
			var rest := skeleton.get_bone_global_rest(bone)
			print("  %2d %-16s parent=%-3d pos=%s" % [bone, skeleton.get_bone_name(bone), skeleton.get_bone_parent(bone), rest.origin.snapped(Vector3.ONE * 0.001)])
	for mesh_instance: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := mesh_instance.mesh
		print("mesh %s surfaces=%d aabb=%s" % [mesh_instance.name, mesh.get_surface_count(), mesh.get_aabb()])
		for s in range(mesh.get_surface_count()):
			var material := mesh.surface_get_material(s)
			print("   surface %d material=%s verts=%d" % [s, material.resource_name if material else "-", (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()])
	root.free()
	quit()

func _print_tree(node: Node, depth: int) -> void:
	print("  ".repeat(depth), node.name, " <", node.get_class(), ">")
	for child in node.get_children():
		_print_tree(child, depth + 1)
