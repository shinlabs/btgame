extends Camera2D

@export var target_path: NodePath
@export var bottom_margin: float = 100.0
@export var level_width: float = 20000.0

var _min_camera_x: float
var _max_camera_x: float
var _fixed_y: float

func _ready() -> void:
	var viewport_width := get_viewport_rect().size.x
	_min_camera_x = viewport_width / 2.0
	_max_camera_x = level_width - viewport_width / 2.0
	var target := _get_target()
	if target:
		var viewport_height := get_viewport_rect().size.y
		_fixed_y = target.global_position.y - (viewport_height / 2.0 - bottom_margin)
	global_position = Vector2(_min_camera_x, _fixed_y)

func _process(_delta: float) -> void:
	var target := _get_target()
	if not target:
		return
	global_position = Vector2(
		clamp(target.global_position.x, _min_camera_x, _max_camera_x),
		_fixed_y
	)

func _get_target() -> Node2D:
	if target_path.is_empty():
		return null
	return get_node(target_path) as Node2D
