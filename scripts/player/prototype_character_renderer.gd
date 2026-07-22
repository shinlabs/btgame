class_name PrototypeCharacterRenderer
extends Node2D

## Body-only renderer for the prototype rig.
## The intentionally plain design keeps animation silhouettes readable and can
## later be replaced by cut-out sprites without changing gameplay or poses.

@export_node_path("Skeleton2D") var skeleton_path: NodePath = NodePath("../Rig")
@export var body_color: Color = Color("e8dec9")
@export var rear_limb_color: Color = Color("aab5bf")
@export var outline_color: Color = Color("18212c")
@export var show_joint_guides: bool = false

var _skeleton: Skeleton2D


func _ready() -> void:
	_skeleton = get_node(skeleton_path) as Skeleton2D
	queue_redraw()


func set_animation(_anim_name: String) -> void:
	# Kept as part of the renderer contract. The body-only renderer has no
	# state-specific accessories; every visual change comes from the bones.
	pass


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_skeleton):
		return

	# Far-side limbs remain visible through a single alternate body tone.
	_draw_leg("Back", rear_limb_color)
	_draw_arm("Back", rear_limb_color)

	_draw_body()
	_draw_head()

	_draw_leg("Front", body_color)
	_draw_arm("Front", body_color)

	if show_joint_guides:
		_draw_joint_guides()


func _draw_leg(side: String, color: Color) -> void:
	var upper_path := "Hips/Leg%sUpper" % side
	var lower_path := "%s/Leg%sLower" % [upper_path, side]
	var foot_path := "%s/Foot%s" % [lower_path, side]
	var hip := _point(upper_path)
	var knee := _point(lower_path)
	var ankle := _point(foot_path)
	var toe := _point("%s/End" % foot_path)

	_draw_capsule(hip, knee, 6.7, color)
	_draw_capsule(knee, ankle, 5.8, color)
	_draw_foot(ankle, toe, color)


func _draw_arm(side: String, color: Color) -> void:
	var upper_path := "Hips/Spine/Arm%sUpper" % side
	var fore_path := "%s/Arm%sFore" % [upper_path, side]
	var hand_path := "%s/Hand%s" % [fore_path, side]
	var shoulder := _point(upper_path)
	var elbow := _point(fore_path)
	var wrist := _point(hand_path)
	var fingers := _point("%s/End" % hand_path)

	_draw_capsule(shoulder, elbow, 5.8, color)
	_draw_capsule(elbow, wrist, 5.0, color)
	_draw_capsule(wrist, fingers, 5.4, color)


func _draw_body() -> void:
	var hips := _point("Hips")
	var chest := _point("Hips/Spine")
	var axis := (chest - hips).normalized()
	var sideways := Vector2(-axis.y, axis.x)
	var waist := hips + axis * 1.0
	var shoulders := chest - axis * 1.0

	var torso := PackedVector2Array([
		waist - sideways * 5.2,
		shoulders - sideways * 6.8,
		shoulders + sideways * 6.8,
		waist + sideways * 5.8,
	])
	_draw_filled_outline(torso, body_color)
	_draw_capsule(hips - axis * 2.0, hips + axis * 3.5, 11.5, body_color)

	var neck := _point("Hips/Spine/Head")
	_draw_capsule(chest + axis * 0.5, neck - axis * 0.5, 5.8, body_color)


func _draw_head() -> void:
	var neck := _point("Hips/Spine/Head")
	var head_end := _point("Hips/Spine/Head/End")
	var axis := (head_end - neck).normalized()
	var center := neck.lerp(head_end, 0.62)

	_draw_capsule(center - axis * 2.7, center + axis * 2.7, 12.8, body_color)


func _draw_foot(ankle: Vector2, toe: Vector2, color: Color) -> void:
	var direction := (toe - ankle).normalized()
	var down := Vector2(-direction.y, direction.x)
	var heel := ankle - direction * 0.8 + down * 0.7
	var tip := toe + direction * 1.2 + down * 0.7
	_draw_capsule(heel, tip, 5.4, color)


func _draw_capsule(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var outline_width := width + 1.8
	draw_line(from, to, outline_color, outline_width, true)
	draw_circle(from, outline_width * 0.5, outline_color)
	draw_circle(to, outline_width * 0.5, outline_color)
	draw_line(from, to, color, width, true)
	draw_circle(from, width * 0.5, color)
	draw_circle(to, width * 0.5, color)


func _draw_filled_outline(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(points, outline_color)
	var center := Vector2.ZERO
	for point in points:
		center += point
	center /= points.size()
	var inset := PackedVector2Array()
	for point in points:
		inset.append(center.lerp(point, 0.88))
	draw_colored_polygon(inset, color)


func _draw_joint_guides() -> void:
	var paths := [
		"Hips", "Hips/Spine", "Hips/Spine/Head",
		"Hips/LegBackUpper/LegBackLower", "Hips/LegFrontUpper/LegFrontLower",
		"Hips/Spine/ArmBackUpper/ArmBackFore", "Hips/Spine/ArmFrontUpper/ArmFrontFore",
	]
	for path in paths:
		draw_circle(_point(path), 2.0, Color("5fc9dd"))


func _point(path: String) -> Vector2:
	var bone := _skeleton.get_node(NodePath(path)) as Node2D
	return to_local(bone.global_position)
