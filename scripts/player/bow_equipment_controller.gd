class_name BowEquipmentController
extends Node2D

signal equipped_changed(is_equipped: bool)

enum State {
	STOWED,
	DRAWING,
	EQUIPPED,
	STOWING,
}

const SPINE_PIVOT := Vector2(153.0, 199.0)
const REST_HAND := Vector2(201.0, 201.8)
const REST_ELBOW := Vector2(179.8, 183.5)
const HIGH_HAND := Vector2(190.0, 108.0)
const HIGH_ELBOW := Vector2(198.0, 137.0)
const BACK_GRIP := Vector2(169.0, 162.0)
const REACH_ELBOW := Vector2(190.0, 135.0)
# Fifteen-degree anti-clockwise forearm bend from the initial held pose.
const HELD_GRIP := Vector2(213.304, 196.89)
const HELD_ELBOW := Vector2(192.25, 178.411)
const SHOULDER := Vector2(172.8, 148.6)
const UPPER_LENGTH := 35.595
const FORE_LENGTH := 28.013
const REST_UPPER_ANGLE := 1.37283
const REST_FORE_ANGLE := 0.71194

@export_range(0.1, 2.0, 0.01) var transition_duration := 0.2
@export_node_path("Bone2D") var upper_arm_path := NodePath("../ArmBackUpper")
@export_node_path("Bone2D") var forearm_path := NodePath("../ArmBackUpper/ArmBackFore")
@export_node_path("Bone2D") var hand_path := NodePath(
	"../ArmBackUpper/ArmBackFore/HandBack"
)
@export_node_path("Sprite2D") var bow_sprite_path := NodePath("BowSprite")
@export_node_path("Node") var back_bow_renderer_path := NodePath(
	"../../../../BowBackRenderer"
)

var _state := State.STOWED
var _transition_time := 0.0

@onready var _upper_arm := get_node_or_null(upper_arm_path) as Bone2D
@onready var _forearm := get_node_or_null(forearm_path) as Bone2D
@onready var _hand := get_node_or_null(hand_path) as Bone2D
@onready var _bow_sprite := get_node_or_null(bow_sprite_path) as Sprite2D
@onready var _back_bow_renderer := get_node_or_null(back_bow_renderer_path)


func _ready() -> void:
	process_priority = 100
	_apply_bow_pose(BACK_GRIP, 0.0)
	_set_bow_representation(false)


func _process(delta: float) -> void:
	match _state:
		State.DRAWING, State.STOWING:
			_transition_time = minf(_transition_time + delta, transition_duration)
			var progress := _transition_time / maxf(transition_duration, 0.001)
			if _state == State.STOWING:
				progress = 1.0 - progress
			var pose := _transition_pose(progress)
			_apply_arm_pose(pose.hand, pose.elbow)
			_apply_bow_pose(pose.bow_grip, pose.draw_progress)
			_set_bow_representation(progress >= 0.48)
			if _transition_time >= transition_duration:
				_finish_transition()
		State.EQUIPPED:
			_apply_arm_pose(HELD_GRIP, HELD_ELBOW)
			_apply_bow_pose(HELD_GRIP, 1.0)
			_set_bow_representation(true)


func toggle() -> bool:
	if is_transitioning():
		return false
	_transition_time = 0.0
	_state = State.STOWING if _state == State.EQUIPPED else State.DRAWING
	return true


func is_equipped() -> bool:
	return _state == State.EQUIPPED or _state == State.STOWING


func is_transitioning() -> bool:
	return _state == State.DRAWING or _state == State.STOWING


func _finish_transition() -> void:
	if _state == State.DRAWING:
		_state = State.EQUIPPED
		_apply_arm_pose(HELD_GRIP, HELD_ELBOW)
		_apply_bow_pose(HELD_GRIP, 1.0)
		_set_bow_representation(true)
		equipped_changed.emit(true)
	else:
		_state = State.STOWED
		_apply_bow_pose(BACK_GRIP, 0.0)
		_set_bow_representation(false)
		equipped_changed.emit(false)


func _transition_pose(progress: float) -> Dictionary:
	if progress < 0.24:
		var lift := _smoothstep(progress / 0.24)
		return {
			"hand": _quadratic_bezier(REST_HAND, Vector2(222.0, 139.0), HIGH_HAND, lift),
			"elbow": _quadratic_bezier(REST_ELBOW, Vector2(207.0, 159.0), HIGH_ELBOW, lift),
			"bow_grip": BACK_GRIP,
			"draw_progress": 0.0,
		}
	if progress < 0.39:
		var reach := _smoothstep((progress - 0.24) / 0.15)
		return {
			"hand": _quadratic_bezier(HIGH_HAND, Vector2(160.0, 112.0), BACK_GRIP, reach),
			"elbow": _quadratic_bezier(HIGH_ELBOW, Vector2(181.0, 128.0), REACH_ELBOW, reach),
			"bow_grip": BACK_GRIP,
			"draw_progress": 0.0,
		}
	if progress < 0.48:
		return {
			"hand": BACK_GRIP,
			"elbow": REACH_ELBOW,
			"bow_grip": BACK_GRIP,
			"draw_progress": 0.0,
		}

	var draw := _smoothstep((progress - 0.48) / 0.52)
	var grip := _quadratic_bezier(BACK_GRIP, Vector2(224.0, 160.0), HELD_GRIP, draw)
	return {
		"hand": grip,
		"elbow": _quadratic_bezier(REACH_ELBOW, Vector2(207.0, 174.0), HELD_ELBOW, draw),
		"bow_grip": grip,
		"draw_progress": draw,
	}


func _apply_arm_pose(target_hand: Vector2, elbow_hint: Vector2) -> void:
	if _upper_arm == null or _forearm == null or _hand == null:
		return
	var elbow := _solve_elbow(target_hand, elbow_hint)
	var upper_angle := (elbow - SHOULDER).angle()
	var fore_angle := (target_hand - elbow).angle()
	var upper_rotation := upper_angle - REST_UPPER_ANGLE
	_upper_arm.rotation = upper_rotation
	_forearm.rotation = fore_angle - REST_FORE_ANGLE - upper_rotation
	_hand.rotation = 0.0


func _solve_elbow(target: Vector2, hint: Vector2) -> Vector2:
	var offset := target - SHOULDER
	var distance := clampf(
		offset.length(),
		absf(UPPER_LENGTH - FORE_LENGTH) + 0.001,
		UPPER_LENGTH + FORE_LENGTH - 0.001,
	)
	var direction := offset.normalized() if not offset.is_zero_approx() else Vector2.RIGHT
	var along := (
		UPPER_LENGTH * UPPER_LENGTH
		- FORE_LENGTH * FORE_LENGTH
		+ distance * distance
	) / (2.0 * distance)
	var height := sqrt(maxf(UPPER_LENGTH * UPPER_LENGTH - along * along, 0.0))
	var center := SHOULDER + direction * along
	var perpendicular := Vector2(-direction.y, direction.x) * height
	var first := center + perpendicular
	var second := center - perpendicular
	return first if first.distance_squared_to(hint) < second.distance_squared_to(hint) else second


func _apply_bow_pose(grip: Vector2, draw_progress: float) -> void:
	position = grip - SPINE_PIVOT
	rotation = deg_to_rad(lerpf(43.0, 40.0, draw_progress))
	var vertical_scale := lerpf(0.45, 0.56, draw_progress)
	var horizontal_scale := lerpf(0.232, 0.56, draw_progress)
	scale = Vector2(-horizontal_scale, vertical_scale)


func _set_bow_representation(is_held: bool) -> void:
	if _bow_sprite != null:
		_bow_sprite.visible = is_held
	if _back_bow_renderer != null and _back_bow_renderer.has_method("set_parts_visible"):
		_back_bow_renderer.call("set_parts_visible", not is_held)


func _quadratic_bezier(
	start: Vector2,
	control: Vector2,
	finish: Vector2,
	weight: float,
) -> Vector2:
	var inverse := 1.0 - weight
	return (
		start * inverse * inverse
		+ control * 2.0 * inverse * weight
		+ finish * weight * weight
	)


func _smoothstep(value: float) -> float:
	var clamped := clampf(value, 0.0, 1.0)
	return clamped * clamped * (3.0 - 2.0 * clamped)
