extends Skeleton2D

@export var near_color: Color = Color(0.95, 0.95, 1.0)
@export var far_color: Color = Color(0.55, 0.55, 0.62)
@export var joint_color: Color = Color(1.0, 0.35, 0.25)
@export var bone_width: float = 4.0
@export var joint_radius: float = 5.0

# Rotation (degrees) applied on top of the neutral rest pose defined in
# character_visual.tscn, so the rig reads as a 3/4-turned idle stance
# instead of a flat front-facing silhouette. Front/back = near/far side
# relative to the character facing +X.
const IDLE_POSE_DEGREES := {
	"Hips/LegBack": 10.0,
	"Hips/LegFront": -22.0,
	"Hips/Torso/ArmBack_Upper": 6.0,
	"Hips/Torso/ArmBack_Upper/ArmBack_Fore": 6.0,
	"Hips/Torso/ArmFront_Upper": -20.0,
	"Hips/Torso/ArmFront_Upper/ArmFront_Fore": -35.0,
}

func _ready() -> void:
	apply_pose(IDLE_POSE_DEGREES)

func apply_pose(pose_degrees: Dictionary) -> void:
	for bone_path in pose_degrees:
		var bone := get_node(NodePath(bone_path)) as Bone2D
		bone.rotation = deg_to_rad(pose_degrees[bone_path])

func _process(_delta: float) -> void:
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
