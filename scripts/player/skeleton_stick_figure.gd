extends Skeleton2D

@export var near_color: Color = Color(0.95, 0.95, 1.0)
@export var far_color: Color = Color(0.55, 0.55, 0.62)
@export var joint_color: Color = Color(1.0, 0.35, 0.25)
@export var bone_width: float = 4.0
@export var joint_radius: float = 5.0

@export var walk_cycles_per_second: float = 1.6
@export var leg_swing_degrees: float = 25.0
@export var arm_swing_degrees: float = 15.0

# Rotation (degrees) applied on top of the neutral rest pose defined in
# character_visual.tscn, so the rig reads as a 3/4-turned stance instead
# of a flat front-facing silhouette. Front/back = near/far side relative
# to the character facing +X.
const IDLE_POSE_DEGREES := {
	"Hips/LegBack": 10.0,
	"Hips/LegFront": -22.0,
	"Hips/Torso/ArmBack_Upper": 6.0,
	"Hips/Torso/ArmBack_Upper/ArmBack_Fore": 6.0,
	"Hips/Torso/ArmFront_Upper": -20.0,
	"Hips/Torso/ArmFront_Upper/ArmFront_Fore": -35.0,
}

# Elbow bend held fixed while walking; the shoulders swing procedurally.
const WALK_FOREARM_DEGREES := {
	"Hips/Torso/ArmBack_Upper/ArmBack_Fore": 10.0,
	"Hips/Torso/ArmFront_Upper/ArmFront_Fore": -20.0,
}

var _leg_back: Bone2D
var _leg_front: Bone2D
var _arm_back_upper: Bone2D
var _arm_front_upper: Bone2D

var _animation: String = "idle"
var _walk_time: float = 0.0

func _ready() -> void:
	_leg_back = get_node("Hips/LegBack")
	_leg_front = get_node("Hips/LegFront")
	_arm_back_upper = get_node("Hips/Torso/ArmBack_Upper")
	_arm_front_upper = get_node("Hips/Torso/ArmFront_Upper")
	play("idle")

func play(anim_name: String) -> void:
	_animation = anim_name
	_walk_time = 0.0
	if anim_name == "walk":
		apply_pose(WALK_FOREARM_DEGREES)
	else:
		apply_pose(IDLE_POSE_DEGREES)

func apply_pose(pose_degrees: Dictionary) -> void:
	for bone_path in pose_degrees:
		var bone := get_node(NodePath(bone_path)) as Bone2D
		bone.rotation = deg_to_rad(pose_degrees[bone_path])

func _process(delta: float) -> void:
	if _animation == "walk":
		_walk_time += delta
		var swing := sin(_walk_time * walk_cycles_per_second * TAU)
		_leg_front.rotation = deg_to_rad(-swing * leg_swing_degrees)
		_leg_back.rotation = deg_to_rad(swing * leg_swing_degrees)
		_arm_front_upper.rotation = deg_to_rad(swing * arm_swing_degrees)
		_arm_back_upper.rotation = deg_to_rad(-swing * arm_swing_degrees)
	queue_redraw()

func _draw() -> void:
	for child in get_children():
		if child is Bone2D:
			_draw_bone(child)

func _draw_bone(bone: Bone2D) -> void:
	var origin := to_local(bone.global_position)
	draw_circle(origin, joint_radius, joint_color)
	for child in bone.get_children():
		if child is Bone2D:
			var color := far_color if "Back" in bone.name or "Back" in child.name else near_color
			draw_line(origin, to_local(child.global_position), color, bone_width, true)
			_draw_bone(child)
