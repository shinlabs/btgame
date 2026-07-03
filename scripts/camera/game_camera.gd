extends Camera2D

@export var target_path: NodePath
@export var smoothing_speed: float = 5.0
@export var bottom_margin: float = 100.0

var _min_camera_x: float
var _fixed_y: float

func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = smoothing_speed
	_min_camera_x = get_viewport_rect().size.x / 2.0
	var target := _get_target()
	if target:
		var viewport_height := get_viewport_rect().size.y
		_fixed_y = target.global_position.y - (viewport_height / 2.0 - bottom_margin)
	global_position = Vector2(_min_camera_x, _fixed_y)
	reset_smoothing()

func _process(_delta: float) -> void:
	var target := _get_target()
	if not target:
		return
	global_position = Vector2(
		max(_min_camera_x, target.global_position.x),
		_fixed_y
	)

func _get_target() -> Node2D:
	if target_path.is_empty():
		return null
	return get_node(target_path) as Node2D
