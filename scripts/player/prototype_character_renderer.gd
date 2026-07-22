class_name PrototypeCharacterRenderer
extends Node2D

## Polished vector-like renderer for the prototype rig.
## Delete or replace this node when real cut-out sprites are ready; neither
## gameplay nor the pose controller depends on it.

@export_node_path("Skeleton2D") var skeleton_path: NodePath = NodePath("../Rig")
@export var shell_color: Color = Color("e7dcc5")
@export var shell_shadow: Color = Color("9ba8b5")
@export var undersuit_color: Color = Color("202a3a")
@export var outline_color: Color = Color("121823")
@export var accent_color: Color = Color("e36b45")
@export var eye_color: Color = Color("79d5e7")
@export var show_joint_guides: bool = false

var _skeleton: Skeleton2D
var _animation: String = "idle"
var _pulse: float = 0.0


func _ready() -> void:
	_skeleton = get_node(skeleton_path) as Skeleton2D
	queue_redraw()


func set_animation(anim_name: String) -> void:
	_animation = anim_name


func _process(delta: float) -> void:
	_pulse += delta
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_skeleton):
		return

	if _animation == "bullet_time":
		_draw_bullet_time_aura()

	# Far-side limbs first.
	_draw_leg("Back", shell_shadow, undersuit_color.darkened(0.18))
	_draw_arm("Back", shell_shadow, undersuit_color.darkened(0.18))

	_draw_torso()
	_draw_head()
	_draw_sash()
	_draw_prototype_equipment()

	# Near-side limbs stay readable over the body.
	_draw_leg("Front", shell_color, undersuit_color)
	_draw_arm("Front", shell_color, undersuit_color)

	if show_joint_guides:
		_draw_joint_guides()


func _draw_leg(side: String, armor: Color, joint: Color) -> void:
	var upper_path := "Hips/Leg%sUpper" % side
	var lower_path := "%s/Leg%sLower" % [upper_path, side]
	var foot_path := "%s/Foot%s" % [lower_path, side]
	var end_path := "%s/End" % foot_path
	var hip := _point(upper_path)
	var knee := _point(lower_path)
	var ankle := _point(foot_path)
	var toe := _point(end_path)

	_draw_capsule(hip, knee, 11.0, armor, outline_color)
	_draw_joint(knee, 6.2, joint)
	_draw_capsule(knee, ankle, 9.0, armor.darkened(0.06), outline_color)
	_draw_boot(ankle, toe, armor)


func _draw_arm(side: String, armor: Color, joint: Color) -> void:
	var upper_path := "Hips/Spine/Arm%sUpper" % side
	var fore_path := "%s/Arm%sFore" % [upper_path, side]
	var hand_path := "%s/Hand%s" % [fore_path, side]
	var end_path := "%s/End" % hand_path
	var shoulder := _point(upper_path)
	var elbow := _point(fore_path)
	var wrist := _point(hand_path)
	var fingers := _point(end_path)

	_draw_joint(shoulder, 6.5, joint)
	_draw_capsule(shoulder, elbow, 9.0, armor, outline_color)
	_draw_joint(elbow, 5.2, joint)
	_draw_capsule(elbow, wrist, 7.5, armor.darkened(0.05), outline_color)
	_draw_capsule(wrist, fingers, 6.3, undersuit_color.lightened(0.12), outline_color)


func _draw_torso() -> void:
	var hips := _point("Hips")
	var chest := _point("Hips/Spine")
	var axis := (chest - hips).normalized()
	var normal := Vector2(-axis.y, axis.x)
	var points := PackedVector2Array([
		hips + normal * 10.5,
		chest + normal * 14.0,
		chest - normal * 12.0,
		hips - normal * 9.5,
	])
	_draw_panel(points, shell_color)

	var inset := PackedVector2Array([
		hips + axis * 2.0 + normal * 5.0,
		chest - axis * 3.0 + normal * 7.0,
		chest - axis * 3.0 - normal * 6.0,
		hips + axis * 2.0 - normal * 4.5,
	])
	draw_colored_polygon(inset, undersuit_color)
	_draw_capsule(hips + normal * 8.0, hips - normal * 8.0, 9.0, shell_shadow, outline_color)


func _draw_head() -> void:
	var neck := _point("Hips/Spine/Head")
	var head_end := _point("Hips/Spine/Head/End")
	var center := neck.lerp(head_end, 0.62)
	var axis := (head_end - neck).normalized()
	var normal := Vector2(-axis.y, axis.x)
	var points := PackedVector2Array([
		center + axis * 11.5 + normal * 7.0,
		center + axis * 10.0 - normal * 7.5,
		center - axis * 8.0 - normal * 8.5,
		center - axis * 10.0 + normal * 5.5,
	])
	_draw_panel(points, shell_color)

	# A single visor gives the placeholder a readable facing direction.
	var visor_start := center - axis * 1.0 - normal * 7.5
	var visor_end := center + axis * 4.0 - normal * 8.5
	draw_line(visor_start, visor_end, outline_color, 4.5, true)
	draw_circle(visor_end, 1.8, eye_color)


func _draw_sash() -> void:
	var hips := _point("Hips")
	var chest := _point("Hips/Spine")
	var axis := (chest - hips).normalized()
	var normal := Vector2(-axis.y, axis.x)
	var belt_center := hips.lerp(chest, 0.18)
	draw_line(belt_center + normal * 11.0, belt_center - normal * 10.0, outline_color, 7.5, true)
	draw_line(belt_center + normal * 10.0, belt_center - normal * 9.0, accent_color, 4.5, true)

	var neck := _point("Hips/Spine/Head")
	var scarf := PackedVector2Array([
		neck + normal * 8.0,
		neck - normal * 8.0,
		neck - normal * 12.0 - axis * 2.0,
		neck + normal * 4.0 - axis * 5.0,
	])
	_draw_panel(scarf, accent_color)
	var tail := PackedVector2Array([
		neck + normal * 3.0 - axis * 2.0,
		neck + normal * 2.0 + axis * 3.0,
		neck - normal * 17.0 + axis * 8.0,
		neck - normal * 12.0 - axis * 1.0,
	])
	draw_colored_polygon(tail, accent_color.darkened(0.1))


func _draw_prototype_equipment() -> void:
	if _animation == "attack":
		_draw_knife()
	elif _animation == "aim":
		_draw_bow()


func _draw_knife() -> void:
	var wrist := _point("Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront")
	var hand_end := _point("Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront/End")
	var direction := (hand_end - wrist).normalized()
	var normal := Vector2(-direction.y, direction.x)
	var blade_base := hand_end + direction * 2.0
	var blade_tip := blade_base + direction * 21.0
	draw_line(blade_base - normal * 5.0, blade_base + normal * 5.0, outline_color, 3.0, true)
	draw_line(blade_base, blade_tip, outline_color, 7.0, true)
	draw_line(blade_base, blade_tip, shell_color.lightened(0.15), 3.5, true)


func _draw_bow() -> void:
	var bow_hand := _point("Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront/End")
	var draw_hand := _point("Hips/Spine/ArmBackUpper/ArmBackFore/HandBack/End")
	var wrist := _point("Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront")
	var forward := (bow_hand - wrist).normalized()
	var vertical := Vector2(-forward.y, forward.x)
	var top := bow_hand - vertical * 18.0
	var bottom := bow_hand + vertical * 18.0
	var curve := PackedVector2Array([
		top,
		bow_hand + forward * 6.0 - vertical * 9.0,
		bow_hand + forward * 8.0,
		bow_hand + forward * 6.0 + vertical * 9.0,
		bottom,
	])
	draw_polyline(curve, outline_color, 5.0, true)
	draw_polyline(curve, accent_color, 2.5, true)
	draw_line(top, draw_hand, Color("b9c4cf"), 1.2, true)
	draw_line(draw_hand, bottom, Color("b9c4cf"), 1.2, true)
	draw_line(draw_hand, bow_hand + forward * 24.0, shell_color, 1.5, true)


func _draw_boot(ankle: Vector2, toe: Vector2, color: Color) -> void:
	var direction := (toe - ankle).normalized()
	var normal := Vector2(-direction.y, direction.x)
	var points := PackedVector2Array([
		ankle + normal * 5.5,
		toe + normal * 5.0,
		toe + direction * 3.0 - normal * 4.0,
		ankle - normal * 5.0,
	])
	_draw_panel(points, color.darkened(0.08))


func _draw_capsule(from: Vector2, to: Vector2, width: float, color: Color, outline: Color) -> void:
	draw_line(from, to, outline, width + 3.5, true)
	draw_circle(from, (width + 3.5) * 0.5, outline)
	draw_circle(to, (width + 3.5) * 0.5, outline)
	draw_line(from, to, color, width, true)
	draw_circle(from, width * 0.5, color)
	draw_circle(to, width * 0.5, color)
	var highlight := Vector2(-1.2, -1.2)
	draw_line(from + highlight, to + highlight, color.lightened(0.16), maxf(1.2, width * 0.18), true)


func _draw_joint(position: Vector2, radius: float, color: Color) -> void:
	draw_circle(position, radius + 1.8, outline_color)
	draw_circle(position, radius, color)


func _draw_panel(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(points, outline_color)
	var center := Vector2.ZERO
	for point in points:
		center += point
	center /= points.size()
	var inset := PackedVector2Array()
	for point in points:
		inset.append(center.lerp(point, 0.84))
	draw_colored_polygon(inset, color)


func _draw_bullet_time_aura() -> void:
	var hips := _point("Hips")
	var pulse := 0.5 + sin(_pulse * 3.0) * 0.5
	for index in 3:
		var radius := 42.0 + index * 10.0 + pulse * 3.0
		var alpha := 0.11 - index * 0.025
		draw_arc(hips + Vector2(0.0, -25.0), radius, -2.5, 2.5, 40, Color(eye_color, alpha), 2.0, true)


func _draw_joint_guides() -> void:
	var paths := [
		"Hips", "Hips/Spine", "Hips/Spine/Head",
		"Hips/LegBackUpper/LegBackLower", "Hips/LegFrontUpper/LegFrontLower",
		"Hips/Spine/ArmBackUpper/ArmBackFore", "Hips/Spine/ArmFrontUpper/ArmFrontFore",
	]
	for path in paths:
		draw_circle(_point(path), 2.0, Color(eye_color, 0.9))


func _point(path: String) -> Vector2:
	var bone := _skeleton.get_node(NodePath(path)) as Node2D
	return to_local(bone.global_position)
