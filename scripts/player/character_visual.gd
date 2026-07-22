class_name CharacterVisual
extends Node2D

## Stable boundary between gameplay and whichever visual rig is active.
## A production rig only needs to provide the same small method surface.

@export_node_path("Node") var rig_path: NodePath = NodePath("Rig")
@export_node_path("Node") var renderer_path: NodePath = NodePath("Renderer")

var _current_animation: String = ""
var _facing: float = 1.0

@onready var _rig: Node = get_node_or_null(rig_path)
@onready var _renderer: Node = get_node_or_null(renderer_path)


func _ready() -> void:
	play("idle", true)


func play(anim_name: String, restart: bool = false) -> void:
	if anim_name == _current_animation and not restart:
		return
	_current_animation = anim_name
	if _rig and _rig.has_method("play"):
		_rig.call("play", anim_name, restart)
	if _renderer and _renderer.has_method("set_animation"):
		_renderer.call("set_animation", anim_name)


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
