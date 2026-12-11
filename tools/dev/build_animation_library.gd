extends SceneTree
## Bakes every footballer animation into one Godot AnimationLibrary:
## - the motion-capture clips of the web game (Quaternius Universal Animation
##   Library, CC0), retargeted onto the Universal Base Characters skeleton;
## - the football moves authored as key poses in src/godot/data/animations.json.
##
## Usage (from the project folder):
##   "<Godot console exe>" --headless --path . -s res://tools/dev/build_animation_library.gd
## Run it again after editing animations.json.

const BODY_SCENE: String = "res://assets/characters/quaternius/body/Superhero_Male_FullBody.gltf"
const MOCAP_JSON: String = "res://assets/characters/animations/mocap_ual.json"
const POSES_JSON: String = "res://src/godot/data/animations.json"
const OUTPUT: String = "res://assets/characters/animations/football_library.res"
const TRACK_PREFIX: String = "Armature/Skeleton3D:"
const SAMPLE_FPS: float = 30.0
## Motion-capture bone -> body bone. "_L"/"_R" are swapped automatically when
## the capture's left side is the body's right side.
const MOCAP_MAP: Dictionary = {
	"hips": "pelvis", "spine_001": "spine_01", "spine_002": "spine_02", "spine_003": "spine_03",
	"neck": "neck_01", "head": "Head",
	"shoulder_L": "clavicle_l", "upper_arm_L": "upperarm_l", "forearm_L": "lowerarm_l", "hand_L": "hand_l",
	"shoulder_R": "clavicle_r", "upper_arm_R": "upperarm_r", "forearm_R": "lowerarm_r", "hand_R": "hand_r",
	"thigh_L": "thigh_l", "shin_L": "calf_l", "foot_L": "foot_l", "toe_L": "ball_l",
	"thigh_R": "thigh_r", "shin_R": "calf_r", "foot_R": "foot_r", "toe_R": "ball_r"
}
## Mocap clip name -> library name.
const MOCAP_NAMES: Dictionary = {
	"Idle_Loop": "idle", "Walk_Loop": "walk", "Jog_Fwd_Loop": "jog", "Sprint_Loop": "sprint",
	"Dance_Loop": "dance", "Hit_Chest": "hit_chest", "Jump_Start": "jump_start", "Jump_Land": "jump_land",
	"Roll": "roll", "Crouch_Idle_Loop": "crouch_idle"
}
const LOOPING: Array[String] = ["idle", "walk", "jog", "sprint", "dance", "crouch_idle"]

var _errors: Array[String] = []

func _initialize() -> void:
	var body: Node = (load(BODY_SCENE) as PackedScene).instantiate()
	var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var poser := SkeletonPoser.from_skeleton(skeleton)
	var tracked := _tracked_bones(poser)
	var library := AnimationLibrary.new()
	var mocap: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MOCAP_JSON))
	_add_mocap_clips(library, poser, tracked, mocap)
	var poses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(POSES_JSON))
	_add_authored_clips(library, poser, tracked, poses)
	body.free()
	if not _errors.is_empty():
		for message: String in _errors:
			printerr("ERROR: ", message)
		quit(1)
		return
	var result := ResourceSaver.save(library, OUTPUT)
	print("Saved %d animations to %s (%s)" % [library.get_animation_list().size(), OUTPUT, error_string(result)])
	for name: StringName in library.get_animation_list():
		var animation := library.get_animation(name)
		print("  %-18s %.2fs tracks=%d%s" % [name, animation.length, animation.get_track_count(),
			"  ground_speed=%.3f heights/s" % float(animation.get_meta("ground_speed", 0.0)) if animation.has_meta("ground_speed") else ""])
	quit(0 if result == OK else 1)

## Body bones that get a track: everything except the fingers.
func _tracked_bones(poser: SkeletonPoser) -> PackedInt32Array:
	var result := PackedInt32Array()
	for bone in range(poser.bone_names.size()):
		var name := poser.bone_names[bone]
		if name.contains("index") or name.contains("middle") or name.contains("pinky") or name.contains("ring_") or name.contains("thumb") or name.contains("leaf"):
			continue
		result.append(bone)
	return result

# --- Motion capture ---------------------------------------------------------

func _add_mocap_clips(library: AnimationLibrary, poser: SkeletonPoser, tracked: PackedInt32Array, mocap: Dictionary) -> void:
	var bones: Array = mocap["bones"]
	var clips: Array = mocap["clips"]
	var neutral_clip: Dictionary = {}
	for clip: Dictionary in clips:
		if clip["name"] == "Idle_Loop":
			neutral_clip = clip
	var neutral := _source_globals(bones, neutral_clip, 0.0)
	var source_index := func(name: String) -> int:
		for index in range(bones.size()):
			if bones[index]["n"] == name:
				return index
		return -1
	# Facing: the body faces +Z (toes ahead of ankles). Turn the capture to match.
	var toe: Vector3 = neutral[source_index.call("toe_L")].origin
	var foot: Vector3 = neutral[source_index.call("foot_L")].origin
	var facing := Quaternion.IDENTITY if toe.z > foot.z else Quaternion(Vector3.UP, PI)
	var thigh_x: float = (facing * neutral[source_index.call("thigh_L")].origin).x
	var swap_sides := signf(thigh_x) != signf(poser.reference_positions[poser.bone_index("thigh_l")].x)
	var pairs: Dictionary = {}
	for source_name: String in MOCAP_MAP:
		var target_name := String(MOCAP_MAP[source_name])
		if swap_sides:
			target_name = target_name.replace("_l", "_TMP").replace("_r", "_l").replace("_TMP", "_r")
		var s: int = source_index.call(source_name)
		var t := poser.bone_index(target_name)
		if s < 0 or t < 0:
			_errors.append("mocap map %s -> %s missing" % [source_name, target_name])
			continue
		pairs[s] = t
	var hips := int(source_index.call("hips"))
	var hips_height: float = neutral[hips].origin.y
	var pelvis := poser.bone_index("pelvis")
	var body_height := float(mocap.get("height", 1.8))
	for clip: Dictionary in clips:
		var name := String(MOCAP_NAMES.get(clip["name"], clip["name"]))
		var duration := float(clip["duration"])
		var animation := _new_animation(poser, tracked, duration, name in LOOPING)
		var frames := maxi(2, ceili(duration * SAMPLE_FPS) + 1)
		var foot_min := INF
		var foot_max := -INF
		for frame in range(frames):
			var time := duration * float(frame) / float(frames - 1)
			var globals := _source_globals(bones, clip, time)
			var deltas: Dictionary = {}
			for s: int in pairs:
				var delta: Quaternion = globals[s].basis.get_rotation_quaternion() * neutral[s].basis.get_rotation_quaternion().inverse()
				deltas[pairs[s]] = (facing * delta * facing.inverse()).normalized()
			var locals := poser.locals_from_deltas(deltas)
			_insert_rotations(animation, poser, tracked, locals, time)
			var ratio: float = globals[hips].origin.y / hips_height
			var lift := Vector3(0.0, poser.reference_positions[pelvis].y * (ratio - 1.0), 0.0)
			animation.position_track_insert_key(animation.find_track(NodePath(TRACK_PREFIX + "pelvis"), Animation.TYPE_POSITION_3D), time, _pelvis_local(poser, pelvis, lift))
			var foot_z: float = (facing * (globals[source_index.call("foot_L")].origin - globals[hips].origin)).z
			foot_min = minf(foot_min, foot_z)
			foot_max = maxf(foot_max, foot_z)
		if name in ["walk", "jog", "sprint"]:
			# One cycle is two steps; each step carries the body about as far as a foot sweeps.
			animation.set_meta("ground_speed", 2.0 * (foot_max - foot_min) / body_height / duration)
		library.add_animation(name, animation)

## Global transforms of every capture bone at `time`.
func _source_globals(bones: Array, clip: Dictionary, time: float) -> Array[Transform3D]:
	var locals: Array[Transform3D] = []
	for bone: Dictionary in bones:
		var t: Array = bone["t"]
		var r: Array = bone["r"]
		var s: Array = bone["s"]
		locals.append(Transform3D(Basis(Quaternion(r[0], r[1], r[2], r[3])).scaled(Vector3(s[0], s[1], s[2])), Vector3(t[0], t[1], t[2])))
	for track: Dictionary in clip.get("tracks", []):
		var bone := int(track["bone"])
		var value: Variant = _sample(track, time)
		if track["path"] == "q":
			var scale := locals[bone].basis.get_scale()
			locals[bone].basis = Basis(value as Quaternion).scaled(scale)
		else:
			locals[bone].origin = value as Vector3
	var globals: Array[Transform3D] = []
	globals.resize(bones.size())
	for index in range(bones.size()):
		var parent := int(bones[index]["p"])
		globals[index] = globals[parent] * locals[index] if parent >= 0 else locals[index]
	return globals

func _sample(track: Dictionary, time: float) -> Variant:
	var times: Array = track["times"]
	var values: Array = track["values"]
	var width := 4 if track["path"] == "q" else 3
	var index := 0
	while index < times.size() - 1 and float(times[index + 1]) <= time:
		index += 1
	var next := mini(index + 1, times.size() - 1)
	var span := float(times[next]) - float(times[index])
	var weight := clampf((time - float(times[index])) / span, 0.0, 1.0) if span > 0.0 else 0.0
	if width == 4:
		var a := Quaternion(values[index * 4], values[index * 4 + 1], values[index * 4 + 2], values[index * 4 + 3]).normalized()
		var b := Quaternion(values[next * 4], values[next * 4 + 1], values[next * 4 + 2], values[next * 4 + 3]).normalized()
		return a.slerp(b, weight)
	var p := Vector3(values[index * 3], values[index * 3 + 1], values[index * 3 + 2])
	var q := Vector3(values[next * 3], values[next * 3 + 1], values[next * 3 + 2])
	return p.lerp(q, weight)

# --- Authored football moves ------------------------------------------------

func _add_authored_clips(library: AnimationLibrary, poser: SkeletonPoser, tracked: PackedInt32Array, data: Dictionary) -> void:
	var poses: Dictionary = data.get("poses", {})
	var pelvis := poser.bone_index("pelvis")
	for clip: Dictionary in data.get("clips", []):
		var name := String(clip.get("name", ""))
		var duration := float(clip.get("duration", 1.0))
		var animation := _new_animation(poser, tracked, duration, bool(clip.get("loop", false)))
		for key: Dictionary in clip.get("keys", []):
			var time := clampf(float(key.get("t", 0.0)), 0.0, duration)
			var pose_name := String(key.get("pose", ""))
			if not poses.has(pose_name):
				_errors.append("clip '%s': unknown pose '%s'" % [name, pose_name])
				continue
			var pose: Dictionary = poses[pose_name]
			var deltas := poser.deltas_from_euler(pose.get("bones", {}), _errors)
			_insert_rotations(animation, poser, tracked, poser.locals_from_deltas(deltas), time)
			var offset: Array = pose.get("pelvis", [0.0, 0.0, 0.0])
			var shift := Vector3(float(offset[0]), float(offset[1]), float(offset[2]))
			animation.position_track_insert_key(animation.find_track(NodePath(TRACK_PREFIX + "pelvis"), Animation.TYPE_POSITION_3D), time, _pelvis_local(poser, pelvis, shift))
		if animation.track_get_key_count(0) == 0:
			_errors.append("clip '%s' has no keys" % name)
		if clip.has("contact"):
			# Fraction of the clip at which the ball is touched (MangaRig.contact_fraction).
			animation.set_meta("contact", clampf(float(clip["contact"]) / duration, 0.0, 1.0))
		library.add_animation(name, animation)

# --- Shared -----------------------------------------------------------------

## Pelvis local position for a character-space `shift` from its rest place.
## The root bone is rotated (Z-up export), so the shift is turned into its space.
func _pelvis_local(poser: SkeletonPoser, pelvis: int, shift: Vector3) -> Vector3:
	var parent := poser.parents[pelvis]
	var parent_rotation := poser.reference_world[parent] if parent >= 0 else Quaternion.IDENTITY
	return poser.rest_local_positions[pelvis] + parent_rotation.inverse() * shift

func _new_animation(poser: SkeletonPoser, tracked: PackedInt32Array, duration: float, looping: bool) -> Animation:
	var animation := Animation.new()
	animation.length = duration
	animation.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE
	for bone: int in tracked:
		var track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, NodePath(TRACK_PREFIX + poser.bone_names[bone]))
		animation.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC if not looping else Animation.INTERPOLATION_LINEAR)
	var position := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(position, NodePath(TRACK_PREFIX + "pelvis"))
	animation.track_set_interpolation_type(position, Animation.INTERPOLATION_CUBIC if not looping else Animation.INTERPOLATION_LINEAR)
	return animation

func _insert_rotations(animation: Animation, poser: SkeletonPoser, tracked: PackedInt32Array, locals: Array[Quaternion], time: float) -> void:
	for index in range(tracked.size()):
		animation.rotation_track_insert_key(index, time, locals[tracked[index]])
