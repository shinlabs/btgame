class_name PrototypeCharacterRig
extends Skeleton2D

## Procedural pose controller for the prototype character.
## It owns animation only. Rendering lives in prototype_character_renderer.gd,
## so future cut-out sprites can reuse these bones or replace the rig entirely.

@export var transition_speed: float = 14.0
@export var animation_speed: float = 1.0

const BONE_PATHS := [
	"Hips/LegBackUpper",
	"Hips/LegBackUpper/LegBackLower",
	"Hips/LegBackUpper/LegBackLower/FootBack",
	"Hips/LegFrontUpper",
	"Hips/LegFrontUpper/LegFrontLower",
	"Hips/LegFrontUpper/LegFrontLower/FootFront",
	"Hips/Spine",
	"Hips/Spine/Head",
	"Hips/Spine/ArmBackUpper",
	"Hips/Spine/ArmBackUpper/ArmBackFore",
	"Hips/Spine/ArmBackUpper/ArmBackFore/HandBack",
	"Hips/Spine/ArmFrontUpper",
	"Hips/Spine/ArmFrontUpper/ArmFrontFore",
	"Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront",
]

const IDLE_POSE := {
	"Hips/LegBackUpper": 7.0,
	"Hips/LegBackUpper/LegBackLower": -4.0,
	"Hips/LegBackUpper/LegBackLower/FootBack": -3.0,
	"Hips/LegFrontUpper": -10.0,
	"Hips/LegFrontUpper/LegFrontLower": 7.0,
	"Hips/LegFrontUpper/LegFrontLower/FootFront": 3.0,
	"Hips/Spine": -2.0,
	"Hips/Spine/Head": 2.0,
	"Hips/Spine/ArmBackUpper": -8.0,
	"Hips/Spine/ArmBackUpper/ArmBackFore": 9.0,
	"Hips/Spine/ArmBackUpper/ArmBackFore/HandBack": 0.0,
	"Hips/Spine/ArmFrontUpper": 13.0,
	"Hips/Spine/ArmFrontUpper/ArmFrontFore": -12.0,
	"Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront": 0.0,
}

const JUMP_POSE := {
	"Hips/LegBackUpper": 24.0,
	"Hips/LegBackUpper/LegBackLower": -38.0,
	"Hips/LegBackUpper/LegBackLower/FootBack": 12.0,
	"Hips/LegFrontUpper": -38.0,
	"Hips/LegFrontUpper/LegFrontLower": 52.0,
	"Hips/LegFrontUpper/LegFrontLower/FootFront": -10.0,
	"Hips/Spine": -10.0,
	"Hips/Spine/Head": 8.0,
	"Hips/Spine/ArmBackUpper": 38.0,
	"Hips/Spine/ArmBackUpper/ArmBackFore": -18.0,
	"Hips/Spine/ArmFrontUpper": -48.0,
	"Hips/Spine/ArmFrontUpper/ArmFrontFore": 18.0,
}

const FALL_POSE := {
	"Hips/LegBackUpper": 28.0,
	"Hips/LegBackUpper/LegBackLower": -48.0,
	"Hips/LegBackUpper/LegBackLower/FootBack": 16.0,
	"Hips/LegFrontUpper": -24.0,
	"Hips/LegFrontUpper/LegFrontLower": 38.0,
	"Hips/LegFrontUpper/LegFrontLower/FootFront": -8.0,
	"Hips/Spine": 5.0,
	"Hips/Spine/Head": -6.0,
	"Hips/Spine/ArmBackUpper": 72.0,
	"Hips/Spine/ArmBackUpper/ArmBackFore": -25.0,
	"Hips/Spine/ArmFrontUpper": -70.0,
	"Hips/Spine/ArmFrontUpper/ArmFrontFore": 20.0,
}

const DODGE_POSE := {
	"Hips/LegBackUpper": 54.0,
	"Hips/LegBackUpper/LegBackLower": -68.0,
	"Hips/LegFrontUpper": -58.0,
	"Hips/LegFrontUpper/LegFrontLower": 78.0,
	"Hips/Spine": -48.0,
	"Hips/Spine/Head": 38.0,
	"Hips/Spine/ArmBackUpper": 54.0,
	"Hips/Spine/ArmBackUpper/ArmBackFore": 12.0,
	"Hips/Spine/ArmFrontUpper": 68.0,
	"Hips/Spine/ArmFrontUpper/ArmFrontFore": -18.0,
}

const AIM_POSE := {
	"Hips/LegBackUpper": 16.0,
	"Hips/LegBackUpper/LegBackLower": -12.0,
	"Hips/LegFrontUpper": -24.0,
	"Hips/LegFrontUpper/LegFrontLower": 20.0,
	"Hips/Spine": -8.0,
	"Hips/Spine/Head": 7.0,
	"Hips/Spine/ArmBackUpper": -86.0,
	"Hips/Spine/ArmBackUpper/ArmBackFore": 126.0,
	"Hips/Spine/ArmFrontUpper": -91.0,
	"Hips/Spine/ArmFrontUpper/ArmFrontFore": 2.0,
}

const BULLET_TIME_POSE := {
	"Hips/LegBackUpper": 34.0,
	"Hips/LegBackUpper/LegBackLower": -42.0,
	"Hips/LegBackUpper/LegBackLower/FootBack": 14.0,
	"Hips/LegFrontUpper": -42.0,
	"Hips/LegFrontUpper/LegFrontLower": 56.0,
	"Hips/LegFrontUpper/LegFrontLower/FootFront": -12.0,
	"Hips/Spine": -18.0,
	"Hips/Spine/Head": 14.0,
	"Hips/Spine/ArmBackUpper": 30.0,
	"Hips/Spine/ArmBackUpper/ArmBackFore": -28.0,
	"Hips/Spine/ArmFrontUpper": -62.0,
	"Hips/Spine/ArmFrontUpper/ArmFrontFore": 22.0,
}

const ATTACK_WINDUP := {
	"Hips/LegBackUpper": 20.0,
	"Hips/LegFrontUpper": -26.0,
	"Hips/LegFrontUpper/LegFrontLower": 20.0,
	"Hips/Spine": 20.0,
	"Hips/Spine/Head": -13.0,
	"Hips/Spine/ArmFrontUpper": 78.0,
	"Hips/Spine/ArmFrontUpper/ArmFrontFore": 34.0,
	"Hips/Spine/ArmBackUpper": 42.0,
	"Hips/Spine/ArmBackUpper/ArmBackFore": -18.0,
}

const ATTACK_STRIKE := {
	"Hips/LegBackUpper": 12.0,
	"Hips/LegFrontUpper": -34.0,
	"Hips/LegFrontUpper/LegFrontLower": 26.0,
	"Hips/Spine": -32.0,
	"Hips/Spine/Head": 24.0,
	"Hips/Spine/ArmFrontUpper": -88.0,
	"Hips/Spine/ArmFrontUpper/ArmFrontFore": -4.0,
	"Hips/Spine/ArmBackUpper": -52.0,
	"Hips/Spine/ArmBackUpper/ArmBackFore": 18.0,
}

var _bones: Dictionary = {}
var _animation: String = "idle"
var _animation_time: float = 0.0
var _hips: Bone2D
var _base_hips_y: float


func _ready() -> void:
	_hips = get_node("Hips") as Bone2D
	_base_hips_y = _hips.position.y
	for path in BONE_PATHS:
		_bones[path] = get_node(NodePath(path)) as Bone2D
	_apply_pose_immediately(IDLE_POSE)


func play(anim_name: String, restart: bool = false) -> void:
	if anim_name == _animation and not restart:
		return
	_animation = anim_name
	_animation_time = 0.0


func current_animation() -> String:
	return _animation


func set_animation_speed(speed: float) -> void:
	animation_speed = maxf(speed, 0.0)


func get_attachment(attachment_name: StringName) -> Node2D:
	match attachment_name:
		&"weapon_hand":
			return _bones["Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront"]
		&"off_hand":
			return _bones["Hips/Spine/ArmBackUpper/ArmBackFore/HandBack"]
		&"head":
			return _bones["Hips/Spine/Head"]
		&"hips":
			return _hips
	return null


func _process(delta: float) -> void:
	_animation_time += delta * animation_speed
	var pose := _target_pose()
	var weight := 1.0 - exp(-transition_speed * delta)
	for path in BONE_PATHS:
		var bone: Bone2D = _bones[path]
		var target_degrees: float = pose.get(path, IDLE_POSE.get(path, 0.0))
		bone.rotation = lerp_angle(bone.rotation, deg_to_rad(target_degrees), weight)

	var hips_offset := _target_hips_offset()
	_hips.position.y = lerpf(_hips.position.y, _base_hips_y + hips_offset, weight)


func _target_pose() -> Dictionary:
	match _animation:
		"walk":
			return _walk_pose()
		"jump":
			return JUMP_POSE
		"fall":
			return FALL_POSE
		"attack":
			return _attack_pose()
		"dodge":
			return DODGE_POSE
		"aim":
			return AIM_POSE
		"bullet_time":
			return BULLET_TIME_POSE
		_:
			return _idle_pose()


func _idle_pose() -> Dictionary:
	var pose := IDLE_POSE.duplicate()
	var breath := sin(_animation_time * TAU * 0.7)
	pose["Hips/Spine"] += breath * 1.5
	pose["Hips/Spine/ArmFrontUpper"] += breath * 1.2
	pose["Hips/Spine/Head"] -= breath * 0.7
	return pose


func _walk_pose() -> Dictionary:
	var pose := IDLE_POSE.duplicate()
	var phase := _animation_time * TAU * 1.65
	var swing := sin(phase)
	var opposite := -swing
	pose["Hips/LegFrontUpper"] = -swing * 34.0
	pose["Hips/LegBackUpper"] = swing * 34.0
	pose["Hips/LegFrontUpper/LegFrontLower"] = maxf(0.0, swing) * 42.0
	pose["Hips/LegBackUpper/LegBackLower"] = maxf(0.0, opposite) * 42.0
	pose["Hips/Spine/ArmFrontUpper"] = swing * 25.0
	pose["Hips/Spine/ArmBackUpper"] = opposite * 25.0
	pose["Hips/Spine"] = sin(phase * 2.0) * 2.5
	return pose


func _attack_pose() -> Dictionary:
	var cycle := fmod(_animation_time, 0.9) / 0.9
	if cycle < 0.28:
		return _blend_poses(IDLE_POSE, ATTACK_WINDUP, _ease(cycle / 0.28))
	if cycle < 0.48:
		return _blend_poses(ATTACK_WINDUP, ATTACK_STRIKE, _ease((cycle - 0.28) / 0.20))
	return _blend_poses(ATTACK_STRIKE, IDLE_POSE, _ease((cycle - 0.48) / 0.52))


func _target_hips_offset() -> float:
	match _animation:
		"idle":
			return sin(_animation_time * TAU * 0.7) * 0.8
		"walk":
			return absf(sin(_animation_time * TAU * 1.65)) * -2.5
		"dodge":
			return 13.0
		"attack":
			return 4.0
		"bullet_time":
			return -2.0 + sin(_animation_time * 1.5) * 1.5
	return 0.0


func _blend_poses(from: Dictionary, to: Dictionary, weight: float) -> Dictionary:
	var result := {}
	for path in BONE_PATHS:
		result[path] = lerpf(from.get(path, IDLE_POSE.get(path, 0.0)), to.get(path, IDLE_POSE.get(path, 0.0)), weight)
	return result


func _ease(value: float) -> float:
	var clamped := clampf(value, 0.0, 1.0)
	return clamped * clamped * (3.0 - 2.0 * clamped)


func _apply_pose_immediately(pose: Dictionary) -> void:
	for path in BONE_PATHS:
		var bone: Bone2D = _bones[path]
		bone.rotation = deg_to_rad(pose.get(path, 0.0))
