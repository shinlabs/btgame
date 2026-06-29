extends Camera2D

@export var target_path: NodePath
@export var smoothing_speed: float = 5.0

func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = smoothing_speed
	_snap_to_target()

func _process(_delta: float) -> void:
	_snap_to_target()

func _snap_to_target() -> void:
	if target_path.is_empty():
		return
	var target := get_node(target_path) as Node2D
	if target:
		global_position = target.global_position
