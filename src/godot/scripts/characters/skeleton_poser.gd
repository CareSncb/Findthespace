extends RefCounted
class_name SkeletonPoser
## Poses a skeleton from world-space rotation changes ("deltas") measured from
## a reference standing pose with the arms down.
##
## The same maths serves two purposes:
## - retargeting motion capture: a source bone's delta is copied onto the
##   matching target bone, so differently built skeletons move alike;
## - authoring football moves: a pose is written as deltas in character space
##   (see src/godot/data/animations.json).
##
## A bone without its own delta inherits its parent's, so it stays rigid with
## its parent as in the reference pose.
##
## Character space: the body faces +Z, +X is the character's LEFT, +Y is up.
## Rotations are Euler angles in degrees (Godot YXZ order):
##   x: negative swings a hanging limb forward; positive bends the spine forward
##   y: positive turns to the character's left
##   z: positive moves a hanging limb toward the character's left side

var bone_names: PackedStringArray = PackedStringArray()
var parents: PackedInt32Array = PackedInt32Array()
## World rotation of every bone in the reference pose.
var reference_world: Array[Quaternion] = []
## World position of every bone in the reference pose.
var reference_positions: Array[Vector3] = []
## Rest local position of every bone (used for the pelvis height track).
var rest_local_positions: Array[Vector3] = []

## Build from a skeleton's rest pose. With `hang_arms`, the T-pose arms are
## turned to hang along the body, which is the neutral pose of every clip.
static func from_skeleton(skeleton: Skeleton3D, hang_arms: bool = true) -> SkeletonPoser:
	var poser := SkeletonPoser.new()
	for bone in range(skeleton.get_bone_count()):
		poser.bone_names.append(skeleton.get_bone_name(bone))
		poser.parents.append(skeleton.get_bone_parent(bone))
		var rest := skeleton.get_bone_global_rest(bone)
		poser.reference_world.append(rest.basis.orthonormalized().get_rotation_quaternion())
		poser.reference_positions.append(rest.origin)
		poser.rest_local_positions.append(skeleton.get_bone_rest(bone).origin)
	if hang_arms:
		for side: String in ["l", "r"]:
			poser._hang("upperarm_" + side, "lowerarm_" + side)
			poser._hang("lowerarm_" + side, "hand_" + side)
	return poser

## Index of a bone by name, or -1.
func bone_index(bone_name: String) -> int:
	return bone_names.find(bone_name)

## Every bone below `bone` (children, grandchildren...).
func descendants(bone: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	for index in range(parents.size()):
		var parent := parents[index]
		while parent >= 0:
			if parent == bone:
				result.append(index)
				break
			parent = parents[parent]
	return result

## Local bone rotations (Skeleton3D pose rotations) for world deltas.
## `deltas` maps bone index -> Quaternion world-space delta.
func locals_from_deltas(deltas: Dictionary) -> Array[Quaternion]:
	var effective: Array[Quaternion] = []
	var world: Array[Quaternion] = []
	effective.resize(bone_names.size())
	world.resize(bone_names.size())
	var locals: Array[Quaternion] = []
	locals.resize(bone_names.size())
	for bone in range(bone_names.size()):
		var parent := parents[bone]
		var delta: Quaternion = deltas.get(bone, effective[parent] if parent >= 0 else Quaternion.IDENTITY)
		effective[bone] = delta
		world[bone] = (delta * reference_world[bone]).normalized()
		locals[bone] = (world[parent].inverse() * world[bone]).normalized() if parent >= 0 else world[bone]
	return locals

## World rotations after applying `deltas` (same inheritance as locals_from_deltas).
func world_from_deltas(deltas: Dictionary) -> Array[Quaternion]:
	var locals := locals_from_deltas(deltas)
	var world: Array[Quaternion] = []
	world.resize(locals.size())
	for bone in range(locals.size()):
		var parent := parents[bone]
		world[bone] = (world[parent] * locals[bone]).normalized() if parent >= 0 else locals[bone]
	return world

## Deltas from a pose written in character-space Euler degrees:
## {"thigh_r": [x, y, z], ...}. Unknown bone names are reported in `errors`.
func deltas_from_euler(pose: Dictionary, errors: Array[String] = []) -> Dictionary:
	var deltas: Dictionary = {}
	for bone_name: Variant in pose:
		var bone := bone_index(String(bone_name))
		var angles: Variant = pose[bone_name]
		if bone < 0 or not angles is Array or (angles as Array).size() != 3:
			errors.append("pose bone '%s' unknown or not [x, y, z]" % bone_name)
			continue
		var radians := Vector3(deg_to_rad(float(angles[0])), deg_to_rad(float(angles[1])), deg_to_rad(float(angles[2])))
		deltas[bone] = Basis.from_euler(radians).get_rotation_quaternion()
	return deltas

func _hang(upper: String, lower: String) -> void:
	var a := bone_index(upper)
	var b := bone_index(lower)
	if a < 0 or b < 0:
		return
	var direction := (reference_positions[b] - reference_positions[a]).normalized()
	var target := Vector3(signf(reference_positions[a].x) * 0.12, -1.0, 0.0).normalized()
	var turn := Quaternion(direction, target)
	var pivot := reference_positions[a]
	for bone: int in [a] + Array(descendants(a)):
		reference_world[bone] = (turn * reference_world[bone]).normalized()
		reference_positions[bone] = pivot + turn * (reference_positions[bone] - pivot)
