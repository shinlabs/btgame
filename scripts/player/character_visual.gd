class_name CharacterVisual
extends Node2D

## Stable boundary between gameplay and whichever visual rig is active.
## Equipment-specific orchestration is delegated to a dedicated child.

const PLAYER_EQUIPMENT_VISUAL_CONTROLLER := preload(
	"res://scripts/player/player_equipment_visual_controller.gd"
)

@export_node_path("Node") var rig_path: NodePath = NodePath("Rig")
@export_node_path("Node") var renderer_path: NodePath = NodePath("Renderer")
@export_node_path("Node") var equipment_controller_path: NodePath = NodePath(
	"PlayerEquipmentVisualController"
)

var _equipment_blocking_animations := PackedStringArray()
@export var equipment_blocking_animations: PackedStringArray:
	get:
		return _equipment_blocking_animations
	set(value):
		_equipment_blocking_animations = value
		if is_node_ready() and _equipment_controller != null:
			_equipment_controller.equipment_blocking_animations = value

var _current_animation: String = ""
var _facing: float = 1.0

@onready var _rig: Node = get_node_or_null(rig_path)
@onready var _renderer: Node = get_node_or_null(renderer_path)
@onready var _equipment_controller := get_node_or_null(
	equipment_controller_path
) as PLAYER_EQUIPMENT_VISUAL_CONTROLLER


func _ready() -> void:
	if _equipment_controller != null:
		_equipment_controller.equipment_blocking_animations = (
			_equipment_blocking_animations
		)
	play("idle", true)


func play(anim_name: String, restart: bool = false) -> void:
	if anim_name == _current_animation and not restart:
		return
	_current_animation = anim_name
	if _rig and _rig.has_method("play"):
		_rig.call("play", anim_name, restart)
	if _renderer and _renderer.has_method("set_animation"):
		_renderer.call("set_animation", anim_name)
	if _equipment_controller != null:
		_equipment_controller.set_base_animation(anim_name)


func current_animation() -> String:
	return _current_animation


# direction > 0 faces right, direction < 0 faces left, 0 keeps current facing.
func face(direction: float) -> void:
	if is_zero_approx(direction):
		return
	_facing = signf(direction)
	scale.x = absf(scale.x) * _facing


func set_animation_speed(speed: float) -> void:
	if _rig and _rig.has_method("set_animation_speed"):
		_rig.call("set_animation_speed", speed)


func get_attachment(attachment_name: StringName) -> Node2D:
	if _rig and _rig.has_method("get_attachment"):
		return _rig.call("get_attachment", attachment_name) as Node2D
	return null


func toggle_sword() -> bool:
	return _equipment_controller != null and _equipment_controller.toggle_sword()


func begin_sword_draw() -> bool:
	return (
		_equipment_controller != null
		and _equipment_controller.begin_sword_draw()
	)


func begin_sword_sheath() -> bool:
	return (
		_equipment_controller != null
		and _equipment_controller.begin_sword_sheath()
	)


func is_sword_drawing() -> bool:
	return (
		_equipment_controller != null
		and _equipment_controller.is_sword_drawing()
	)


func is_sword_drawn() -> bool:
	return _equipment_controller != null and _equipment_controller.is_sword_drawn()


func can_change_equipment() -> bool:
	return (
		_equipment_controller != null
		and _equipment_controller.can_change_equipment()
	)


func is_equipment_transitioning() -> bool:
	return (
		_equipment_controller != null
		and _equipment_controller.is_equipment_transitioning()
	)


func toggle_weapon() -> bool:
	return _equipment_controller != null and _equipment_controller.toggle_weapon()


func is_weapon_equipped() -> bool:
	return (
		_equipment_controller != null
		and _equipment_controller.is_weapon_equipped()
	)


func is_weapon_transitioning() -> bool:
	return (
		_equipment_controller != null
		and _equipment_controller.is_weapon_transitioning()
	)
