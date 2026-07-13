extends Skeleton2D

@export var bone_color: Color = Color(0.95, 0.95, 1.0)
@export var joint_color: Color = Color(1.0, 0.35, 0.25)
@export var bone_width: float = 4.0
@export var joint_radius: float = 5.0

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
			draw_line(origin, to_local(child.global_position), bone_color, bone_width, true)
			_draw_bone(child)
